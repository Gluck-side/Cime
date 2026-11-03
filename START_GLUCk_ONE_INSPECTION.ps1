[CmdletBinding()]
param([switch]$LaunchWindowsApp)

$ErrorActionPreference = 'Stop'
$root = $PSScriptRoot
$backendDir = Join-Path $root 'gluck_one_backend'
$adminDir = Join-Path $root 'gluck_one_admin'
$stateDir = Join-Path $root '.runtime-temp\inspection'
$statePath = Join-Path $stateDir 'processes.json'
$null = New-Item -ItemType Directory -Force -Path $stateDir
$runId = [guid]::NewGuid().ToString('N')
$processRecords = [System.Collections.Generic.List[object]]::new()
$skipped = [System.Collections.Generic.List[string]]::new()

function Test-ListeningPort([int]$Port) {
    return [bool](Get-NetTCPConnection -LocalPort $Port -State Listen -ErrorAction SilentlyContinue)
}

function Add-ManagedProcess($Process, [string]$Label, [string]$ExpectedCommandToken) {
    $Process.Refresh()
    $cim = Get-CimInstance Win32_Process -Filter "ProcessId = $($Process.Id)"
    if (-not $cim -or -not $cim.CommandLine.Contains($ExpectedCommandToken)) {
        Stop-Process -Id $Process.Id -Force -ErrorAction SilentlyContinue
        throw "Impossible de confirmer l'identité du processus lancé : $Label."
    }
    $processRecords.Add([pscustomobject]@{
        Label = $Label
        Id = [int]$Process.Id
        Path = [string]$Process.Path
        StartTimeTicks = [long]$Process.StartTime.ToUniversalTime().Ticks
        ExpectedCommandToken = $ExpectedCommandToken
    })
    Save-State
}

function Save-State {
    $state = [ordered]@{
        runId = $runId
        startedAt = [DateTime]::UtcNow.ToString('o')
        localDatabase = Join-Path $stateDir 'inspection.sqlite'
        processes = @($processRecords)
        skippedServices = @($skipped)
    }
    $state | ConvertTo-Json -Depth 5 | Set-Content -LiteralPath $statePath -Encoding utf8
}

if (Test-Path $statePath) {
    try {
        $prior = Get-Content -LiteralPath $statePath -Raw | ConvertFrom-Json
        foreach ($entry in $prior.processes) {
            $priorProcess = Get-Process -Id ([int]$entry.Id) -ErrorAction SilentlyContinue
            if ($priorProcess -and $priorProcess.Path -eq $entry.Path -and
                $priorProcess.StartTime.ToUniversalTime().Ticks -eq [long]$entry.StartTimeTicks) {
                throw "Une inspection enregistrée est déjà active ($($entry.Label), PID $($entry.Id)). Utilisez STOP_GLUCk_ONE_INSPECTION.ps1."
            }
        }
    } catch {
        if ($_.Exception.Message -like 'Une inspection enregistrée est déjà active*') { throw }
        Write-Warning "Le précédent état d’inspection est illisible; aucun processus existant ne sera arrêté."
    }
}

