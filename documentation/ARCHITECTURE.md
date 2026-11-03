# Architecture GLUCK ONE

- `gluck_one_app` : Flutter/Dart, interface française, stockage SQLite local, file d’attente des opérations et synchronisation REST. Le fichier local est isolé par compte.
- `gluck_one_admin` : React + TypeScript/Vite; session Supabase et appels directs au backend. Seule la clé publique Supabase est prévue dans le bundle navigateur.
- `gluck_one_backend` : FastAPI, SQLAlchemy, PostgreSQL/Supabase en déploiement, SQLite utilisé pour les tests. Les montants monétaires sont entiers FCFA; les quantités métier sont des nombres décimaux; les dates sont UTC.
- `database/migrations` : schéma PostgreSQL avec isolation RLS par propriétaire. L’application filtre aussi par utilisateur; RLS constitue une deuxième barrière.

Les jetons Supabase sont vérifiés côté serveur. Les rôles proviennent du profil persistant et les métadonnées modifiables par un utilisateur ne donnent aucun privilège. Les opérations synchronisées sont dédupliquées par UUID; une opération qui échoue faute de stock reste non acquittée pour résolution.

## Limites et décisions

Le document de présentation V2 donne priorité aux quotas Discovery et supplante les quotas différents du premier brief backend; le détail est dans `ANALYSE_PROJET.md`. La synchronisation hors ligne repose en partie sur le timestamp client pour accorder une période de grâce; un client compromis peut falsifier cette date, donc les droits et paiements sont toujours réévalués au serveur. L’application Flutter n’a pas encore de synchronisation descendante complète, de gestion des paiements partiels ultérieurs, de clients/fournisseurs complets ni d’exports intégrés. Les règles de calcul complètes sont dans l’API.
