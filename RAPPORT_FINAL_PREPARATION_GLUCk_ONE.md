# RAPPORT FINAL DE PRÉPARATION — GLUCK ONE

**Date : 4 novembre 2026**  
**Dépôt :** `Gluck-side/GLUCK-ONE`  
**Branche :** `stabilisation/preproduction`  
**Projet Supabase autorisé :** `GLUCK-ONE` — `ajdjswrdgcorthyedljo`  
**Verdict : NO-GO pour la préproduction commerciale.**

## Synthèse

Le socle local publié est cohérent et le dernier run GitHub Actions connu est vert. Le projet Supabase staging est réel, actif et en PostgreSQL 17.11; ses migrations ont bien créé le schéma GLUCK ONE. Plusieurs contrôles RLS en lecture seule confirment les protections attendues. Le lancement reste bloqué par l’historique de migrations qui ne correspond pas aux horodatages locaux, l’absence de comptes Supabase Auth de test, l’absence de test PayDunya Sandbox réel, l’absence de sauvegarde/restauration vérifiée et l’absence de qualification des builds actuels sur les plateformes cibles.

Cette mission a ajouté à la console Super Administrateur une page de préparation au lancement qui expose les preuves live disponibles et marque explicitement les contrôles externes comme bloqués ou non vérifiés. Elle ne simule aucune connexion, sauvegarde ou transaction.

## 1. État GitHub

| Contrôle | État | Preuve |
|---|---|---|
| Branche au début de la mission | VALIDÉ | `stabilisation/preproduction` |
| Commit au début de la mission | VALIDÉ | `ff71f9310f3d501e8b631bf3003de243e703356d` |
| Checkout propre au début | VALIDÉ | `git status` propre et `origin/stabilisation/preproduction` égal au HEAD |
| PR #1 | VALIDÉ | ouverte vers `main`, non fusionnée; head `ff71f93` |
| GitHub Actions avant les changements de cette mission | VALIDÉ | run quality #18, SHA `ff71f93`, quatre jobs réussis |
| CI après les changements de cette mission | À EXÉCUTER | déclenchée après le push du commit de ce rapport |

Le run #18 a réussi les jobs **Python tests and security checks**, **Admin build and dependency audit**, **Flutter static analysis and unit tests**, et **Gitleaks source scan** : [run GitHub Actions #18](https://github.com/Gluck-side/GLUCK-ONE/actions/runs/41745666581). La PR #1 est restée ouverte et non fusionnée au dernier contrôle.

## 2. Changements locaux réalisés

- [gluck_one_admin/src/main.tsx](gluck_one_admin/src/main.tsx) : ajout de l’onglet « Préparation au lancement », d’un verdict global NO-GO, des contrôles live API/base, du rôle de la session, des paramètres de paiement et de formules, ainsi que des contrôles externes explicitement non vérifiés.
- [gluck_one_admin/src/style.css](gluck_one_admin/src/style.css) : styles responsives et lisibles pour les états VALIDÉ, AVERTISSEMENT, BLOQUÉ et NON VÉRIFIÉ.
- Les états de migrations, Auth/RLS, sauvegardes, paiements Sandbox et builds sont accompagnés de leur source et d’une action corrective. Aucun contrôle non exécuté n’est présenté comme validé.
- Aucun fichier de configuration, code backend, code Flutter, migration ou donnée distante n’a été modifié pendant cette mission.

## 3. Supabase staging

### Identité et état

| Contrôle | État | Résultat |
|---|---|---|
| Projet cible | VALIDÉ | `GLUCK-ONE`, ref `ajdjswrdgcorthyedljo` |
| État du service | VALIDÉ | `ACTIVE_HEALTHY` |
| PostgreSQL | VALIDÉ | 17.11.0.011, région `eu-central-1` |
| Schéma public | VALIDÉ | 21 tables, 49 politiques, 54 clés étrangères, 59 index |
| Utilisateurs Auth / profils / workspaces | BLOQUÉ pour E2E | 0 / 0 / 0 |

Toutes les requêtes SQL exécutées dans cette mission étaient en lecture seule. Aucun changement n’a été envoyé au staging et aucune production n’a été contactée.

### Migrations et historique

Les dix migrations métier existent localement et les dix correspondantes sont présentes dans le ledger distant. Le schéma staging est donc créé. En revanche, les versions du ledger distant diffèrent des versions de fichiers locaux :

