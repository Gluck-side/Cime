# Préproduction GLUCK ONE — procédure isolée

## État courant — 7 novembre 2026

- Projet staging isolé : `GLUCK-ONE-STAGING`, ref `sytvjinzmrjrrmztufsd`, région `eu-central-1`, PostgreSQL 17.11, `ACTIVE_HEALTHY`. Il a été créé vide, sans copie de production.
- Les 11 migrations Supabase du dépôt sont inscrites au ledger de ce projet. Vérification SQL : 0 utilisateur Auth, 0 profil, 0 espace, 0 fiche métier, 0 abonnement et 0 paiement.
- Le ref `ajdjswrdgcorthyedljo` appartient au projet de production. Les désignations antérieures de ce ref comme staging dans ce fichier sont remplacées par cette clarification; aucune migration ni modification de configuration n’y a été faite durant cette campagne.
- Le service Render `GLUCK-ONE` suit la branche `stabilisation/preproduction`. `DATABASE_URL` n’est pas configurée; le backend n’est donc pas relié au PostgreSQL staging. Les tests `/health` et `/ready` après connexion restent à faire. La sonde Render `healthCheckPath` est aussi vide.
- L’API SQL Supabase refuse `ALTER ROLE postgres` (rôle non superuser). L’accès navigateur local reste désactivé dans Work settings. En outre, le skill `computer-use` impose que le propriétaire saisisse et valide lui-même le nouveau mot de passe. Ne jamais publier le secret dans ce dépôt ou le chat.
- Pour terminer, réinitialiser le mot de passe dans les paramètres du projet staging, puis enregistrer directement dans Render `GLUCK-ONE` la connexion Supavisor **session** en IPv4, avec SSL. Modèle : `postgresql+psycopg://postgres.sytvjinzmrjrrmztufsd:<mot-de-passe>@aws-0-eu-central-1.pooler.supabase.com:5432/postgres?sslmode=require`.
- Les paiements réels restent désactivés; PayDunya est limité au Sandbox dans cette version. Aucun service de production n’a été modifié.

## État au 3 novembre 2026 — historique

Aucun projet Supabase staging n’est identifié ou connecté dans cet environnement. Le dépôt contient les migrations locales dans l’ordre; `supabase/config.toml` cible PostgreSQL 17 et possède un `project_id` local générique, qui ne prouve pas l’existence d’un projet hébergé. Supabase CLI n’est pas installé ici. Aucune commande distante, création de projet, migration, sauvegarde ou restauration n’a été exécutée.

La documentation Supabase recommande une séparation staging/production; les branches Supabase créent des environnements séparés et isolés lorsqu’elles sont disponibles sur le forfait. Le push de migrations peut être prévisualisé par `supabase db push --dry-run --remote`; `db dump` permet une sauvegarde logique. Les commandes ci-dessous sont une procédure à effectuer uniquement après confirmation visuelle du projet staging.

## Mise en place humaine requise

1. Créer ou choisir un projet Supabase **distinct** de production. Confirmer PostgreSQL 17, la région, le forfait et les capacités de sauvegarde/restauration. Utiliser des utilisateurs Auth de test sans données réelles.
2. Récupérer le Project Ref et les paramètres publics depuis le dashboard staging. Enregistrer le connection string PostgreSQL et les clés privées dans un gestionnaire de secrets local/CI, jamais dans cette documentation ou le chat.
3. Vérifier que les privilèges requis pour les migrations sont disponibles et que le rôle de connexion API du backend est limité à ses besoins. Les tests doivent utiliser séparément le rôle migrateur, le rôle applicatif serveur et les rôles clients `anon`/`authenticated` pour RLS.
4. Déployer le backend sur une cible staging séparée. Configurer `APP_ENV=staging`, l’URL de base PostgreSQL, l’URL Auth et l’émetteur JWKS du seul projet staging, les origines CORS web staging et les secrets sandbox via le coffre. Ne recopier aucun secret ou jeu de données de production.
5. Configurer Flutter par `--dart-define=API_BASE_URL=...`, `SUPABASE_URL=...`, `SUPABASE_ANON_KEY=...`; configurer l’administration Vite avec les variables listées dans `gluck_one_admin/.env.example`. L’URL backend et les valeurs publiques Supabase doivent toutes viser staging.

## Séquence de déploiement proposée — staging seulement

1. Vérifier l’identité de la cible par le Project Ref affiché dans le dashboard, puis vérifier les migrations versionnées sous `supabase/migrations/` dans l’ordre chronologique. Elles commencent par `20261102160850_gluck_one_initial.sql`, puis durcissement RLS et multi-workspace, catalogue abonnements, synchronisation, rôles/quota d’invitations et contact plateforme.
2. Faire une sauvegarde logique de la base staging vide/configurée et conserver l’artefact chiffré hors dépôt. Exemple PowerShell après préparation locale du CLI et du secret `SUPABASE_DB_URL_STAGING` dans le gestionnaire de secrets :

   ```powershell
   supabase db dump --db-url $env:SUPABASE_DB_URL_STAGING --file .\staging-before.sql
   supabase db push --dry-run --db-url $env:SUPABASE_DB_URL_STAGING
   ```

   Contrôler la liste de migrations et le Project Ref avant toute application. `db push` n’est pas exécuté dans cette mission. Ne pas employer de lien Supabase production, `db reset`, `--linked` ambigu, `--yes`, ou une URL dont la cible n’a pas été vérifiée.
