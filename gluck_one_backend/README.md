# Backend Cime

Serveur métier FastAPI. Montants en entiers FCFA, quantités décimales exactes et dates enregistrées en UTC. Le client doit envoyer le jeton d’accès Supabase dans `Authorization: Bearer`. Le rôle est lu depuis la base et non depuis les métadonnées du jeton.

## Installation locale

```powershell
py -3.14 -m venv .venv
.\.venv\Scripts\Activate.ps1
python -m pip install --require-hashes -r requirements-dev.lock
Copy-Item ..\.env.example ..\.env
uvicorn app.main:app --reload
```

SQLite est seulement destiné à la démo/tests; le déploiement utilise PostgreSQL/Supabase et ses migrations. Aucune clé réelle n’est incluse. Routes principales actuelles: `/health`, `/api/v1/me`, `/api/v1/products`, `/api/v1/sales`, `/api/v1/expenses`, `/api/v1/summary/daily`.

Le déploiement installe uniquement `requirements.lock`; `requirements-dev.lock` contient l’environnement d’exécution et les outils de test et d’audit. Les manifestes `requirements.txt` et `requirements-dev.txt` gardent les plages de versions lisibles qui servent à générer les verrous. Ils ont été générés avec uv 0.13.8 en résolution universelle pour Python 3.14 et incluent les empreintes SHA-256. Pour les régénérer avec uv 0.13.8 :

```powershell
uv pip compile requirements.txt --universal --python-version 3.14 --generate-hashes -o requirements.lock
uv pip compile requirements.txt requirements-dev.txt --universal --python-version 3.14 --generate-hashes -o requirements-dev.lock
```
