# GLUCK ONE — Préparations locales GitHub, Supabase et YengaPay

Date : 2 novembre 2026

## Résumé

Les préparations locales demandées ont été faites dans le dépôt existant. Aucun push GitHub, aucune migration distante Supabase, aucun changement de configuration distant et aucun paiement n’ont été effectués. Aucun secret réel n’a été lu ou ajouté. La migration multi-espaces est une préparation de schéma qui n’a pas encore été exécutée sur PostgreSQL; elle ne suffit pas à rendre les espaces partagés opérationnels dans le backend ou Flutter.

## Accès et préservation

- La création, la lecture, la modification et la suppression d’un fichier temporaire de contrôle dans `C:\Gluck_One\GLUCK_ONE\.runtime-temp` ont réussi. Le fichier de contrôle a été supprimé après vérification.
- Les modifications préexistantes des fichiers destinés à être édités ont été sauvegardées dans `backups/local_service_preparation_20261102/`, avec leurs empreintes SHA-256 dans `MANIFEST_BEFORE_CHANGES.csv`.
- La migration métier de référence `database/migrations/0001_initial.sql` n’a pas été modifiée. Sa copie préparée sous `supabase/migrations/20261102160850_gluck_one_initial.sql` a la même empreinte SHA-256 : `65BEED84697EBF619E4DCE22EA865BF27803BE115CC8866B6CF4F4046DA8E90D`.

## GitHub

**PARTIEL.** Le dossier de projet ne contient pas de dépôt Git initialisé (`git rev-parse --is-inside-work-tree` échoue). Git est disponible, mais `gh` n’est pas présent dans le PATH. La connexion GitHub consultée précédemment ne retournait aucun dépôt visible pour l’organisation `Gluck-side`. Aucun dépôt local ou distant n’a été créé et aucun code n’a été publié.

Le `.gitignore` a été renforcé pour ignorer les fichiers `.env.*` tout en conservant les modèles `.env.example`, les clés privées, certificats et fichiers auxiliaires SQLite. L’absence de dépôt Git empêche une vérification effective de `git check-ignore` dans ce dossier; les règles ont été inspectées dans le fichier.

**Intervention propriétaire :** connecter ou rendre visible le dépôt GitHub GLUCK ONE. Autoriser explicitement le premier push après examen du contenu qui sera publié. Aucun jeton ne doit être communiqué dans le chat.

## Supabase

**PARTIEL — préparation locale uniquement.** La CLI Supabase locale version `3.0.0` a répondu lorsqu’elle a été lancée depuis le cache npm du projet avec la télémétrie désactivée. `psql` et Docker ne sont pas disponibles dans le PATH; aucun moteur PostgreSQL local n’a pu être utilisé pour exécuter ou valider les migrations. La CLI n’est pas liée au projet distant.

`supabase/config.toml` configure PostgreSQL 17, les migrations, l’absence de seed implicite et `api.auto_expose_new_tables = false`. Les fichiers préparés sont :

- `supabase/migrations/20261102160850_gluck_one_initial.sql` : copie identique à la migration initiale canonique.
- `supabase/migrations/20261102160921_harden_rls_auto_enable.sql` : révoque conditionnellement l’exécution publique de `public.rls_auto_enable()` si cette fonction existe; le déclencheur DDL n’est pas supprimé.
- `supabase/migrations/20261102160924_gluck_one_multi_workspace.sql` : prépare les types d’espaces, membres, invitations (empreinte du jeton uniquement), permissions, réglages, reprise des lignes existantes dans un espace personnel et politiques RLS de base.

La migration multi-espaces conserve `user_id` pour compatibilité et ajoute `workspace_id`/`created_by`, des contraintes de cohérence inter-espace et des déclencheurs de compatibilité pour les écritures historiques vers l’espace personnel. Les permissions directes Data API restent révoquées en attendant que le backend applique les contrôles d’espace et les projections de champs. En particulier, un caissier ne reçoit pas d’accès SQL direct aux coûts produits.

**NON VALIDÉ :** aucune analyse syntaxique PostgreSQL ni exécution locale/remotе de ces deux nouvelles migrations n’a été possible. Elles doivent être relues et testées dans une base locale jetable avant tout déploiement. La base distante n’a pas été modifiée. La dernière inspection distante en lecture seule rapportait zéro table/migration applicative `public` et des avertissements liés à `rls_auto_enable()`; cette mission n’a pas relancé cette inspection.