3. Après autorisation explicite et confirmation staging, appliquer les migrations à la cible staging, vérifier `supabase_migrations.schema_migrations`, les tables, contraintes, fonctions, grants et politiques RLS. En cas de divergence, s’arrêter et sauvegarder les résultats; ne pas exécuter `migration repair` automatiquement.
4. Configurer Auth staging (inscriptions, URL de redirection, expiration de sessions, providers) séparément de production. Créer deux entreprises de test, plusieurs utilisateurs dont un membre multi-workspaces, puis vérifier création/révocation d’invitation, droits par rôle, quota et isolation des données. Tester les politiques avec des JWT utilisateurs de test, pas seulement avec une connexion privilégiée du backend.
5. Lancer sur PostgreSQL 17 réel les scénarios concurrents de réservation de siège, création/acceptation d’invitations, paiements idempotents et répétition d’IPN. SQLite/PGlite ne prouvent pas les verrous PostgreSQL multi-connexion.
6. Tester restauration uniquement vers un projet staging jetable distinct, en vérifiant schéma, migration history, Auth, politiques et cohérence des données fictives. La restauration remplace des données dans la cible: ne pas la lancer sur production.
7. Exécuter les tests backend contre staging, les parcours Android/Web sur les URLs staging, tests hors-ligne/sync puis réconciliation, et revue des journaux sans secrets. Produire un procès-verbal avant toute proposition de production.

## Contrôles de séparation

- Backend `/health` est une sonde de processus; `/api/v1/admin/health` vérifie également `SELECT 1`. Une sonde de base indépendante plus explicite reste à ajouter/configurer au déploiement.
- Aucun backend, domaine HTTPS, projet staging, identifiant de projet ou appareil de préproduction n’est disponible pour un test ici.
- Le tableau de bord staging ne doit jamais importer de dump contenant des données clients de production.
- Le mode PayDunya de cette branche reste strictement Sandbox; le compte marchand doit confirmer manuellement la devise XOF et les credentials Sandbox doivent être configurés dans le coffre serveur avant tout test fournisseur.
- Les migrations Supabase et Alembic restent deux chaînes locales distinctes; choisir l’autorité de schéma pour le déploiement et ne pas appliquer les deux chemins au même schéma sans plan de migration approuvé.

## Références

- [Supabase — gérer les environnements](https://supabase.com/docs/guides/deployment/managing-environments)
- [Supabase — déploiement des migrations](https://supabase.com/docs/guides/deployment/database-migrations)
- [Supabase CLI — dump, dry-run et db push](https://supabase.com/docs/reference/cli/introduction)
- [Supabase — sauvegardes](https://supabase.com/docs/guides/platform/backups)

## Diagnostic distant — 3 novembre 2026

Seul projet accessible : `GLUCK-ONE`, ref `ajdjswrdgcorthyedljo`, région `eu-central-1`, PostgreSQL 17.11, ACTIVE_HEALTHY. Aucun projet distinct ni branche staging listé; son rôle production/staging est inconnu. 0 table publique, 0 migration enregistrée. `auth.users` existe, sans test de connexion applicative. Aucune migration exécutée.

`rls_auto_enable()` et le trigger `ensure_rls` existent; l’advisor signale 0028/0029 et EXECUTE est accordé à anon/authenticated/service_role. La migration locale `20261102160921_harden_rls_auto_enable.sql` n’est pas appliquée. Confirmer d’abord le staging; tester backup/restore; demander une autorisation séparée avant migration.

## Mission Super Administrateur — interprétation initiale — 3 novembre 2026

Cette désignation historique concernait le ref `ajdjswrdgcorthyedljo`. Les vérifications ultérieures et la création du projet distinct montrent que ce ref est la production; ne pas utiliser les instructions historiques ci-dessous pour le cibler. Le staging actuel est `sytvjinzmrjrrmztufsd`.

Le propriétaire a désigné ce projet comme staging dans la mission jointe. Contrôle en lecture seule actualisé : ACTIVE_HEALTHY, PostgreSQL 17.11, 0 table publique, 0 migration, 0 utilisateur Auth, 0 bucket et 0 objet Storage. Avis sécurité 0028 et 0029 toujours présents pour `rls_auto_enable()`; le déclencheur `ensure_rls` est actif et sert à activer RLS lors de créations DDL dans `public`. La fonction est détenue par `postgres`, SECURITY DEFINER avec `search_path=pg_catalog`; son ACL par défaut laisse EXECUTE à PUBLIC. Son corps limite l’action à ENABLE RLS et capture les erreurs. La révocation locale est prête, mais non appliquée.

La première application distante de migration a été refusée par l’auto-review faute de confirmation directe sur cette opération DDL précise. Aucune DDL n’a donc été exécutée. Le schéma et l’authentification staging ne sont pas opérationnels, même si le projet Supabase lui-même est sain. Voir `CENTRE_SUPER_ADMIN_PAIEMENTS_2026-11-03.md` et `INTERVENTIONS_HUMAINES.md`.
