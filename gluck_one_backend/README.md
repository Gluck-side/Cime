# Backend GLUCK ONE

Serveur métier FastAPI. Montants en entiers FCFA, quantités décimales exactes et dates enregistrées en UTC. Le client doit envoyer le jeton d’accès Supabase dans `Authorization: Bearer`. Le rôle est lu depuis la base et non depuis les métadonnées du jeton.

## Installation locale

```powershell
py -3.14 -m venv .venv
.\.venv\Scripts\Activate.ps1
pip install -r requirements.txt -r requirements-dev.txt
Copy-Item ..\.env.example ..\.env
uvicorn app.main:app --reload
```

SQLite est seulement destiné à la démo/tests; le déploiement utilise PostgreSQL/Supabase et ses migrations. Aucune clé réelle n’est incluse. Routes principales actuelles: `/health`, `/api/v1/me`, `/api/v1/products`, `/api/v1/sales`, `/api/v1/expenses`, `/api/v1/summary/daily`.

Le déploiement installe uniquement `requirements.txt`. Le fichier `requirements-dev.txt` contient les outils de test, dont pytest.
