# GLUCK ONE

Premier dépôt de l’écosystème GLUCK ONE : application Flutter utilisateur, interface web GLUCK ONE ADMIN et backend FastAPI. Les sources sont organisées en trois projets distincts. Le backend est l’autorité pour les droits, comptes, abonnements, paiements et calculs partagés; l’application garde une base SQLite locale afin de saisir hors connexion.

## État de livraison

Le périmètre et les décisions sont consignés dans `ANALYSE_PROJET.md`. Le workflow `.github/workflows/ci.yml` valide l’analyse et les tests Flutter, les tests/audits backend, le build/audit Admin, les builds Release Android APK/AAB, le build Release Windows et Gitleaks. Les rapports dans `documentation/` donnent l’état précis des livrables et de leurs limites.

Les builds Android et Windows compilent en CI; aucun essai récent sur téléphone Android physique ni installateur Windows signé n’est attesté. Les builds Android Release restent non signés sans keystore protégé. Le staging Supabase isolé existe, mais le backend Render n’est pas encore relié à sa base; l’authentification réelle et les essais PayDunya Sandbox attendent cette connexion. Les paiements réels restent désactivés.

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
- GitHub Actions : consulter le statut courant de la [PR de stabilisation](https://github.com/Gluck-side/GLUCK-ONE/pull/3) avant tout déploiement; un ancien résultat ne prouve pas l’état du HEAD actuel.
- Les preuves et dépendances externes encore requises sont dans `documentation/INTERVENTIONS_HUMAINES.md`.