$python = Join-Path $backendDir '.venv\Scripts\python.exe'
if (-not (Test-Path $python)) {
    $pythonCommand = Get-Command python -ErrorAction SilentlyContinue
    if ($pythonCommand) { $python = $pythonCommand.Source }
}
$backendReady = $false
if ((Test-Path $python) -and -not (Test-ListeningPort 8000)) {
    & $python -c 'import fastapi, uvicorn' *> $null
    if ($LASTEXITCODE -eq 0) {
        $dbFile = (Join-Path $stateDir 'inspection.sqlite') -replace '\\', '/'
        $localEnvironment = @{
            APP_ENV = 'development'
            DATABASE_URL = "sqlite:///$dbFile"
            CORS_ORIGINS = '["http://127.0.0.1:5173"]'
            SUPABASE_URL = 'https://your-project-ref.supabase.co'
            SUPABASE_JWT_ISSUER = 'https://your-project-ref.supabase.co/auth/v1'
            SUPABASE_JWT_AUDIENCE = 'authenticated'
            SUPABASE_JWT_MODE = 'jwks'
            SUPABASE_JWT_SECRET = ''
            SUPABASE_SERVICE_ROLE_KEY = ''
            YENGAPAY_API_KEY = ''
            YENGAPAY_BASE_URL = 'https://api.sandbox.yengapay.com/api/v1'
            YENGAPAY_ORGANIZATION_ID = ''
            YENGAPAY_PROJECT_ID = ''
            YENGAPAY_WEBHOOK_SECRET = ''
        }
        $savedEnvironment = @{}
        foreach ($key in $localEnvironment.Keys) {
            $savedEnvironment[$key] = [Environment]::GetEnvironmentVariable($key, 'Process')
            [Environment]::SetEnvironmentVariable($key, $localEnvironment[$key], 'Process')
        }
        try {
            $pythonLog = Join-Path $stateDir "backend-$runId.log"
            $pythonErrorLog = Join-Path $stateDir "backend-$runId-error.log"
            $process = Start-Process -FilePath $python -ArgumentList @('-m','uvicorn','app.main:app','--host','127.0.0.1','--port','8000') `
                -WorkingDirectory $backendDir -WindowStyle Hidden -PassThru -RedirectStandardOutput $pythonLog -RedirectStandardError $pythonErrorLog
        } finally {
            foreach ($key in $savedEnvironment.Keys) {
                [Environment]::SetEnvironmentVariable($key, $savedEnvironment[$key], 'Process')
            }
        }
        Add-ManagedProcess $process 'backend' 'app.main:app'
        $ready = $false
        for ($attempt = 0; $attempt -lt 20; $attempt++) {
            try {
                $response = Invoke-WebRequest -Uri 'http://127.0.0.1:8000/health' -TimeoutSec 2
                if ($response.StatusCode -eq 200) { $ready = $true; break }
            } catch { Start-Sleep -Milliseconds 500 }
        }
        if ($ready) { $backendReady = $true; Write-Host 'Backend local : http://127.0.0.1:8000/health' }
        else { Write-Warning "Le backend ne répond pas; consultez $pythonLog" }
    } else {
        $skipped.Add('Backend : FastAPI/uvicorn ne sont pas installés pour le Python sélectionné.')
    }
} elseif (Test-ListeningPort 8000) {
    $skipped.Add("Backend : port 8000 déjà utilisé; aucun processus existant n’a été touché.")
} else {
    $skipped.Add('Backend : Python introuvable; aucun processus lancé.')
}

$nodeCommand = Get-Command node -ErrorAction SilentlyContinue
$vite = Join-Path $adminDir 'node_modules\vite\bin\vite.js'
if (-not $nodeCommand -or -not (Test-Path $vite)) {
    $skipped.Add('Admin : Node.js ou node_modules/Vite absent; exécutez pnpm install --frozen-lockfile dans gluck_one_admin.')
} elseif (Test-ListeningPort 5173) {
    $skipped.Add("Admin : port 5173 déjà utilisé; aucun processus existant n’a été touché.")
} else {
    $adminApiBase = ''
    if ($backendReady) { $adminApiBase = 'http://127.0.0.1:8000' }
    $adminEnvironment = @{
        VITE_SUPABASE_URL = ''
        VITE_SUPABASE_ANON_KEY = ''
        VITE_API_BASE_URL = $adminApiBase
    }
    $savedEnvironment = @{}
    foreach ($key in $adminEnvironment.Keys) {
        $savedEnvironment[$key] = [Environment]::GetEnvironmentVariable($key, 'Process')
        [Environment]::SetEnvironmentVariable($key, $adminEnvironment[$key], 'Process')
    }
    try {
        $adminLog = Join-Path $stateDir "admin-$runId.log"
        $adminErrorLog = Join-Path $stateDir "admin-$runId-error.log"
        $process = Start-Process -FilePath $nodeCommand.Source -ArgumentList @($vite,'--host','127.0.0.1','--port','5173','--strictPort') `
            -WorkingDirectory $adminDir -WindowStyle Hidden -PassThru -RedirectStandardOutput $adminLog -RedirectStandardError $adminErrorLog
    } finally {
        foreach ($key in $savedEnvironment.Keys) {
            [Environment]::SetEnvironmentVariable($key, $savedEnvironment[$key], 'Process')
        }
    }
    Add-ManagedProcess $process 'admin' $vite
    $ready = $false
    for ($attempt = 0; $attempt -lt 20; $attempt++) {
        try {
            $response = Invoke-WebRequest -Uri 'http://127.0.0.1:5173' -TimeoutSec 2
            if ($response.StatusCode -eq 200) { $ready = $true; break }
        } catch { Start-Sleep -Milliseconds 500 }
    }
    if ($ready) { Write-Host 'Administration : http://127.0.0.1:5173' }
    else { Write-Warning "L’administration ne répond pas; consultez $adminLog" }
}

if ($LaunchWindowsApp) {
    $windowsExe = Join-Path $root 'outputs\windows\GLUCK_ONE-Windows-Release\gluck_one_app.exe'
    if (Test-Path $windowsExe) {
        $process = Start-Process -FilePath $windowsExe -WorkingDirectory (Split-Path $windowsExe) -PassThru
        Add-ManagedProcess $process 'windows-app' $windowsExe
        Write-Host 'Application Windows portable lancée.'
    } else {
        $skipped.Add('Application Windows : package portable absent dans outputs/windows.')
    }
}

Save-State
foreach ($message in $skipped) { Write-Warning $message }
if ($processRecords.Count -eq 0) {
    Write-Warning "Aucun processus local n’a été lancé. Consultez documentation/GUIDE_PREMIERE_INSPECTION_GLUCk_ONE.md."
} else {
    Write-Host "État local : $statePath"
    Write-Host 'Arrêt contrôlé : .\STOP_GLUCk_ONE_INSPECTION.ps1'
}
