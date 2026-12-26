# CIME Sales AI � prototype multi-activit�

Ce prototype local fournit un CRM s�par� par activit�, des profils de prospection modifiables, l�import CSV, le suivi du pipeline et des brouillons g�n�r�s par Ollama sur le PC. Les premi�res activit�s sont CIME, agriculture et �levage. Toute nouvelle activit� d�marre en mode brouillon.

## D�marrer sous Windows

- Python 3.11 ou plus r�cent.
- Copier `.env.example` vers `.env` et choisir un mot de passe administrateur. Le programme ne charge pas `.env` automatiquement : renseigner les variables dans PowerShell avant de d�marrer.
- Installer et d�marrer Ollama si tu veux g�n�rer des messages localement, puis t�l�charger le mod�le configur� ci-dessous.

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

Ouvrir `http://127.0.0.1:8765`. Le navigateur demandera les identifiants configur�s dans PowerShell. La base SQLite locale se trouve dans `cime_sales_ai/data/` par d�faut. `AGENT_DATABASE_URL` permet de choisir une autre base SQLAlchemy.

## Ce que fait cette version

- Isoler les prospects, le pipeline, les sources et les faits commerciaux par activit�.
- Modifier un profil, cr�er une nouvelle activit� et importer des prospects depuis un CSV.
- Normaliser les num�ros burkinab� en `+226` et �viter les doublons dans un m�me espace.
- Limiter l�ajout � la quantit� quotidienne configur�e par activit� (10 par d�faut). Ce plafond porte sur les nouveaux dossiers CRM, pas sur des envois WhatsApp.
- G�n�rer un brouillon local � partir des faits approuv�s de l�activit�. Les contacts oppos�s sont bloqu�s.

## Limites de cette �tape

Cette version reste un prototype local avec un seul compte administrateur HTTP Basic. Elle n�est pas encore reli�e � l�authentification, au RBAC, aux invitations ou � Supabase de CIME. Elle ne recherche pas sur Google Maps ou le Web, ne se connecte � aucun WhatsApp et n�envoie aucun message. Les URL sont enregistr�es comme r�f�rences; leur contenu n�est pas encore import� automatiquement. Le mode autonome et les transferts de conversation ne sont pas activ�s.

L�int�gration au backend CIME et � la console Super Admin, la recherche g�ographique sous licence, les permissions par activit�, les rapports et l�adaptateur officiel WhatsApp sont des �tapes suivantes. Aucun service payant ni d�ploiement n�est configur� ici.
