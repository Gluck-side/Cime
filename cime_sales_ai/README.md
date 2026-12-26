# CIME Sales AI — prototype multi-activité

Ce prototype local fournit un CRM séparé par activité, des profils de prospection modifiables, l’import CSV, le suivi du pipeline et des brouillons générés par Ollama sur le PC. Les premières activités sont CIME, agriculture et élevage. Toute nouvelle activité démarre en mode brouillon.

## Démarrer sous Windows

- Python 3.11 ou plus récent.
- Copier `.env.example` vers `.env` et choisir un mot de passe administrateur. Le programme ne charge pas `.env` automatiquement : renseigner les variables dans PowerShell avant de démarrer.
- Installer et démarrer Ollama si tu veux générer des messages localement, puis télécharger le modèle configuré ci-dessous.

```powershell
cd cime_sales_ai
py -m venv .venv
.\.venv\Scripts\Activate.ps1
pip install -r requirements.txt
$env:AGENT_ADMIN_USER="admin"
$env:AGENT_ADMIN_PASSWORD="remplacer-par-un-secret-long"
$env:AGENT_AI_MODEL="llama3.2:3b"
uvicorn main:app --host 127.0.0.1 --port 8765
```

Ouvrir `http://127.0.0.1:8765`. Le navigateur demandera les identifiants configurés dans PowerShell. La base SQLite locale se trouve dans `cime_sales_ai/data/` par défaut. `AGENT_DATABASE_URL` permet de choisir une autre base SQLAlchemy.

## Ce que fait cette version

- Isoler les prospects, le pipeline, les sources et les faits commerciaux par activité.
- Modifier un profil, créer une nouvelle activité et importer des prospects depuis un CSV.
- Normaliser les numéros burkinabè en `+226` et éviter les doublons dans un même espace.
- Limiter l’ajout à la quantité quotidienne configurée par activité (10 par défaut). Ce plafond porte sur les nouveaux dossiers CRM, pas sur des envois WhatsApp.
- Générer un brouillon local à partir des faits approuvés de l’activité. Les contacts opposés sont bloqués.

## Limites de cette étape

Cette version reste un prototype local avec un seul compte administrateur HTTP Basic. Elle n’est pas encore reliée à l’authentification, au RBAC, aux invitations ou à Supabase de CIME. Elle ne recherche pas sur Google Maps ou le Web, ne se connecte à aucun WhatsApp et n’envoie aucun message. Les URL sont enregistrées comme références; leur contenu n’est pas encore importé automatiquement. Le mode autonome et les transferts de conversation ne sont pas activés.

L’intégration au backend CIME et à la console Super Admin, la recherche géographique sous licence, les permissions par activité, les rapports et l’adaptateur officiel WhatsApp sont des étapes suivantes. Aucun service payant ni déploiement n’est configuré ici.
