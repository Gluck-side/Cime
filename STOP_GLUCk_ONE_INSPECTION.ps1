[CmdletBinding()]
param()

$ErrorActionPreference = 'Stop'
$statePath = Join-Path $PSScriptRoot '.runtime-temp\inspection\processes.json'
if (-not (Test-Path $statePath)) {
    Write-Host 'Aucun état de démarrage GLUCK ONE trouvé; aucun processus arrêté.'
    exit 0
}

$state = Get-Content -LiteralPath $statePath -Raw | ConvertFrom-Json
foreach ($entry in $state.processes) {
    $process = Get-Process -Id ([int]$entry.Id) -ErrorAction SilentlyContinue
    if (-not $process) { Write-Host "$($entry.Label): déjà arrêté."; continue }
    $process.Refresh()
    $cim = Get-CimInstance Win32_Process -Filter "ProcessId = $($entry.Id)"
    $sameIdentity = $process.Path -eq $entry.Path -and
        $process.StartTime.ToUniversalTime().Ticks -eq [long]$entry.StartTimeTicks -and
        $cim -and $cim.CommandLine.Contains([string]$entry.ExpectedCommandToken)
    if (-not $sameIdentity) {
        Write-Warning "$($entry.Label), PID $($entry.Id): identité différente de celle enregistrée; processus laissé intact."
        continue
    }
    Stop-Process -Id ([int]$entry.Id) -Force
    Write-Host "$($entry.Label), PID $($entry.Id): arrêté (processus vérifié)."
}
Write-Host "État conservé pour l’historique : $statePath"