| Migration | Version locale | Version distante |
|---|---:|---:|
| `gluck_one_initial` | `20261102160850` | `20261103235729` |
| `harden_rls_auto_enable` | `20261102160921` | `20261103235753` |
| `gluck_one_multi_workspace` | `20261102160924` | `20261104000532` |
| `dynamic_subscription_catalog` | `20261103092901` | `20261104000622` |
| `sync_server_created_at` | `20261103173000` | `20261104000642` |
| `workspace_operation_idempotency` | `20261103190000` | `20261104000701` |
| `workspace_specialized_roles` | `20261103190100` | `20261104000712` |
| `workspace_invitation_seats` | `20261104100000` | `20261104000732` |
| `platform_support_defaults` | `20261105110000` | `20261104000743` |
| `payment_provider_admin_controls` | `20261106100000` | `20261104000804` |

Le CLI officiel Supabase `3.0.0` a été lancé via `npx`; son aide confirme que la réparation distante doit utiliser `supabase migration repair <versions> --status applied|reverted --remote=<ref>`. Le ref local sous `supabase/.temp/project-ref` est bien `ajdjswrdgcorthyedljo`. Le package CLI a été exécuté sans installation globale et avec la télémétrie désactivée.

La réparation n’a pas été exécutée : aucune session CLI locale ni mot de passe DB n’est disponible dans cet environnement. La liste distante a été lue par le connecteur Supabase, mais cela ne remplace pas l’authentification CLI requise pour `migration repair`. **Ne pas modifier `supabase_migrations.schema_migrations` par SQL et ne pas exécuter `db push` avant l’alignement officiel.** Les deux réparations devront être suivies d’un nouveau `migration list --remote=ajdjswrdgcorthyedljo` et d’une comparaison complète avant toute suite.

### Sécurité et isolation

- Les 21 tables publiques ont RLS activé et forcé.
- `public.rls_auto_enable()` appartient à `postgres`, est `SECURITY DEFINER`, fixe `search_path=pg_catalog`, et ne peut pas être exécutée par `anon`, `authenticated` ou `service_role`.
- Le trigger DDL `ensure_rls` est actif pour `CREATE TABLE`, `CREATE TABLE AS` et `SELECT INTO`. La fonction active RLS; elle ne crée pas de politiques. Une nouvelle table sans politique reste donc fermée par défaut.
- Les quatre tables sans politique (`admin_audit_log`, `payment_provider_settings`, `platform_settings`, `subscription_plans`) n’accordent aucun privilège de table effectif à `anon` ou `authenticated`. Les politiques RLS n’étaient pas le seul contrôle : les droits SQL clients sont également absents.
- L’advisor signale ces quatre tables en niveau INFO, ce qui reflète leur absence de politique. La vérification des droits clients confirme qu’elles ne sont pas accessibles via ces rôles. L’accès du backend staging aux tables privées n’a pas été testé, car aucun backend staging n’est connecté ici.
- Les politiques sur `profiles` et `workspace_members` ont trois avertissements de performance `auth_rls_initplan`. L’advisor signale 35 clés étrangères sans index couvrant. Les chemins métier consultés montrent notamment une lecture fréquente des lignes de vente par `sale_id`; d’autres clés servent surtout de référence/audit. Aucun index distant n’a été ajouté sans possibilité de migration versionnée alignée.
- Onze index sont signalés inutilisés. La base de staging est vide; ces compteurs ne constituent pas une preuve d’inutilité à long terme et ne justifient aucune suppression.
- Un test transactionnel antérieur avec fixtures et privilèges temporaires a vérifié les tables `workspaces` et `products` entre un propriétaire, un membre autorisé et un utilisateur indépendant; résultats limités à leurs espaces attendus et transaction annulée par `ROLLBACK`. Il ne couvre pas encore toutes les tables, les sessions Auth ou les parcours HTTP.

### État commercial des données staging

Les prix et quotas correspondent aux valeurs V2 : BASIC 3 000 FCFA / 2 membres, STANDARD 7 500 FCFA / 5 membres, COMPLET 15 000 FCFA / 10 membres. Le propriétaire est inclus dans ces quotas. DISCOVERY est gratuit mais son quota de membres et l’inclusion du propriétaire sont `NULL`; aucune valeur n’a été inventée. Cette règle métier reste à décider avant d’ouvrir les invitations Discovery.

