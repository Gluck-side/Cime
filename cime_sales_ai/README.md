# CIME Sales AI — prototype CRM

Inclus : tableau de bord HTTP Basic, CRM prospects, import CSV, normalisation +226, dédoublonnage, consentement documenté, pipeline et brouillons WhatsApp bloqués sans preuve d'accord. Aucun message n'est envoyé automatiquement.

## Windows
- Python 3.11+
- Copier .env.example vers .env et définir un mot de passe fort.
- PowerShell :
  ```powershell
  py -m venv .venv
  .\.venv\Scripts\Activate.ps1
  pip install -r requirements.txt
  $env:AGENT_ADMIN_USER="admin"
  $env:AGENT_ADMIN_PASSWORD="mot-de-passe-long"
  uvicorn main:app --host 127.0.0.1 --port 8765
  ```
- Ouvrir http://127.0.0.1:8765

CSV : name,phone,business_type,city,source,consent_status,consent_evidence,notes. Les numéros sans preuve restent consent_status=unknown. Un numéro public ne constitue pas un accord marketing. Avant déploiement public, configurer un secret fort et une base persistante.
