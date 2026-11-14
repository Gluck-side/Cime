# Mise à jour de sécurité — staging — 7 novembre 2026

> **État courant au 11 novembre 2026 :** voir [l’état de préparation commerciale](ETAT_COMMERCIALISATION_2026-11-11.md), qui consigne les advisories relus après application des migrations de staging.

- CI [quality #52](https://github.com/Gluck-side/GLUCK-ONE/actions/runs/42372376648) réussie pour Flutter, backend, Admin, Android, Windows et Gitleaks sur le commit de code `aace77c710c209cf0ee44dcc956f594e2baff7e7`.
- Migration `20261107122223_rls_policy_cleanup` appliquée au projet isolé `GLUCK-ONE-STAGING` (`sytvjinzmrjrrmztufsd`) seulement. Les dix politiques deny-all visées sont conservées mais ne s’appliquent plus au rôle `authenticated`; trois politiques utilisateur évaluent `auth.uid()` via un initplan.
- Les advisories ne signalent plus les politiques permissives redondantes ni les filtres RLS auth initplan. Les alertes « RLS activé, sans politique » concernent quatre tables d’administration/configuration et sont informatives. Advisories santé vides.
- Restent 35 clés étrangères sans index couvrant et 15 index signalés inutilisés. Pas de changement d’index effectué sur une base staging vide.
- Comptes Auth, profils, espaces, produits, ventes, abonnements et paiements staging : zéro. La connexion Render à PostgreSQL staging, les tests Auth/RLS sous JWT et l’isolation avec deux utilisateurs restent à faire.
- Production Supabase `ajdjswrdgcorthyedljo` n’a reçu aucune migration ou modification de configuration pendant cette campagne. Les paiements réels restent désactivés.

Les résultats sont ciblés sur le staging et les contrôles automatisés; ils ne constituent pas une certification générale de sécurité. Les limites documentées plus bas restent pertinentes jusqu’à leur vérification.

# Rapport de sécurité — CIME

**Statut : TERMINÉ PARTIELLEMENT — inspection locale réalisée, validation d'infrastructure bloquée par configuration humaine.**

## Résultats exécutés

- Gitleaks 8.30.1 : 0 détection dans les sources, configurations, tests, sauvegardes et documentation analysés. Les grands binaires/builds ne faisaient pas partie de ce scan ciblé.
- `pnpm audit --prod` : aucune vulnérabilité connue signalée.
- Tests backend après correction ciblée : 56 réussis, 0 échec, 1 avertissement de dépréciation Starlette/AnyIO.
- Vérifications antérieures documentées : Flutter analyse propre, 2 tests Flutter, compilation Admin réussie.

## Contrôles non exécutés

`pip-audit` n'a pas pu être installé après deux tentatives dans le contexte d'exécution; Bandit, Semgrep, Trivy et OWASP ZAP n'ont pas été exécutés. Il n'existe pas de serveur PostgreSQL/Supabase de test configuré : RLS, rôle SQL, migration distante, restauration et concurrence réelle du webhook ne sont pas validés. Aucun paiement réel ni test de brute force n'a été tenté.

## Risques restant ouverts

- `must_change_pin` est posé à la réinitialisation mais le client n'oblige pas l'utilisateur à changer son PIN.
- Le PIN client est numérique sur six chiffres; les politiques anti-essais/MFA de Supabase n'ont pas été vérifiées.
- SQLite locale ne montre pas de chiffrement explicite; politique de sauvegarde mobile et Windows à déterminer.
- L'isolation des routes dépend aussi des filtres du backend car sa connexion PostgreSQL est privilégiée; test inter-utilisateurs local réussi, test RLS réel manquant.
- L'API ne dispose pas de rate limiting applicatif observé.
- Les builds Android actuels utilisent une signature debug; ils ne sont pas aptes à la publication.

Consulter `AUDIT_SECURITE_APPROFONDI.md` pour les preuves, les niveaux et les corrections recommandées. CIME n'est pas déclaré « 100 % sécurisé ».

## Audit indépendant — 2 novembre 2026

### Corrections vérifiées

- Le contrôle de quota inclut maintenant les ventes avec solde encore dû et refuse la création d’un nouveau crédit lorsque le plan a atteint `max_open_credits`. Test API local ajouté. Le règlement ultérieur des créances n’existe pas encore dans l’application; le plafond peut donc bloquer un commerçant tant qu’aucun mécanisme de clôture n’est livré.
- La confirmation d’une opération proposée par l’assistant applique maintenant le même contrôle de fonctionnalité de formule que la route de proposition. Test d’accès ajouté.
- L’activation manuelle relie l’enregistrement de paiement à l’abonnement et conserve plan et mois; test d’association ajouté pour rendre l’audit d’abonnement cohérent.
- Les montants YengaPay sont comparés en `Decimal` et refusent les fractions, booléens ou valeurs invalides au lieu de tronquer. Une erreur réseau indéterminée conserve l’intention en attente et retourne sa référence pour rapprochement, sans prétendre que le paiement a échoué ni réussi.
- Une configuration avec `APP_ENV=production` refuse SQLite, URL Supabase modèle/non HTTPS et CORS non HTTPS générique. Cela protège contre certains défauts de configuration, mais ne valide pas les secrets, l’infrastructure ni le déploiement effectif.

**Résultat des tests après corrections :** `pytest -q` — 73 réussis, 0 échec, 1 avertissement de dépréciation Starlette/AnyIO. Tests locaux seulement.

### Risques inchangés ou nouvellement explicités

- Les tests utilisent SQLite et ne prouvent pas les politiques RLS, les droits PostgreSQL, l’isolation multi-organisation sur Supabase ni le verrouillage concurrent réel des webhooks.
- Il n’y a pas de test sandbox YengaPay : credentials marchands absents. Les tests locaux valident signature et cas de montant, pas le contrat réel du compte. Les notifications autres que `payment.success` sont ignorées et doivent être rapprochées selon le contrat marchand. Un incident réseau d’intention nécessite un processus opérationnel de rapprochement par référence.
- Le champ legacy `voice_minutes` n’est pas appliqué, vendu comme quota ni exposé dans l’API publique des abonnements; le droit de saisie vocale est disponible localement avec confirmation humaine. Les autres fonctions gardées « non implémentées » dans le registre ne deviennent pas disponibles en activant un droit de formule.
- `must_change_pin` est exposé par l’API mais aucune contrainte côté client ne bloque la navigation; la réinitialisation ne constitue pas encore un cycle de récupération complet. Les protections contre essais de PIN, MFA, révocation et sessions doivent être éprouvées dans le vrai projet.
- Aucun rate limiting, exercice de sauvegarde/restauration, test de charge, audit de licences exhaustif, scan SAST complet ni contrôle externe n’est prouvé.
- Les sommes de source avant corrections sont conservées dans `backups/final_audit_20261102/MANIFEST_AVANT_CORRECTIONS.csv`.

**Décision : NON VALIDÉ pour données réelles ou lancement public.** Les corrections de code ne remplacent pas la configuration et les vérifications d’infrastructure indiquées dans `INTERVENTIONS_HUMAINES.md`.

## Reprise stabilisation — contrôle local du 3 novembre 2026

- Aucun motif de secret n'a été trouvé dans le scan regex local des fichiers sources, configurations d'exemple, tests et documents modifiés/nouveaux (aucune valeur de secret n'est reproduite). `.env` est ignoré par Git et n'a pas été lu. Gitleaks n'est pas installé dans l'environnement courant; le résultat n'est donc pas un scan Gitleaks de l'historique complet.
- Les tests backend locaux passent : 133/133. Cela ne valide pas l'isolation sur Supabase RLS/PostgreSQL hébergé.
- Risque préproduction confirmé à traiter : le webhook YengaPay vérifie sa signature et sa référence, mais l'implémentation actuelle ne fait pas de vérification serveur de l'état final auprès du fournisseur et son intention reste liée au profil utilisateur plutôt qu'au workspace. Aucun paiement n'a été exécuté.
- Android APK Debug compilé, mais non installé sur appareil; la signature Debug n'est pas une signature de distribution.
- Aucun workflow GitHub n'a été exécuté pendant cette reprise. Aucun déploiement ni changement distant n'a eu lieu.

## Mise à jour PayDunya et audit des dépendances — 3 novembre 2026

- Les clés PayDunya sont déclarées `SecretStr` côté FastAPI, absentes des clients Flutter/React et non présentes dans l'environnement de travail contrôlé. `.env.example` ne contient que des valeurs vides. Aucun secret n'est reproduit dans ce rapport.
- Le code d'intégration limite l'API et l'URL checkout à l'environnement Sandbox. La route de nouvelles intentions est bloquée si `APP_ENV=production`. La redirection cliente ne valide pas un abonnement; l'IPN est vérifié par SHA-512, puis le serveur demande confirmation à PayDunya et compare token, référence, workspace, plan, durée, devise déclarée et montant avant activation. Les répétitions sont verrouillées et idempotentes.
- Le scan `pip-audit --local` de l'environnement après correction rapporte **aucune vulnérabilité connue**; l'environnement précédent exposait des avis concernant Starlette 0.52.1 et pytest 8.4.2. Le manifeste a supprimé la borne Starlette `<1` et élevé pytest au correctif minimal connu. L'audit pip du manifeste n'a pas pu être achevé localement; le run GitHub est requis pour validation indépendante.
- Bandit (`-q -ll`) n'a émis aucun finding. Le scan source local ne remplace pas Gitleaks/historique; le workflow inclut Gitleaks mais aucun résultat GitHub réel n'est encore disponible.
- Les tests synthétiques n'établissent pas la configuration du marchand, la signature IPN d'un événement réel, les opérateurs ou XOF effectifs, ni le comportement de l'infrastructure HTTPS. Aucun paiement Sandbox/réel n'a eu lieu.
- Risques ouverts : staging PostgreSQL/Auth/RLS absent; révocation/sessions et isolation inter-workspace non éprouvées sur Supabase; secrets Sandbox à installer dans un coffre; endpoint IPN sans URL publique HTTPS; aucun run CI distant sur le commit final.

## Résultat du triage Gitleaks — 3 novembre 2026

- Le premier scan GitHub a échoué. Le binaire officiel Gitleaks 8.30.1 a été exécuté localement sur une archive propre correspondant aux sources suivies. Les findings concernaient des noms de variables sans valeur dans deux exemples `.env.example` et une courte valeur de test PayDunya; ils ne contenaient pas de secret opérationnel. Les colonnes détectées correspondaient aux noms de variables.
- Les exemples ont été remplacés par des chaînes clairement factices `replace_with_...`; la fixture utilise un sentinelle court. Le scan local après correction termine avec **aucune fuite**. Le digest SHA-256 du binaire utilisé correspond au digest publié par GitHub. Les fichiers temporaires de l'outil et son rapport redacted restent sous `codex_test_tmp`, ignoré par Git.
- Aucun secret réel n'a été confirmé dans ces findings; aucune révocation n'est indiquée par ce contrôle. Le résultat doit encore être confirmé sur le nouveau run GitHub Actions après publication de la correction.

## Mise à jour sécurité CI — 3 novembre 2026

Le triage Gitleaks a été corrigé puis validé par deux exécutions GitHub Actions réussies sur `6ab7fd27e0af233ce27039f46c3f1bdeee0d94f4` : [run #8](https://github.com/Gluck-side/GLUCK-ONE/actions/runs/41690402085) et [run #9](https://github.com/Gluck-side/GLUCK-ONE/actions/runs/41690410678). Le job Gitleaks et les jobs Python/audit, Flutter et Admin sont verts sur les deux runs. Le premier échec demeure documenté comme finding non secret confirmé dans des exemples et une fixture, corrigé avant ces validations. Aucun paiement réel ni test de secrets de production n'a été réalisé; le contrôle CI ne constitue pas une certification de sécurité.

Les contrôles RLS, Auth, isolation inter-workspaces, gestion des secrets de staging et restauration restent non vérifiés sur Supabase staging.

## Réglage des paiements et vérification staging — 3 novembre 2026

La nouvelle route admin expose uniquement le statut de présence des credentials PayDunya (booléen), le mode Sandbox, et des états explicites non vérifiés pour la connexion et les méthodes de paiement. Aucun secret n’est renvoyé ni stocké dans le frontend. La bascule PayDunya est autorisée serveur uniquement au rôle `super_admin`, historisée avec avant/après, et bloque les nouvelles factures si désactivée. Le endpoint de checkout vérifie ce réglage avant d’appeler le fournisseur; les webhooks et paiements passés ne sont pas affectés.

Test automatisé : un utilisateur ordinaire ne peut pas administrer; `admin` ne peut pas modifier; `super_admin` peut modifier et l’action est journalisée. Des sentinelles de test dans l’environnement n’apparaissent pas dans la réponse JSON. La désactivation est testée avant tout appel fournisseur et ne crée aucune ligne de paiement.

Le projet Supabase identifié comme staging est vide, mais ses advisors 0028/0029 sont toujours présents. L’auto-review a rejeté l’application de la migration de schéma et demande une confirmation directe pour cette DDL précise. Aucun changement distant n’a été appliqué. Les contrôles de RLS, Auth, isolation, rotation de secrets et backup/restore attendent ces migrations et des tests dédiés.


## Supabase — vérification distante en lecture seule — 3 novembre 2026

Projet actif PostgreSQL 17 visible mais non désigné staging : 0 table publique, 0 migration enregistrée; `auth.users` existe. Supabase confirme 0028/0029 : `public.rls_auto_enable()`, owner postgres, SECURITY DEFINER, search_path pg_catalog, EXECUTE accessible à anon/authenticated/service_role; trigger DDL `ensure_rls` actif pour les CREATE TABLE concernés. La fonction active RLS mais ne crée pas de policy. Migration locale de durcissement existante, non appliquée. Pas de test Auth, RLS, isolation, backup ou restauration sur staging.

## Recontrôle staging après migrations — 4 novembre 2026

Cette section remplace les informations contradictoires précédentes sur l’identité du projet et l’application des migrations. Le projet `GLUCK-ONE` / `ajdjswrdgcorthyedljo` est le staging désigné par la mission et répond `ACTIVE_HEALTHY`, PostgreSQL 17.11. Dix migrations métier sont inscrites dans le ledger distant; les versions distantes diffèrent des dix versions de fichiers locaux et doivent être alignées avec le CLI officiel.

- 21/21 tables publiques ont RLS activé et forcé; 49 policies sont présentes.
- `rls_auto_enable`: propriétaire `postgres`, `SECURITY DEFINER`, `search_path=pg_catalog`; EXECUTE effectif refusé à `anon`, `authenticated`, `service_role`. `ensure_rls` reste activé et s’exécute sur `CREATE TABLE`, `CREATE TABLE AS`, `SELECT INTO`.
- `admin_audit_log`, `payment_provider_settings`, `platform_settings`, `subscription_plans` n’ont pas de policies RLS, mais n’accordent aucun privilège de table effectif aux rôles `anon`/`authenticated`. Elles sont donc inaccessibles aux clients par ces rôles. L’accès du backend staging direct à ces tables n’a pas été testé.
- Les avis Security Advisor INFO sur ces quatre tables sont cohérents avec le mode serveur uniquement; aucun privilège client n’a été ajouté pour faire disparaître l’avis.
- Performance Advisor : 35 FK sans index couvrant et 3 avertissements d’évaluation répétée des fonctions Auth dans RLS. Aucun index ni changement de policy n’a été appliqué; une migration nouvelle exige d’abord un ledger aligné.
- Onze index sont signalés inutilisés. La base de staging est vide; ces compteurs ne constituent pas une preuve d’inutilité à long terme et ne justifient aucune suppression.
- Aucun utilisateur `auth.users`, profil ou workspace de test n’existe. Un contrôle transactionnel antérieur sur `workspaces`/`products` a vérifié l’isolation owner/membre/utilisateur tiers puis annulé les fixtures; les autres tables et les sessions Auth ne sont pas couvertes.
- La requête d’accès ne révèle aucun secret. PayDunya est activé dans la table de configuration, mais aucune preuve de credentials hébergés, de connexion ou de méthode de paiement n’existe.

Le CLI officiel Supabase 3.0.0 a été utilisé via `npx` avec télémétrie désactivée. L’alignement n’a pas été exécuté : absence d’authentification CLI et de mot de passe DB dans l’environnement. Aucun accès de production, aucune modification de données, aucune restauration ni migration manuelle de l’historique.

## Revalidation sécurité locale et staging — 12 novembre 2026

- Bandit ne rapporte aucun constat moyen/élevé; pip-audit sur les exigences production et développement et pnpm audit sur les dépendances production Admin ne rapportent aucune vulnérabilité connue dans les versions résolues lors du contrôle.
- La recherche des noms de clés privilégiées dans le code Flutter et Admin n’a trouvé que la documentation du README Admin, pas d’usage applicatif. Les fichiers de configuration suivis par Git sont des modèles .env.example; aucun fichier .env, keystore ou certificat privé n’est suivi. Les clients n’utilisent que la clé publique Supabase et les URL de service; les paquets staging inspectés ne contenaient pas de clé serveur.
- Gitleaks 8.30.1 a été téléchargé depuis la release officielle et son SHA-256 correspond au fichier de checksums publié. Le scan du worktree courant (327 fichiers suivis/non ignorés) et l’historique Git local retournent zéro finding. Le rapport a été expurgé puis supprimé; aucun run CI distant ne couvre les changements non commités.
- Le contrôle PostgreSQL après la migration juridique sur le seul staging confirme RLS et FORCE RLS, aucune policy, aucun privilège de lecture anon/authenticated et accès serveur conservé. Les 23 résultats advisor sont tous INFO : 8 tables en accès serveur sans policy et 15 index inutilisés dans ce staging peu fréquenté; aucun avis WARN/ERROR.
- Le Blueprint staging local impose PAYDUNYA_MODE=test et PAYDUNYA_LIVE_ENABLED=false. Il n’a pas été synchronisé; les paiements restent désactivés Live. Les credentials Sandbox, webhooks réels, confirmation/récupération Auth, rotation/révocation de sessions, restauration et isolation sur des utilisateurs multi-appareils n’ont pas été exercés.