Le staging contient une ligne de configuration `paydunya`, activée pour les nouvelles demandes. Cela indique uniquement le réglage de base de données; cela **ne prouve ni la présence de clés dans l’environnement du backend, ni une connexion, ni un moyen de paiement disponible, ni un paiement Sandbox réussi**. Aucun numéro WhatsApp n’est configuré dans les paramètres plateforme.

## 4. Backend, Authentification et rôles

| Contrôle | État | Limite |
|---|---|---|
| Autorisation admin côté backend | PARTIEL | Les routes vérifient le rôle; test CI réussi. Un compte Auth staging non privilégié n’a pas encore été testé contre toutes les routes. |
| Connexion du backend à ce staging | NON VÉRIFIÉ | Aucune URL/identité backend staging de bout en bout. |
| Inscription, connexion, rafraîchissement et révocation Supabase Auth | NON VÉRIFIÉ | Aucun utilisateur Auth staging. |
| Invitations et quotas | PARTIEL | Migrations et logique existent; pas de test HTTP concurrent réel sur PostgreSQL staging. |
| Tickets, annonces, notifications, incidents, suspension comptes/espaces | NON IMPLÉMENTÉ | Pas de backend opérationnel ni d’interface; aucune simulation ajoutée. |
| Sauvegarde et restauration | BLOQUÉ | Aucun historique accessible et aucun exercice de restauration isolée vérifié. |

## 5. Paiements PayDunya

Le backend garde le mode Sandbox, refuse le mode Live sans autorisation séparée, protège les clés dans la configuration serveur, vérifie l’empreinte SHA-512 documentée, le statut relu auprès du fournisseur, la référence, le token, le workspace, le plan, la durée et le montant avant activation. Les notifications répétées sont traitées de manière idempotente. Le contrat n’a pas été testé contre PayDunya : identifiants Sandbox, URL IPN HTTPS et compte marchand ne sont pas disponibles.

| Scénario | État |
|---|---|
| Checkout Sandbox simulé par tests HTTP mockés | PARTIEL / testé localement avant cette mission |
| Statuts confirmé, refusé, montant incorrect, empreinte invalide et doublon | PARTIEL / couverts par tests automatisés simulés |
| Confirmation réelle via PayDunya Sandbox | BLOQUÉ |
| Vérification réelle IPN HTTPS et délais fournisseur | BLOQUÉ |
| Paiement réel ou PayDunya Live | NON EFFECTUÉ |

