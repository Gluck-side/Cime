# Rapport de stabilisation, paiement et préparation de préproduction

**Projet :** GLUCK ONE
**Date du contrôle :** 3 novembre 2026
**Branche locale :** `stabilisation/preproduction`
**Commit de base :** `e114ee8cf241ab4c16c44ee3d8d20c6528055e74`
**Cible distante :** `Gluck-side/GLUCK-ONE`, branche `stabilisation/preproduction`

## Verdict

**NON PRÊT POUR PRÉPRODUCTION.** Les contrôles locaux du code sont en grande partie réussis. Le run GitHub Actions réel sur `d0074b2` a échoué uniquement au contrôle Gitleaks; ce finding a été trié et corrigé localement, mais attend une nouvelle exécution distante. Un projet Supabase staging distinct, les contrôles PostgreSQL 17/Auth/RLS/restauration, un test marchand PayDunya Sandbox et les essais sur appareil Android manquent toujours. Aucune production n'a été touchée; aucun paiement réel n'a été tenté.

## État GitHub

- Le worktree est sur `stabilisation/preproduction` avec base locale `e114ee8cf241ab4c16c44ee3d8d20c6528055e74`.
- Commit local code/app/backend/admin/tests/migrations : `59c7fbe` (`feat: complete preproduction workspace and PayDunya flows`). Le commit documentation séparé est encore à créer.
- Commit documentation : `d0074b238273c7b1346836f96f0199b56f550997`. Le push a créé `origin/stabilisation/preproduction`; le SHA distant a été vérifié égal au HEAD local.
- `.github/workflows/ci.yml` a été modifié pour déclencher le workflow `quality` sur `stabilisation/**`.
- Git Credential Manager a finalement authentifié le push normal; le refus précédent de lancer le processus enfant n'a pas empêché cette publication.
- Le dépôt de travail contenait des modifications locales non publiées. Le dossier temporaire `gluck_one_app/codex_test_tmp` est conservé et maintenant explicitement exclu par `.gitignore`.
- GitHub Actions run `41686381749` sur `d0074b2` : Python, Flutter et Admin réussis; Gitleaks en échec. Le run PR `41686695487` a répété l'échec Gitleaks; ses autres jobs se terminaient encore au dernier contrôle.
- La PR [#1](https://github.com/Gluck-side/GLUCK-ONE/pull/1) est ouverte de `stabilisation/preproduction` vers `main`, en attente de revue; aucune fusion n'a eu lieu.

## PayDunya — migration depuis YengaPay

- Les nouvelles intentions de paiement d'abonnement utilisent l'API HTTP/JSON PayDunya Sandbox. Le parcours YengaPay reste disponible uniquement pour traiter les transactions historiques; ses anciens enregistrements ne sont ni supprimés ni réécrits.
- Les clés `PAYDUNYA_MASTER_KEY`, `PAYDUNYA_PRIVATE_KEY` et `PAYDUNYA_TOKEN` sont consommées par le backend. Aucun secret n'est fourni à Flutter ou au bundle React. Les exemples contiennent des valeurs manifestement fictives `replace_with_...`.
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
| Bandit `-q -ll -r app` | Code de sortie 0, aucun finding | Contrôle local |
| Flutter `analyze --no-pub` | Aucun problème détecté | Analyse locale |
| Flutter `test --no-pub` | 15 réussis | Tests unitaires/widget; aucun parcours réseau réel |
| Administration `pnpm run build` | Réussi, TypeScript/Vite, 71 modules | Aucun déploiement distant |
| `pnpm audit --prod` | Aucune vulnérabilité connue | Dépendances de production web |
| Android APK Debug | Build réussi; SHA-256 `D897DB51E2C6BEB31CAB62820BDE44EF9B6CD7A6E1822EE95092B4B0A8E0E056`; 185 545 220 octets | Aucun appareil/émulateur détecté; APK Debug non destiné à distribution |
| Windows Debug | Build réussi; SHA-256 exe `70DC7EA50033FA7921261B18416C78246CBD9B673814D0A86C1851EA64F8A0F3` | Pas d'installateur signé, ni validation visuelle/manuelle |
| Supabase/PostgreSQL | Préparation documentaire et migrations locales disponibles | Pas de projet staging, pas de migration distante ou test PostgreSQL 17/Auth/RLS/restauration |
| Gitleaks 8.30.1, archive source propre après correction locale | Aucune fuite détectée | Nouveau run GitHub après le commit de correction encore requis |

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

1. Examiner la PR #1 et le nouveau résultat GitHub Actions après publication de la correction Gitleaks. Ne pas fusionner sans décision séparée. Aucun secret ne doit être copié dans le chat.
2. Donner accès à un projet Supabase staging distinct de production; les migrations pourront y être appliquées après vérification du Project Ref, sauvegarde staging et autorisation explicite de staging.
3. Configurer les trois clés PayDunya Sandbox et `PAYDUNYA_CURRENCY=XOF` dans le coffre du backend staging; confirmer la devise dans l'application marchande. L'endpoint IPN doit ensuite être exposé en HTTPS et déclaré dans l'application Sandbox.
4. Connecter un appareil Android ou lancer un émulateur pour les parcours de bout en bout.
5. Créer et examiner une PR de `stabilisation/preproduction` vers `main`; aucune fusion n'est incluse dans cette mission.

## Références de déploiement

- Préparation Supabase staging : `documentation/PREPRODUCTION_STAGING.md`.
- Configuration et essais PayDunya : `documentation/PAYDUNYA.md`.
- Résultats locaux et limites : `documentation/RAPPORT_TESTS.md`.
- Sécurité : `documentation/RAPPORT_SECURITE.md`.

## Mise à jour finale — CI GitHub vérifiée — 3 novembre 2026

- Commit distant vérifié : `6ab7fd27e0af233ce27039f46c3f1bdeee0d94f4`; branche locale et `origin/stabilisation/preproduction` étaient égales au contrôle.
- Les deux exécutions GitHub Actions sur ce commit sont réussies : [run #8](https://github.com/Gluck-side/GLUCK-ONE/actions/runs/41690402085) et [run #9](https://github.com/Gluck-side/GLUCK-ONE/actions/runs/41690410678). Pour chacune, Python/tests et audit, analyse/tests Flutter, scan Gitleaks, build/audit Admin ont terminé avec succès.
- La [PR #1](https://github.com/Gluck-side/GLUCK-ONE/pull/1) cible `main`, reste ouverte et n'est pas fusionnée.
- L'ancien blocage Gitleaks est corrigé et vérifié en CI. Cela ne prouve pas l'absence absolue de secrets hors des contenus scannés; aucun secret opérationnel n'a été confirmé par ce triage.
- Les validations locales consignées plus haut restent des preuves distinctes; aucune nouvelle compilation locale n'a été relancée dans cette reprise.

**Verdict : NON PRÊT POUR PRÉPRODUCTION.** La CI GitHub est verte, mais aucun staging Supabase distant n'a été validé, aucun essai marchand PayDunya Sandbox n'a eu lieu, et les parcours Android sur appareil restent à exécuter.

### Interventions humaines encore nécessaires

1. Examiner la PR #1; aucune fusion n'est autorisée dans cette mission.
2. Mettre à disposition un projet Supabase staging distinct et son accès via le coffre/CLI local. Les migrations staging attendent une sauvegarde vérifiée et une autorisation distincte.
3. Configurer les valeurs PayDunya Sandbox dans le gestionnaire de secrets du backend de staging, confirmer XOF et fournir une URL HTTPS de callback après déploiement staging. Aucun secret ne doit être transmis dans le chat.
4. Connecter un appareil Android ou démarrer un émulateur pour les tests E2E.

## Reprise Git et CI — 3 novembre 2026

GCM 2.9.1; fetch réussi avec les droits du poste. Fast-forward sans réécriture à `43052703247c5f1717d8e9423e50789860a3ec8e`; HEAD local=origin, arbre propre. Les rapports locaux préexistants sont sauvegardés dans `stash@{0}`. PR #1 ouverte et non fusionnée. Actions #13 sur le HEAD : Python/sécurité, Flutter, Gitleaks et Admin, tous réussis.

## Smoke test Android — 3 novembre 2026

L’AVD API 37 a installé et lancé l’APK Debug; le processus et l’activité sont actifs, sans FATAL EXCEPTION. Émulateur arrêté sans effacement. Les E2E nécessitant comptes, backend et PayDunya Sandbox restent ouverts.
