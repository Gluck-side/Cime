# Rapport de stabilisation, paiement et préparation de préproduction

**Projet :** GLUCK ONE
**Date du contrôle :** 3 novembre 2026
**Branche locale :** `stabilisation/preproduction`
**Commit de base :** `e114ee8cf241ab4c16c44ee3d8d20c6528055e74`
**Cible distante :** `Gluck-side/GLUCK-ONE`, branche `stabilisation/preproduction`

## Verdict

**NON PRÊT POUR PRÉPRODUCTION.** Les contrôles locaux du code sont en grande partie réussis. Il manque toutefois un run GitHub Actions réel sur le commit publié, un projet Supabase staging distinct et vérifié, les contrôles PostgreSQL 17/Auth/RLS/restauration, un test marchand PayDunya Sandbox et les essais sur appareil Android. Aucune production n'a été touchée; aucun paiement réel n'a été tenté.

## État GitHub

- Le worktree est sur `stabilisation/preproduction` avec base locale `e114ee8cf241ab4c16c44ee3d8d20c6528055e74`.
- Commit local code/app/backend/admin/tests/migrations : `59c7fbe` (`feat: complete preproduction workspace and PayDunya flows`). Le commit documentation séparé est encore à créer.
- `.github/workflows/ci.yml` a été modifié pour déclencher le workflow `quality` sur `stabilisation/**`.
- L'accès distant Git précédemment vérifié a échoué au lancement de Git Credential Manager (`NtCreateDirectoryObject 0xC0000022`), suivi d'une absence d'identifiants interactifs. Cette mission ne possède pas de preuve récente d'un push ni des commits distants.
- Le dépôt de travail contenait des modifications locales non publiées. Le dossier temporaire `gluck_one_app/codex_test_tmp` est conservé et maintenant explicitement exclu par `.gitignore`.
- Le premier commit local est créé. Le second commit documentaire et le push restent à confirmer dans l'historique d'exécution de cette mission. Tant que l'authentification ne fonctionne pas, aucun run Actions sur ce lot ni aucune PR ne peut être attesté.
- Aucun accès distant permettant de créer une PR n'est actuellement disponible; la PR vers `main` ne doit pas être fusionnée.

## PayDunya — migration depuis YengaPay

- Les nouvelles intentions de paiement d'abonnement utilisent l'API HTTP/JSON PayDunya Sandbox. Le parcours YengaPay reste disponible uniquement pour traiter les transactions historiques; ses anciens enregistrements ne sont ni supprimés ni réécrits.
- Les clés `PAYDUNYA_MASTER_KEY`, `PAYDUNYA_PRIVATE_KEY` et `PAYDUNYA_TOKEN` sont consommées par le backend. Aucun secret n'est fourni à Flutter ou au bundle React. Les exemples de configuration ont des valeurs vides.
- L'API Sandbox fixe le mode d'exécution; la production refuse les nouvelles intentions. L'activation d'un abonnement exige une lecture d'état serveur, empreinte conforme, statut terminé, XOF confirmé par configuration, montant exact, référence, token, workspace, plan et durée concordants.
- La création est idempotente vis-à-vis d'une demande en attente par workspace/formule/durée; une issue réseau ambiguë conserve la référence pour rapprochement. Le webhook est signé, puis le backend relit l'état chez PayDunya avant traitement. Les transactions vérifiées répétées sont idempotentes.
- Les tests de facture et IPN sont simulés localement. Aucun appel PayDunya externe et aucun paiement Sandbox n'ont été exécutés, bien que le propriétaire indique posséder des clés Sandbox localement : elles ne sont pas disponibles dans l'environnement serveur Codex et ne doivent pas être envoyées dans le chat.
- L'endpoint local `/api/v1/webhooks/paydunya` est implémenté. Il ne peut pas recevoir d'IPN fournisseur avant la création d'une URL HTTPS publique de staging et sa configuration dans PayDunya.

## Tests et builds locaux