La documentation PayDunya confirme l’endpoint Sandbox de création/confirmation, la réponse de paiement et le hash MasterKey SHA-512; elle ne permet pas de confirmer les méthodes activées sur le compte marchand GLUCK SIDE. [Documentation officielle HTTP/JSON PayDunya](https://developers.paydunya.com/doc/EN/http_json)

## 6. Administration Super Administrateur

Le panneau conserve ses fonctions existantes : consultation des utilisateurs, workspaces, abonnements, paiements, formules, paramètres PayDunya et contact WhatsApp; actions sensibles autorisées par le backend et historisées. La nouvelle page « Préparation au lancement » affiche l’état live API/base et les données de configuration disponibles, et nomme explicitement les contrôles non connectés.

La console ne contient toujours pas de suspension/réactivation de compte ou workspace, de gestion de tickets/annonces/notifications/incidents, ni de sauvegarde/restauration. Ces opérations dépendent de services et décisions qui ne sont pas présents dans le dépôt; elles ne sont pas présentées comme opérationnelles.

## 7. Flutter, Android, Windows et livrables

Aucun code Flutter n’a changé dans cette mission. Le workflow #18 précédent a réussi l’analyse Flutter et les tests unitaires sur le commit `ff71f93`; un smoke test AVD API 37 antérieur confirme le lancement de l’application Debug mais ne couvre pas les parcours métier connectés. Les APK/AAB et paquets Windows existants sont antérieurs à cette mission : ils ne sont pas déclarés reconstruits ni qualifiés pour le commit final.

Pas de build Release, pas de publication mobile/desktop, pas de parcours Auth/paiement connecté et pas de validation iOS/macOS effectués.

## 8. Tests réellement exécutés

| Vérification | Résultat |
|---|---|
| `pnpm run build` dans `gluck_one_admin` après le changement | RÉUSSI — `tsc --noEmit`, Vite 7.3.7, 71 modules, JS 491,10 kB / 140,89 kB gzip |
| `git diff --check` après changement Admin | RÉUSSI — aucun espace ou conflit de patch; avertissement de conversion de fins de ligne CRLF attendu |
| GitHub Actions quality #18 sur `ff71f93` | RÉUSSI — 4 jobs; antérieur au code de cette mission |
| Requêtes staging en lecture seule | RÉUSSIES — état projet, migrations, RLS, droits clients, fonction/trigger, comptes et catalogue |
| Requête de catalogue avec colonne `archived` | ÉCHEC de diagnostic (colonne réelle `archived_at`); corrigée en lecture seule, aucun effet sur les données |
| Réparation du ledger par CLI | NON EXÉCUTÉE — aucune session CLI/password DB disponible |
| Test HTTP complet Supabase Auth/PostgreSQL sur staging | NON EXÉCUTÉ |
| PayDunya Sandbox réel / paiement réel | NON EXÉCUTÉ / interdit pour Live |
| Backend et Flutter locaux après le changement UI | NON RELANCÉS — aucun fichier backend/Flutter modifié; leur couverture est relancée par la CI après push |

## 9. Anomalies et risques classés

### Critiques — ouverts

1. Versions de migrations locales et ledger staging divergents; réparation officielle CLI encore nécessaire.
2. Aucun utilisateur Auth de test ni vérification HTTP réelle des rôles/RLS entre plusieurs workspaces.
3. Aucun exercice de sauvegarde/restauration prouvé.
4. Aucun paiement de bout en bout dans PayDunya Sandbox ni IPN HTTPS vérifié.

### Élevés — ouverts

1. Les changements concurrents d’invitations et quotas n’ont pas encore été testés sur PostgreSQL staging.
2. Le quota DISCOVERY reste indéfini.
3. Les builds courants Android et Windows ne sont pas reconstruits/qualifiés sur le commit candidat.
4. Certaines routes admin n’ont pas de test réel de refus sur un utilisateur Auth ordinaire staging.

### Moyens — ouverts

1. Les demandes de support/tickets, messages système, notifications et suivi d’incidents ne sont pas intégrés.
2. Le numéro WhatsApp Business n’est pas configuré; l’ouverture Click-to-Chat multi-plateforme n’est pas testée dans cette mission.
3. Les advisors performance listent des index FK manquants et trois avertissements initplan; aucune DDL n’a été appliquée avant l’alignement du ledger.

## 10. Interventions humaines restantes — checklist unique

### Supabase staging

1. Dans un terminal Windows local, authentifier le CLI officiel avec `npx --yes supabase@3.0.0 login`; saisir le jeton uniquement à l’invite locale et ne pas le transmettre à Codex. Confirmer l’accès DB au projet ref `ajdjswrdgcorthyedljo` via le mécanisme CLI local sécurisé; ne jamais placer le mot de passe dans Git, un fichier du dépôt ou le chat.
2. Confirmer que l’environnement local CLI pointe uniquement vers ce staging. Codex reprendra alors `migration list`, réparera le ledger avec `migration repair`, relira le ledger et n’exécutera aucun `db push` si un seul élément diffère.
3. Créer des comptes de test contrôlés pour au moins deux utilisateurs et préparer plusieurs workspaces; ne pas utiliser de comptes commerciaux réels. Après connexion du backend staging, Codex exécutera Auth, refus admin, isolation, invitations concurrentes et tests de quotas.
4. Vérifier la sauvegarde automatique offerte par le plan Supabase et convenir d’une fenêtre de restauration sur une copie staging isolée.

### Hébergement backend et PayDunya

1. Configurer dans le coffre de secrets du backend staging `DATABASE_URL`, l’issuer/JWKS Supabase, les variables PayDunya Sandbox et `PAYDUNYA_CURRENCY=XOF`. Aucune clé ne doit passer par le chat ou être committée.
2. Fournir une URL HTTPS staging publique et configurer l’IPN PayDunya Sandbox. Le représentant habilité doit confirmer le compte marchand, les opérateurs réellement disponibles et le XOF.
3. Après cette configuration, Codex fera les tests Sandbox réussis, refusés, en attente, répétés et à montant invalide. Aucun paiement Live ne sera fait.

### Plateformes et opérations commerciales

1. Définir le quota DISCOVERY et son inclusion du propriétaire; les autres valeurs BASIC 2, STANDARD 5, COMPLET 10 sont confirmées et inchangées.
2. Configurer le numéro officiel WhatsApp Business dans la console, puis tester les plateformes cibles.
3. Fournir un appareil Android/émulateur et un poste Windows de validation quand le staging est joignable; Codex produira ensuite des builds datés à partir du commit candidat.
4. Examiner la PR #1. La fusion dans `main`, toute mise en production et l’ouverture commerciale restent des décisions séparées du propriétaire.

## 11. Prochaines étapes Codex après ces interventions

1. Terminer la réparation officielle des versions staging et confirmer qu’aucune migration n’est pendante.
2. Ajouter seulement les index justifiés par les requêtes fréquentes, dans une nouvelle migration versionnée après l’alignement et après résolution des horodatages futurs des deux dernières migrations locales.
3. Exécuter les tests Auth, RLS, PostgreSQL, rôles, quotas/invitations concurrentes et restauration sur staging isolé.
4. Tester PayDunya Sandbox réel sans jamais activer le mode Live.
5. Exécuter les parcours Android/Windows, refaire les builds nécessaires et vérifier leurs empreintes.
6. Traiter les nouveaux résultats GitHub Actions, conserver la PR #1 ouverte et actualiser les rapports.

## Verdict

**NO-GO — GLUCK ONE n’est pas prêt pour la préproduction commerciale.** Les validations locales et CI démontrent une bonne base de code et un schéma staging sécurisé, mais l’alignement du ledger, l’authentification réelle, la sauvegarde/restauration et le paiement Sandbox restent des contrôles critiques non clôturés. Aucun statut de build, de paiement, de sauvegarde ou d’isolation complète n’est inféré d’un simple build web ou de la présence d’une configuration.

## Actualisation — Console PayDunya et préparation Live — 4 novembre 2026

Cette section supersède uniquement l’état de la console PayDunya et les résultats de tests des paragraphes antérieurs; les blocages staging ci-dessus restent ouverts.

### État initial confirmé

- La connexion PayDunya côté backend existait déjà. `app/config.py` n’accepte que le mode `test`; `app/paydunya.py` pointe uniquement vers l’API Sandbox. Les paiements sont désactivés quand `APP_ENV=production`. Aucun mode Live fonctionnel n’est présent.
- La console Admin avait déjà une page de préparation générale et un réglage du prestataire relié au backend. La liste des paiements était réelle, mais sans recherche, filtres ni détail de transaction. Les événements IPN n’étaient pas historisés de façon consultable.
- Les anciennes routes et tables YengaPay sont conservées. Aucune donnée transactionnelle n’a été supprimée.

### Modifications réalisées

- `gluck_one_backend/app/admin.py` : ajout de filtres serveur sur paiements, route détail protégée par rôle admin, événements d’audit associés et statistiques paydunya. L’API retourne des indicateurs HTTPS sans révéler les URLs; cette vérification de forme ne prétend pas tester la joignabilité.
- `gluck_one_backend/app/payment_routes.py` : consignation des IPN authentifiés, sans hash ni corps brut. Le verrou de paiement reste détenu jusqu’à la confirmation serveur; aucun commit d’audit anticipé ne libère le verrou pendant l’appel fournisseur.
- `gluck_one_admin/src/main.tsx` et `src/style.css` : filtres et détail des paiements réellement enregistrés, indicateurs dynamiques, et checklist dédiée au Live détaillant ce qui est validé, incomplet ou bloqué. La page n’active pas Live et ne montre aucun secret ni lien de checkout.
- Tests ajoutés dans `gluck_one_backend/tests/test_admin.py` et `tests/test_paydunya.py`.
- Guide créé : [PAYDUNYA_PREPARATION_LIVE.md](documentation/PAYDUNYA_PREPARATION_LIVE.md). Les rapports de tests, d’avancement et d’interventions ont été actualisés.

### Tests exécutés

- Backend complet : **149 tests réussis, 0 échec**, 24,84 s, via `.venv\Scripts\python.exe -m pytest -q -p no:cacheprovider`.
- Administration Web : `tsc --noEmit` et Vite 7.3.7 réussis; 71 modules. JavaScript 506,16 kB (144,40 kB gzip), CSS 8,23 kB (2,43 kB gzip). Vite a averti que le chunk JavaScript dépasse 500 kB. Le build a écrit hors du dépôt.
- Le build Vite avec chargeur de configuration par défaut a été empêché par un EPERM d’écriture sous `node_modules/.vite-temp`; le même build a réussi avec `--configLoader runner`.
- Pas de transaction PayDunya fournisseur réelle, pas de Live, pas de migration distante, pas de déploiement.

### Statut PayDunya Live

**Bloqué par conception et par des validations externes.** Le statut runtime ne peut prouver ni la validité des identifiants Sandbox, ni le bon acheminement d’un IPN public, ni une transaction fournisseur. Les IPN consignés par cette version ne sont pas rétroactifs. Les statuts du modèle restent `pending`, `verified`, `rejected`; le remboursement n’est pas implémenté. Le compte marchand, les méthodes, les règlements et les formalités restent à confirmer par le représentant habilité. La documentation officielle de PayDunya distingue bien les URLs API test et production et demande le remplacement explicite des clés lors de la transition : [HTTP/JSON](https://developers.paydunya.com/doc/FR/http_json), [transition Production](https://developers.paydunya.com/doc/EN/passage_production).

### Actions restantes

1. Authentifier la CLI Supabase localement et fournir au prompt sécurisé le mot de passe du seul staging afin de reprendre l’alignement officiel de son ledger; aucun schéma distant n’a été modifié par cette mission.
2. Configurer les identifiants Sandbox dans le coffre de l’hébergement staging, une URL IPN HTTPS publique et terminer un test fournisseur Sandbox réussi puis refusé/annulé.
3. Effectuer les tests Auth/RLS et multi-workspaces avec comptes de test dédiés, puis vérifier une restauration sur copie isolée.
4. Examiner la CI après push, maintenir la PR #1 ouverte, et faire les tests connectés Android/Windows quand le staging est prêt.
5. Terminer les décisions/opérations humaines regroupées dans [INTERVENTIONS_HUMAINES.md](documentation/INTERVENTIONS_HUMAINES.md), puis seulement instruire séparément le lancement Live.

**Verdict inchangé : NO-GO pour la préproduction commerciale.** Les modifications locales ne clôturent pas les validations staging et n’autorisent pas une activation Live.


## Clôture CI et synchronisation Git — 4 novembre 2026

Le commit `d1847ecefeb0aa064d0f236e6f0c9a0824666e4d` est le HEAD de `stabilisation/preproduction` sur GitHub et dans le checkout local; l'arbre de travail et l'index sont propres. La branche distante a été vérifiée via le connecteur GitHub. Le Git Credential Manager local reste bloqué par `NtCreateDirectoryObject: Access is denied`; aucune authentification n'a été contournée.

Le workflow `quality` **#23** ([run 41793803676](https://github.com/Gluck-side/GLUCK-ONE/actions/runs/41793803676)) est terminé avec succès sur ce SHA. Les quatre jobs sont verts : tests/audit Python, build/audit Admin, analyse/tests Flutter et scan Gitleaks. La [PR #1](https://github.com/Gluck-side/GLUCK-ONE/pull/1) est ouverte, non fusionnée, vers `main`.

La CI ne couvre pas une migration Supabase, les tests Auth/RLS sur le staging réel, une restauration, un paiement marchand PayDunya Sandbox, ni les essais E2E sur appareils. Aucun déploiement ni paiement réel n'a été fait. **Verdict maintenu : NO-GO commercial** tant que ces preuves et les validations marchandes requises manquent.


### Réserve financière — devise de confirmation PayDunya

Le test ajouté rejette une devise explicitement incompatible. Cependant, l’exemple officiel de confirmation PayDunya ne garantit pas de champ devise obligatoire; lorsque ce champ manque, le backend dépend du réglage XOF configuré et de la devise réelle du compte marchand. Le représentant habilité doit confirmer XOF dans PayDunya avant le paiement Sandbox, et cette vérification doit figurer dans le dossier de préproduction. La console ne doit pas présenter la devise comme confirmée par transaction sans champ fournisseur ou preuve équivalente.


## Preuve CI finale après le test de devise — 4 novembre 2026

Le commit de code/tests `ffb5cf0a051a4511735b01ad10e06417ad2c766e` est le HEAD vérifié de `stabilisation/preproduction`. GitHub Actions [quality #27](https://github.com/Gluck-side/GLUCK-ONE/actions/runs/41799122249) a réussi : Python/tests et sécurité, build/audit Admin, analyse/tests Flutter et Gitleaks. Il comprend le cas négatif qui rejette une devise PayDunya explicitement différente de XOF. Le checkout local est aligné et propre. La PR #1 reste ouverte, non fusionnée.

Le test PayDunya ciblé local a affiché 13 réussites, mais la commande PowerShell ne s’est pas terminée normalement; seul le run CI est retenu comme validation propre de ce test. Le verdict commercial reste NO-GO : staging/Auth/RLS/restauration, paiement marchand Sandbox et confirmation XOF du compte restent requis.