**Intervention propriétaire :** autoriser séparément toute opération distante Supabase. Avant cela, créer/valider l’environnement local PostgreSQL, exécuter les migrations dans cet ordre, examiner les politiques et tester l’isolation avec au moins deux comptes et deux espaces.

## YengaPay

**PARTIEL — intégration préparée, fournisseur non connecté.** Le backend existant appelle l’endpoint PaymentIntent documenté, valide l’URL de checkout, le montant XOF, l’identifiant fournisseur, la signature de webhook, la référence et l’idempotence séquentielle. La configuration refuse les URL autres que les deux endpoints officiels et refuse le Sandbox en environnement `production`.

Le fichier `gluck_one_backend/.env.example` contient uniquement des valeurs publiques de démonstration et des champs secrets vides. Les secrets restent prévus pour un gestionnaire sécurisé côté serveur. La documentation YengaPay a été complétée avec les URL Sandbox/Production, les limites des tests et les démarches du compte marchand/KYC.

**VALIDÉ :** tests unitaires locaux à réponse synthétique. Aucun appel réseau à YengaPay ni paiement n’a été effectué.

**Intervention représentant légal :** ouvrir le compte marchand GLUCK SIDE et effectuer le KYC; créer le projet/groupe marchand; configurer l’URL HTTPS du webhook; enregistrer les identifiants Sandbox et le secret du webhook dans le coffre serveur. Après validation Sandbox, décider séparément de la configuration Production et des frais/rapprochements. Ne pas placer les secrets dans le dépôt ou le chat.

## Fichiers

### Créés

- `supabase/config.toml`
- `supabase/migrations/20261102160850_gluck_one_initial.sql`
- `supabase/migrations/20261102160921_harden_rls_auto_enable.sql`
- `supabase/migrations/20261102160924_gluck_one_multi_workspace.sql`
- `gluck_one_backend/.env.example`
- `backups/local_service_preparation_20261102/` et son manifeste de hachage
- Ce rapport

### Modifiés

- `.gitignore`
- `gluck_one_backend/app/config.py`
- `gluck_one_backend/tests/test_config.py`
- `gluck_one_backend/tests/test_yengapay.py`
- `documentation/YENGAPAY.md`

## Tests et preuves

- **VALIDÉ :** `python -m pytest -q -p no:cacheprovider tests/test_config.py tests/test_yengapay.py` depuis `gluck_one_backend` : **23 passés**, un avertissement de dépréciation Starlette/AnyIO.
- Les deux nouveaux tests YengaPay utilisent une fausse réponse PaymentIntent et une notification signée `payment.failed`; ils n’effectuent aucun appel réseau.
- **PARTIEL :** une collecte antérieure avait trouvé 89 tests. La suite backend complète n’a pas terminé lors d’une tentative précédente, donc aucun succès complet n’est revendiqué.
- **NON VALIDÉ :** exécution des migrations sur PostgreSQL, exécution locale Supabase, intégration réelle Sandbox, test de concurrence webhook PostgreSQL et vérification de l’isolation multi-espace dans l’application complète.

## Prochaines actions techniques réalisables

1. Installer ou rendre disponible Docker/PostgreSQL local et valider syntaxe, ordre et comportement des migrations sur une base jetable.
2. Implémenter les vérifications de rôle/espace dans le backend avant d’activer les opérations multi-espace; les déclencheurs SQL de compatibilité ne constituent pas une autorisation.
3. Compléter la synchronisation descendante, les conflits et la migration SQLite/Flutter avant de permettre l’usage partagé.
4. Initialiser/relier le dépôt Git uniquement après confirmation du dépôt cible, puis examiner les secrets et autoriser séparément le premier push.
5. Après les interventions humaines Supabase et YengaPay, reprendre les tests distants autorisés avec comptes de test et sans paiement réel.

## Verdict

**PRÉPARATIONS LOCALES PARTIELLEMENT PRÊTES.** Les modifications sont locales et les tests ciblés passent. La validation PostgreSQL, l’application distante, la publication GitHub et les tests YengaPay fournisseur nécessitent encore les étapes ci-dessus. GLUCK ONE n’est pas déclaré prêt pour la production.
