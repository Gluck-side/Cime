# Guide de déploiement

## Backend

Déployer FastAPI derrière HTTPS, sur un service compatible ASGI, avec PostgreSQL. Fournir les variables `.env` par le gestionnaire de secrets de l’hébergeur et définir des origines CORS précises. Appliquer les migrations Alembic/PostgreSQL avant ouverture du service. SQLite est réservé aux tests locaux. Mettre en place des sauvegardes et vérifier une restauration avant la mise en service.

## GLUCK ONE ADMIN

Copier `gluck_one_admin/.env.example` en `.env`, régler les variables `VITE_*`, puis exécuter `pnpm install` et `pnpm build`. Publier `gluck_one_admin/dist/` sur un hébergement statique HTTPS. Les valeurs VITE sont publiques; ne jamais y placer de secret.

## Android

L’APK release de test utilise la signature de débogage du modèle Flutter. Avant distribution, créer et protéger une clé de signature de production, ajouter sa configuration locale non versionnée dans Gradle, puis reconstruire et vérifier l’APK. Les clés publiques Supabase et l’URL d’API doivent correspondre à la production.

## Windows

Après activation de la prise en charge des liens symboliques par l’administrateur du poste, exécuter `flutter build windows --release`. Publier l’ensemble du dossier `build/windows/x64/runner/Release`, pas uniquement le `.exe`. Un installateur signé reste à préparer.
