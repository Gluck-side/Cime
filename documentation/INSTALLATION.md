# Installation et configuration

## Backend local

Prérequis : Python 3.14.10 (utilisé par Render et la CI), PostgreSQL/Supabase pour les données partagées. Depuis `gluck_one_backend`, créer un environnement virtuel et installer `requirements-dev.lock` avec `python -m pip install --require-hashes -r requirements-dev.lock`; ce verrou inclut l’application, les tests et les outils d’audit. Render installe `requirements.lock` de la même façon, sans les dépendances de développement. Les manifestes `.txt` décrivent les plages source; les fichiers `.lock` épinglent les versions et empreintes. Copier ensuite le `.env.example` racine en `.env` et renseigner les valeurs. Pour une base SQLite de test seulement, initialiser le schéma avec :

```powershell
python -c "from app.db import Base, engine; import app.models; Base.metadata.create_all(engine)"
uvicorn app.main:app --reload
```

La documentation interactive est disponible sur `http://127.0.0.1:8000/docs`. Ne publiez pas cette configuration SQLite en production. Appliquer les migrations PostgreSQL décrites dans `database/migrations/README.md` avant de connecter Supabase.

## CIME ADMIN

Prérequis : Node.js 20.19+ ou 22.12+ et pnpm/npm. Copier `gluck_one_admin/.env.example` en `.env`, régler `VITE_SUPABASE_URL`, `VITE_SUPABASE_ANON_KEY` et `VITE_API_BASE_URL`, puis exécuter `pnpm install`, `pnpm dev`. La version de production est créée avec `pnpm build`. Créer d’abord le profil d’administrateur via une procédure Supabase contrôlée; ne jamais attribuer un rôle depuis le navigateur.

## Application Android et Windows

Installer Flutter 3.47.9 avec les SDK de plateforme requis (Android SDK/Java pour Android; outil de compilation Visual Studio pour Windows). L’application cible Android API 24 minimum, soit Android 7. Vérifier l’installation avec `flutter doctor` depuis `gluck_one_app`, puis `flutter pub get`. Le logo est dans `assets/logo.png`.

Pour Windows : `flutter build windows --release --dart-define=SUPABASE_URL=... --dart-define=SUPABASE_ANON_KEY=... --dart-define=API_BASE_URL=... --dart-define=AUTH_EMAIL_DOMAIN=...`. Le dossier portable est `outputs/windows/GLUCK_ONE-Windows-Release`; il ne contient pas d’installateur. Pour recompiler, le dossier généré par Flutter est sous `gluck_one_app/build/windows/x64/runner/Release`.

Pour Android : `flutter build apk --release` avec les mêmes `--dart-define`; le bundle Play peut être créé avec `flutter build appbundle --release`. Sans les quatre variables protégées `ANDROID_KEYSTORE_PATH`, `ANDROID_KEY_ALIAS`, `ANDROID_KEYSTORE_PASSWORD` et `ANDROID_KEY_PASSWORD`, la configuration Gradle produit des builds Release non signés. Si seule une partie est fournie, le build échoue avec une erreur explicite; le chemin doit désigner un keystore existant. Les anciens artefacts de validation sous `outputs/android/` peuvent être signés avec la clé de débogage; vérifiez leur certificat et ne les publiez pas. Créez et conservez un keystore de publication sécurisé avant diffusion commerciale ou publication Play.

## Connexion et mode démo

La connexion de l’application utilise le numéro comme identifiant et le convertit en adresse technique `numéro@AUTH_EMAIL_DOMAIN`, avec le PIN comme mot de passe Supabase. Le domaine technique doit être adapté au projet et la confirmation d’e-mail configurée en conséquence. Ne désactivez pas les protections contre les tentatives abusives. Sans configuration Supabase, l’application ouvre une base démo locale séparée.

## YengaPay

Configurer côté serveur l’API key, l’identifiant de groupe, l’identifiant projet et le secret webhook à partir du compte marchand. Garder l’URL sandbox jusqu’à la validation des callbacks réels. L’activation serveur exige la confirmation du montant, de la devise, de la référence et de la signature; tester le format exact du webhook fourni par le compte YengaPay avant production.