| Contrôle | Résultat observé | Limite |
|---|---|---|
| Backend `pytest -q -p no:cacheprovider` | 145 réussis, aucun échec | Tests SQLite/API locaux, pas PostgreSQL distant |
| `pip check` | Aucune dépendance cassée | Contrôle local |
| `pip-audit --local --progress-spinner off` | Aucune vulnérabilité connue après correction | Avertissement d'accès au cache Windows; audit exact `-r requirements.txt` resté sans résultat et interrompu |
| Bandit `-q -ll -r app` | Aucun finding affiché | Run GitHub distant à obtenir |
| Flutter `analyze --no-pub` | Aucun problème détecté | Analyse locale |
| Flutter `test --no-pub` | 15 réussis | Tests unitaires/widget; aucun parcours réseau réel |
| Administration `pnpm run build` | Réussi, TypeScript/Vite, 71 modules | Aucun déploiement distant |
| `pnpm audit --prod` | Aucune vulnérabilité connue | Dépendances de production web |
| Android APK Debug | Build réussi; SHA-256 `D897DB51E2C6BEB31CAB62820BDE44EF9B6CD7A6E1822EE95092B4B0A8E0E056`; 185 545 220 octets | Aucun appareil/émulateur détecté; APK Debug non destiné à distribution |
| Windows Debug | Build réussi; SHA-256 exe `70DC7EA50033FA7921261B18416C78246CBD9B673814D0A86C1851EA64F8A0F3` | Pas d'installateur signé, ni validation visuelle/manuelle |
| Supabase/PostgreSQL | Préparation documentaire et migrations locales disponibles | Pas de projet staging, pas de migration distante ou test PostgreSQL 17/Auth/RLS/restauration |

La cause exacte d'un ancien échec `pip-audit` sur GitHub Actions ne peut pas être affirmée sans son journal. L'analyse de l'environnement présent a révélé que `requirements.txt` bloquait Starlette sous la version corrective et limitait pytest à 8.x. Ces contraintes ont été ajustées; la compatibilité locale et l'audit installé sont vérifiés, tandis que l'audit GitHub demeure le contrôle final.

## Fichiers et domaines modifiés

- Backend FastAPI, modèles et migrations Alembic : paiements, abonnements, workspaces, invitations, assistance et readiness.
- Migrations Supabase locales : catalogue d'abonnements, workspaces, idempotence, rôles/quota d'invitations et contact plateforme.
- Flutter : parcours abonnements, support WhatsApp configurable, workspaces/invitations et tests associés.
- Console React/Vite : paramètres plateforme, quotas et état des transactions/intégrations.
- `.env.example`, `.gitignore`, dépendances Python et workflow Actions.
- Documentation des paiements, préproduction, sécurité, tests et avancement.

Les fichiers `*.env` réels, caches, sorties de build et `gluck_one_app/codex_test_tmp` doivent rester hors des commits. Le répertoire temporaire n'a pas été supprimé.

## Interventions à effectuer

1. Authentifier Git Credential Manager via le navigateur Windows si nécessaire, puis confirmer que le push vers `stabilisation/preproduction` et le run Actions sont visibles sur GitHub. Aucun secret ne doit être copié dans le chat.
2. Donner accès à un projet Supabase staging distinct de production; les migrations pourront y être appliquées après vérification du Project Ref, sauvegarde staging et autorisation explicite de staging.
3. Configurer les trois clés PayDunya Sandbox et `PAYDUNYA_CURRENCY=XOF` dans le coffre du backend staging; confirmer la devise dans l'application marchande. L'endpoint IPN doit ensuite être exposé en HTTPS et déclaré dans l'application Sandbox.
4. Connecter un appareil Android ou lancer un émulateur pour les parcours de bout en bout.
5. Créer et examiner une PR de `stabilisation/preproduction` vers `main`; aucune fusion n'est incluse dans cette mission.

## Références de déploiement

- Préparation Supabase staging : `documentation/PREPRODUCTION_STAGING.md`.
- Configuration et essais PayDunya : `documentation/PAYDUNYA.md`.
- Résultats locaux et limites : `documentation/RAPPORT_TESTS.md`.
- Sécurité : `documentation/RAPPORT_SECURITE.md`.
