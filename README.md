# GLUCK ONE

Premier dépôt de l’écosystème GLUCK ONE : application Flutter utilisateur, interface web GLUCK ONE ADMIN et backend FastAPI. Les sources sont organisées en trois projets distincts. Le backend est l’autorité pour les droits, comptes, abonnements, paiements et calculs partagés; l’application garde une base SQLite locale afin de saisir hors connexion.

## État de livraison

Le périmètre et les décisions sont consignés dans `ANALYSE_PROJET.md`. Vérifications de la reprise : Flutter 3.47.9, Android SDK 36, `flutter analyze` propre, 2 tests Flutter réussis, 56 tests backend réussis et build Admin TypeScript/Vite réussi. Les rapports dans `documentation/` donnent l’état précis des builds natifs.

La reprise du 1 novembre a produit l’APK et l’AAB Android release, ainsi que le dossier portable Windows; l’AVD API 37 a installé et lancé l’application. Consultez `documentation/RAPPORT_TESTS.md` pour les commandes, sommes de contrôle et limites de signature. Aucun compte Supabase ni identifiants marchand YengaPay n’est fourni, donc l’authentification réelle et les paiements restent à configurer.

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

Ne mettez pas de secret dans l’application mobile ou le frontend admin. Utilisez `.env.example` comme modèle, créez des secrets privés pour votre environnement et activez les clés asymétriques Supabase. Les APK de test sont signés avec la clé de débogage du modèle Flutter et ne conviennent pas à la distribution publique. N’utilisez pas de vrais comptes ou données commerçant avant d’avoir configuré les politiques, sauvegardes et procédures de récupération.

## Inspection et contrôles

- Démarrage/arrêt local : `START_GLUCk_ONE_INSPECTION.ps1` et `STOP_GLUCk_ONE_INSPECTION.ps1` (serveurs liés à `127.0.0.1`, base de test séparée, secrets externes neutralisés).
- Parcours d'inspection avec les limites connues : `documentation/GUIDE_PREMIERE_INSPECTION_GLUCk_ONE.md`.
- Audits : `documentation/AUDIT_INITIAL_GLUCk_ONE.md`, `documentation/AUDIT_SECURITE_APPROFONDI.md` et `documentation/RAPPORT_SECURITE.md`.
- GitHub Actions : workflow publié dans `.github/workflows/ci.yml`. Le run contrôlé avant cette mise à jour documentaire (3 novembre 2026, commit `d5a80d18`) a réussi pour Flutter, Admin et Gitleaks; le job Python a échoué sur `pip-audit`. Les journaux détaillés restent à examiner avant de conclure sur le risque de dépendance.
- Les preuves et dépendances externes encore requises sont dans `documentation/INTERVENTIONS_HUMAINES.md`.
