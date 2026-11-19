# CIME

Premier dépôt de l’écosystème CIME : application Flutter utilisateur, interface web CIME ADMIN et backend FastAPI. Les sources sont organisées en trois projets distincts. Le backend est l’autorité pour les droits, comptes, abonnements, paiements et calculs partagés; l’application garde une base SQLite locale afin de saisir hors connexion.

## État de livraison

Le périmètre et les décisions sont consignés dans `ANALYSE_PROJET.md`. Le workflow `.github/workflows/ci.yml` valide l’analyse et les tests Flutter, les tests/audits backend, le build/audit Admin, les builds Release Android APK/AAB, le build Release Windows et Gitleaks. Les rapports dans `documentation/` donnent l’état précis des livrables et de leurs limites.

La vitrine statique est dans `gluck_one_site/`. Elle présente le produit et sert de portail vers des téléchargements externes. Le manifeste `downloads.json` n’autorise pas de lien tant que la version n’a pas de signature vérifiée, d’empreinte SHA-256 et d’URL HTTPS externe. Aucun binaire n’est hébergé par le site; il reste en préproduction avec l’indexation bloquée.

Les builds Android et Windows ont été compilés localement, mais aucun essai récent sur téléphone Android physique ni installateur Windows signé n’est attesté. L’APK Release actuel est non signé et ne s’installe pas; la clé Android de distribution doit être configurée dans un environnement protégé. Le Blueprint `render.staging.yaml` configure un service API isolé avec une racine `gluck_one_backend`, Python 3.14.10 et PayDunya en mode test. Le dernier résultat positif connu de `/health` et `/ready` date du 12 novembre 2026. Une lecture seule de la base STAGING le 18 novembre a ensuite relevé des tables et colonnes manquantes par rapport au backend local; `/ready` et la cohérence du backend déployé ne sont donc pas validés actuellement. Le service Render Admin avait également été observé publiquement accessible alors que la console Super Administrateur doit rester privée; son retrait ou sa restriction doit être vérifié avant le pilote. Aucun déploiement, changement Render/Supabase ni paiement réel n’a été effectué depuis cet audit. PayDunya reste en mode test.

## Dossiers

- `gluck_one_app/` : client Flutter Android et Windows, SQLite local.
- `gluck_one_admin/` : client d’administration web séparé.
- `gluck_one_backend/` : API Python/FastAPI.
- `database/` : schéma et migrations SQL.
- `documentation/` : architecture, installation et résultats de vérification.
- `gluck_one_app/assets/` : logo de l’application.
- `outputs/` : paquets de livraison, après compilation.
- `backups/` : copies des fichiers modifiés pendant la reprise.

## Sécurité

Ne mettez pas de secret dans l’application mobile ou le frontend admin. Utilisez `.env.example` comme modèle, créez des secrets privés pour votre environnement et activez les clés asymétriques Supabase. Les anciens APK de validation peuvent être signés avec la clé de débogage Flutter et ne conviennent pas à la distribution publique. Les builds Release actuels restent non signés tant que les quatre variables protégées `ANDROID_KEYSTORE_PATH`, `ANDROID_KEY_ALIAS`, `ANDROID_KEYSTORE_PASSWORD` et `ANDROID_KEY_PASSWORD` ne sont pas configurées. N’utilisez pas de vrais comptes ou données commerçant avant d’avoir configuré les politiques, sauvegardes et procédures de récupération.

## Inspection et contrôles

- Démarrage/arrêt local : `START_GLUCk_ONE_INSPECTION.ps1` et `STOP_GLUCk_ONE_INSPECTION.ps1` (serveurs liés à `127.0.0.1`, base de test séparée, secrets externes neutralisés).
- Parcours d'inspection avec les limites connues : `documentation/GUIDE_PREMIERE_INSPECTION_GLUCk_ONE.md`.
- Audits : `documentation/AUDIT_INITIAL_GLUCk_ONE.md`, `documentation/AUDIT_SECURITE_APPROFONDI.md` et `documentation/RAPPORT_SECURITE.md`.
- GitHub Actions : consulter le statut courant de la [PR de stabilisation](https://github.com/Gluck-side/CIME/pull/3) avant tout déploiement; un ancien résultat ne prouve pas l’état du HEAD actuel.
- Les preuves et dépendances externes encore requises sont dans `documentation/INTERVENTIONS_HUMAINES.md`.
