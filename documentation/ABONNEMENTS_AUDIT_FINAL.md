# Audit final — abonnements, quotas et droits GLUCK ONE

**Date de contrôle initial : 2 novembre 2026 — réévaluation : 3 novembre 2026**
**Périmètre :** catalogue de formules, droits, quotas, demandes et validation manuelle des paiements, affichage Flutter, synchronisation historique et administration.  
**Décision :** les fonctionnalités locales décrites comme validées le sont dans les limites des tests ci-dessous. **Le système n’est pas déclaré prêt pour la production** : Supabase/PostgreSQL réel, configuration des marchands et procédures commerciales n’ont pas été vérifiés.

## Résumé des statuts

| Sujet | Statut | Preuve et limite |
|---|---|---|
| Prix et quotas du document de présentation | **VALIDÉ** | Test de catalogue automatisé couvrant les quatre formules et les six valeurs. |
| Calcul des droits à partir de l’abonnement effectif | **VALIDÉ** | Tests backend, dont accès refusé à une fonction désactivée explicitement. |
| Limites produits, opérations et crédits ouverts | **PARTIEL** | Vérification et verrouillage de la ligne `profiles` présents côté serveur. Le verrouillage concurrent n’a pas été testé sur un vrai PostgreSQL. |
| Fenêtre d’historique synchronisée | **VALIDÉ** | Test API : l’historique Découverte n’expose pas une vente vieille de cinq jours. Les produits restent téléchargeables pour préserver l’état courant du stock. |
| Saisie vocale | **DISPONIBLE localement; quota en minutes non appliqué** | L’appareil transcrit la dictée, l’API analyse le texte de façon déterministe et rien n’est enregistré avant confirmation. La présentation V2 propose 10/60/160/300 minutes par mois, mais la grille de formules du 6 novembre ne reprend pas ce plafond. `voice_minutes` n’est pas mesuré ni appliqué; arbitrer les deux documents avant de vendre un quota. |
| Demande de paiement mobile money | **PARTIEL** | Formulaire Flutter et endpoint créent une demande `pending`; aucun fonds n’est collecté. |
| Vérification manuelle et activation | **PARTIEL** | Approbation/refus serveur, contrôle du montant, référence unique, transition d’état et audit testés. Aucune preuve de paiement réel n’est disponible. |
| Paiement YengaPay | **PARTIEL** | Le flux de webhook existant reste réservé à l’attestation fournisseur. Aucun appel ni paiement réel/sandbox n’a été réalisé dans cette mission. |
| Application Flutter / administration compilées | **VALIDÉ** | Analyse et compilation locales réussies ; ces builds ne prouvent ni la connexion à un projet réel, ni une publication. |
| Lancement commercial | **NON VALIDÉ** | Environnement Supabase et base réelle non joignables/identifiés dans cette session ; détails marchand et règles de changement de formule manquants. |

## Comparaison avec le document de présentation

Les valeurs métier du catalogue par défaut n’ont pas été modifiées.

| Formule | Prix / mois | Produits | Opérations / mois | Crédits ouverts | Historique (jours) | Voix (minutes) |
|---|---:|---:|---:|---:|---:|---:|
| Découverte | 0 FCFA | 5 | 15 | 5 | 3 | 10 |
| Basique | 3 000 FCFA | 25 | 150 | 15 | 3 650 | 60 |
| Standard | 7 500 FCFA | 60 | 500 | 25 | 3 650 | 160 |
| Complet | 15 000 FCFA | 150 | 1 500 | 50 | 3 650 | 300 |

La preuve porte sur le catalogue local livré. Une formule déjà enregistrée dans une base réelle peut avoir été personnalisée par l’administration ; aucune base distante n’a été consultée pour comparer son contenu.

## Réévaluation approfondie — 3 novembre 2026

| Sujet | Statut après cette mission | Preuve et limite |
|---|---|---|
| Immutabilité du devis et des droits déjà souscrits | **VALIDÉ localement** | Tests de modification/archivage confirment la conservation de `plan_snapshot` pour contrats actifs et demandes en attente. Contrats historiques sans snapshot : gel au premier changement; pas d'inspection de données réelles. |
| Formules archivées | **VALIDÉ localement** | Catalogue public et demande d'achat refusent une ligne archivée; test additionnel ferme le cas incohérent `active=true` avec `archived_at` défini. |
| Promotions | **VALIDÉ localement** | Début inclus et fin exclue testés; contraintes PostgreSQL refusent prix supérieur au tarif et période inversée. |
| Droits côté serveur | **VALIDÉ par tests API** | Payload Flutter falsifié sans effet sur l'autorisation dérivée du plan serveur; YengaPay ne permet pas de changer une formule active en contournant la règle métier. Aucun appel marchand réel. |
| Quotas 0 et limites finies | **VALIDÉ localement, partiellement sous concurrence** | Zéro illimité et dépassement d'une limite finie vérifiés en API sur SQLite. Le contrôle concurrencé n'est pas démontré sur PostgreSQL multi-connexion. |
| Accès concurrents | **PARTIEL** | `SELECT FOR UPDATE` utilisé dans les parcours d'achat, approbation, activation et édition avec ordre de verrouillage cohérent; aucun serveur PostgreSQL accessible pour test simultané concurrent. |
| Migrations PostgreSQL / Alembic | **PARTIEL** | SQL Alembic complet rejoué sur PostgreSQL WASM isolé (18.6), rows fictives et contraintes testées; migrations Supabase également rejouées en mémoire. Compatibilité exacte PostgreSQL 17 hébergé et exécution Alembic online non vérifiées. Aucune migration distante appliquée. |
| Régressions | **VALIDÉ pour les tests locaux exécutés** | Backend 107/107; Flutter 12/12; Admin TypeScript/Vite build réussi; analyse Dart ciblée réussie. `flutter analyze` global a dépassé l'attente sans résultat exploitable et n'est pas déclaré réussi. |

### Défauts découverts et corrigés

1. Le parser SQLAlchemy traitait le `:` de JSON (`"feature":true`) dans la migration initiale comme un paramètre SQL. Les littéraux sont maintenant échappés pour fonctionner dans le SQL offline et le mode d'exécution Alembic.
2. L'identifiant de révision Alembic dépassait la limite de 32 caractères de `alembic_version`, ce qui faisait échouer l'insertion de la tête de migration. Il est raccourci à `20261103_sub_catalog`.
3. Une incohérence `active=true` et `archived_at != NULL` pouvait laisser une offre achetable/approbable; le contrôle partagé de disponibilité la refuse désormais, y compris pour les devis legacy sans snapshot.
4. Le parcours de demande YengaPay pouvait initier un achat d'une nouvelle formule pendant un abonnement actif. Il est maintenant refusé côté backend, sans appel fournisseur.
5. L'approbation d'un paiement verrouille maintenant Profil puis Formule puis demande, pour aligner l'ordre avec les parcours de demande et limiter les interblocages lors d'une modification simultanée.

### Preuves et limites complémentaires

- `gluck_one_backend`: `pytest -q` — **107 passed, 0 failed**, un avertissement de dépréciation Starlette/AnyIO.
- `gluck_one_app`: `flutter test` — **12 tests passés**; analyse Dart ciblée sur `subscription_pricing.dart` et son test — aucun problème. L'analyse globale Flutter lancée pendant cette mission n'a pas rendu de résultat après attente prolongée.
- `gluck_one_admin`: `pnpm build` — `tsc --noEmit` et Vite réussis.
- SQL de la chaîne Alembic rejoué sur une base PGlite en mémoire (PostgreSQL 18.6 WASM, mono-connexion) : succès; anciennes lignes et valeurs par défaut vérifiées; contraintes période et promotion rejetant les données invalides. La suite Supabase locale a également passé le rejeu en mémoire.
- L'environnement ne dispose pas de serveur PostgreSQL local, `psql`, Docker ni d'instance de préproduction identifiée; aucun test réel du verrouillage concurrent ni de compatibilité exacte PostgreSQL 17 n'a été possible.
- Aucun fichier de configuration ou prix par défaut V2 n'a été modifié pendant cette validation. Aucun accès Supabase distant, paiement, commit, push ou déploiement n'a eu lieu.

**Verdict du lot : PARTIEL.** Le calcul et l'application locale des droits, les snapshots, l'archivage, les promotions, les quotas et le rendu des migrations passent sur les tests isolés. Le lot ne peut pas être déclaré totalement validé avant un essai PostgreSQL 17 multi-connexion et une migration de préproduction approuvée.

## Fonctions existantes et complétées

- Le catalogue backend expose les formules et le registre des fonctionnalités. Les droits tarifaires sont séparés de leur état technique : un droit inclus dans le prix n’est présenté comme disponible que si le registre l’indique opérationnel.
- Les limites produits, opérations mensuelles et crédits ouverts sont contrôlées dans les routes backend. Le serveur verrouille la ligne du profil pendant le contrôle afin de sérialiser les opérations d’un même compte sous PostgreSQL. SQLite utilisé par les tests ne valide pas ce comportement concurrent.
- La date de début d’un renouvellement est placée après la période payée précédente. Une formule programmée pour une date future ne devient pas effective avant cette date. L’expiration conserve les opérations déjà créées et bascule les nouveaux droits vers Découverte selon le délai de grâce enregistré.
- `/sync/pull` limite ventes, achats et dépenses selon `history_days` et retourne la borne visible. Il ne supprime aucune donnée. Les produits complets demeurent synchronisables pour garder un stock cohérent.
- L’utilisateur authentifié peut consulter sa formule, les quotas et son historique de demandes. L’onglet Flutter **Abonnement** consomme les vraies routes API lorsque backend, session Supabase et URL sont configurés. Le mode démo indique explicitement que les droits et paiements ne sont pas chargés.
- Une demande de renouvellement est limitée aux canaux manuels pris en charge et à un montant exact. Une référence déjà déclarée est refusée. En période active ou de grâce, un changement de formule est bloqué tant que les règles commerciales d’ajustement ne sont pas définies.
- L’administrateur peut approuver ou refuser une demande manuelle en fournissant une justification. L’approbation crée l’abonnement, vérifie le statut encore `pending`, associe le paiement et crée un journal d’audit. Les paiements marqués YengaPay ne peuvent pas être validés manuellement par cette route.
- Le réglage du délai de grâce provient de `SUBSCRIPTION_GRACE_DAYS` côté serveur ; la valeur par défaut historique reste sept jours.

## Limites fonctionnelles constatées

- Le workflow de saisie vocale est maintenant intégré à Flutter; `speech_to_text` s’appuie sur le moteur installé sur le téléphone et le backend utilise un parseur déterministe, sans IA générative. La transcription seule ne crée aucune opération : l’utilisateur vérifie puis confirme.
- Le champ historique `voice_minutes` est conservé dans le modèle pour compatibilité, mais il n’est pas mesuré, appliqué ou exposé comme quota à l’abonné. La présentation V2 propose 10/60/160/300 minutes mensuelles; la grille de formules du 6 novembre n’en fixe pas. La console ne permet pas de modifier ni de mesurer cette limite. Ne pas la présenter comme disponible avant arbitrage et implémentation.
- Seul le résumé quotidien est marqué techniquement disponible. Le hors-ligne est partiel ; graphiques, classements, exports PDF/CSV/image, alertes, remboursements/règlements complets, analytique et prévisions restent déclarés non implémentés par le registre. Les drapeaux de plan ne rendent pas ces écrans opérationnels.
- Les instructions marchand (numéro, nom du bénéficiaire, preuves acceptées, délai de rapprochement) ne sont pas présentes dans le dépôt. L’application ne doit pas inciter un paiement avant publication officielle de ces informations.
- Le renouvellement de la même formule est permis. Les règles de prorata, montée/descente de formule, rétrofacturation et remboursement ne sont pas définies.
- L’administration locale a été compilée et son parcours de validation est couvert par les tests ; son utilisation avec une identité de propriétaire réelle n’a pas été vérifiée.

## Tests et preuves exécutés

- Backend : `pytest -q -p no:cacheprovider` — **89 réussis, 0 échec, 1 avertissement de dépréciation Starlette**.
- Couverture ajoutée : correspondance exacte du catalogue ; montant erroné ; référence dupliquée ; changement de formule bloqué ; approbation/refus et journal d’audit ; double approbation refusée ; paiement fournisseur impossible à approuver manuellement ; accès administrateur refusé à un utilisateur ordinaire ; délai de grâce non négatif ; fenêtre d’historique de synchronisation.
- Flutter : `flutter analyze` — **aucun problème** ; `flutter test` — tests de calcul financier réussis.
- Android : `flutter build apk --release --no-pub` — réussi ; `flutter build appbundle --release --no-pub` — réussi.
- Windows : `flutter build windows --release --no-pub` — réussi.
- Administration : `pnpm build` — TypeScript et Vite réussis.
- La configuration Gradle actuelle signe la variante Release avec la clé **debug** (commentaire TODO présent dans `android/app/build.gradle.kts`) ; le binaire Windows contrôlé est `NotSigned`. Ces artefacts ne sont donc pas signés pour une distribution commerciale.
- Les artefacts datés sont disponibles sous `outputs/android/` et `outputs/windows/`. Ce sont des builds de validation **sans secrets ni paramètres de production injectés** ; ils retombent sur la démo locale si les paramètres de lancement ne sont pas fournis.
- Les tests utilisent SQLite et ne démontrent pas les verrous PostgreSQL, RLS réellement déployées, le comportement multi-instance, la disponibilité des fournisseurs ou la délivrabilité d’une notification.

## Fichiers concernés

- `gluck_one_backend/app/plans.py` : catalogue, registre technique, entitlements, quotas et verrouillage par profil.
- `gluck_one_backend/app/admin.py` et `app/schemas.py` : API publiques, paiement manuel et décisions d’administration auditées.
- `gluck_one_backend/app/config.py` et `app/payment_routes.py` : délai de grâce configurable et intégration webhook existante.
- `gluck_one_backend/app/sync_routes.py` : filtre d’historique synchronisé.
- `gluck_one_admin/src/main.tsx` : configuration des droits, délai de grâce et approbation justifiée.
- `gluck_one_app/lib/main.dart` : écran utilisateur d’abonnement, quotas et historique.
- Tests : `gluck_one_backend/tests/`.

Une sauvegarde du checkpoint de travail et de ses empreintes SHA-256 se trouve dans `backups/subscription_work_checkpoint_20261102/`. Une copie antérieure, prise avant les changements, est conservée dans `backups/subscription_final_20261102/`.

## Interventions humaines nécessaires

1. Fournir par le gestionnaire de secrets de l’hébergeur, jamais dans Git ni dans cette conversation, les URL et clés publiques appropriées de Supabase ainsi que les paramètres PostgreSQL de production ; faire vérifier le rôle serveur et l’isolation par un audit sur environnement de préproduction.
2. Publier les coordonnées officielles des marchands et définir les justificatifs acceptables avant d’autoriser les transferts. L’administrateur doit comparer montant, devise et référence au relevé avant l’approbation.
3. Approuver une politique commerciale pour changements de formule, prorata, renouvellements anticipés, remboursements, paiements partiels et annulations.
4. Vérifier la reconnaissance vocale sur les appareils et moteurs français réellement ciblés; les tests automatisés couvrent l’analyse texte et la confirmation, pas la précision du moteur de dictée d’un téléphone physique.
5. Faire exécuter les tests de charge/verrouillage sur PostgreSQL préproduction, puis appliquer les migrations après sauvegarde vérifiée et autorisation du propriétaire.
6. Configurer et protéger la clé de signature officielle Android dans l’environnement sécurisé du propriétaire ; décider et mettre en place la signature du paquet Windows avant publication. Ne pas placer de clé privée dans le dépôt.

**Conclusion :** le cycle local de demande et de revue manuelle est techniquement raccordé et testé. Les valeurs commerciales correspondent au document de présentation. Les fonctions marquées non implémentées et l’absence de validation du service réel empêchent d’affirmer que les abonnements sont déployés ou prêts à être vendus.

## Complément d’audit — catalogue dynamique et conservation des offres (3 novembre 2026)

### Modifications effectivement livrées localement

- Ajout des métadonnées de formule : description, période mensuelle/annuelle, nombre de mois par période, priorité de tri, prix promotionnel et fenêtre promotionnelle, date d’archivage logique.
- Création dynamique d’une formule par `POST /api/v1/admin/plans`; modification conservée sur `PUT /api/v1/admin/plans/{code}`. Le code est stable après création; les identifiants de fonctionnalités restent bornés au registre connu. Le rôle **Super Administrateur uniquement** est exigé côté backend.
- Les listes publiques n’exposent que les offres actives/non archivées; la liste Admin montre également les offres archivées pour les restaurer ou les inspecter.
- Le prix est calculé par période; les formules annuelles exigent une durée multiple de 12 mois. Les prix promotionnels ne sont utilisés que dans leur fenêtre configurée.
- Une demande de paiement conserve `unit_price` et `plan_snapshot`. À l’approbation, le backend valide le devis enregistré et crée l’abonnement avec l’instantané des quotas et fonctionnalités. Les abonnements actifs historiques sans instantané sont figés avant la modification du plan. Archiver un plan ne retire pas les droits d’un abonnement déjà payé.
- Les quotas à zéro signifient illimité dans le contrôle serveur et dans l’aperçu d’utilisation.
- Le journal d’audit stocke les anciennes et nouvelles valeurs de modification de plan sans y mettre de secrets.

### Preuves exécutées le 3 novembre

| Contrôle | Résultat vérifié |
|---|---|
| `gluck_one_backend/.venv/Scripts/python.exe -m pytest -q` | **101 passés**, 0 échec, 1 avertissement Starlette/AnyIO |
| `flutter analyze` | **Aucun problème** |
| `flutter test` | **12 tests passés**, dont mensuel, annuel, période partielle refusée et promotion datée |
| `pnpm build` dans `gluck_one_admin` | **Réussi** : TypeScript et Vite |
| `flutter build apk --debug --no-pub` | **Réussi**; APK debug local produit |
| `flutter build windows --debug --no-pub` | **Réussi**; EXE debug local produit |
| `alembic heads` / `alembic history` | Une seule tête, migration catalogue rattachée après la migration de synchronisation |
| `DATABASE_URL=postgresql+psycopg://preview:preview@localhost/gluck_preview alembic upgrade head --sql` | **Réussi en mode offline**; SQL statique de 13 572 octets produit dans `%TEMP%`, sans connexion à localhost |

Un premier rendu offline a repris le dialecte SQLite du profil local et échoué lors de l’ajout des contraintes CHECK, opération que SQLite ne permet pas ainsi. L’essai a ensuite été refait sur le dialecte PostgreSQL en mode `--sql` avec une URL factice, sans serveur ni connexion; il a réussi. Ce n’est ni une migration appliquée ni une validation d’exécution sur PostgreSQL.

### Risques et limites restants

- Les deux migrations ajoutées sont uniquement locales et non appliquées. Jusqu’à leur application validée, une base existante n’a pas les colonnes attendues par ce nouveau code; ne déployer le backend qu’après migration de préproduction et vérification de restauration.
- Le test de création/modification/archivage utilise SQLite de test. Contraintes et opérations concurrentes n’ont pas été exécutées contre PostgreSQL/Supabase.
- Les abonnements actifs historiques n’ont pas d’instantané avant la première modification de leur plan; ils suivent donc jusque-là la configuration courante, comme auparavant.
- Pas de changements futurs programmés, prorata, migration de période, changement de formule en cours de contrat, remboursement, annulation commerciale, paiements partiels ni test Sandbox YengaPay. Les minutes vocales ne sont pas comptées; aucun quota de minutes n’est promis aux clients.
- Les tests et builds locaux ne prouvent pas l’accès, les RLS, l’isolation multi-entreprises, la disponibilité ni l’état des données du projet Supabase réel. Aucun paiement, push ou déploiement n’a été fait dans ce lot.

**Décision inchangée : PARTIELLEMENT PRÊT pour démonstration locale, NON PRÊT pour production ou lancement commercial.**

## Vérification de la présentation et de la salle de contrôle — 9 novembre 2026

Source de référence : `GLUCK_ONE_Presentation_Objectifs_Fonctionnalites_Formules_2026-11-06.docx`. Le contrôle porte sur les valeurs par défaut du catalogue, leur application dans le backend et leur édition dans GLUCK ONE ADMIN. Une requête SQL en lecture seule sur Supabase `GLUCK-ONE-STAGING` confirme maintenant les quatre lignes du catalogue et les plafonds Basic/Standard/Complete ci-dessous. Cette lecture ne prouve pas que la console modifiable ou le backend local soient déployés sur Render.

| Formule | Prix mensuel | Produits maximum | Opérations par mois | Créances ouvertes maximum | Membres, propriétaire inclus |
|---|---:|---:|---:|---:|---:|
| Découverte | 0 FCFA | 5 | 15 | 5 | Non défini dans la présentation |
| Basique | 3 000 FCFA | 25 | 150 | 15 | 2 |
| Standard | 7 500 FCFA | 60 | 500 | 25 | 5 |
| Complet | 15 000 FCFA | 150 | 1 500 | 50 | 10 |

Les plafonds par défaut de Basique, Standard et Complet correspondent à la présentation, y compris le nombre de membres avec le propriétaire. Les invitations en attente réservent une place. Une baisse de quota ne supprime pas les membres existants. Les opérations mensuelles sont maintenant décomptées selon leur date d’enregistrement serveur (`created_at`) afin qu’une date d’opération antidatée ne contourne pas le plafond.

Les changements de formule sont limités au Super Administrateur dans les deux couches : `POST /api/v1/admin/plans` et `PUT /api/v1/admin/plans/{code}` requièrent le rôle `super_admin`; la console montre les éditeurs au Super Administrateur et une fiche en lecture seule aux autres admins. L’éditeur permet de modifier les prix et périodes, promotions, quotas produits/opérations/créances/membres, inclusion du propriétaire, droits fonctionnels et état d’archivage. Le journal d’audit conserve l’auteur ainsi que les valeurs avant et après modification. Les abonnements actifs ou en période de grâce et les devis en attente conservent un instantané des conditions lors d’une modification; les nouvelles souscriptions et renouvellements utilisent la nouvelle configuration.

Preuves locales : tests backend des valeurs de catalogue, du refus de création/modification par un admin ordinaire, de l’édition Super Admin et de son journal d’audit, du gel des conditions existantes, des sièges et invitations, ainsi que du contournement par antidatage; le build TypeScript/Vite valide la console qui conditionne les éditeurs au rôle et affiche une fiche en lecture seule aux autres admins; `pytest -q` **188 réussis**, `flutter analyze --no-pub` sans problème, `flutter test --no-pub` **52 réussis**, et `pnpm run build` réussi. Ces tests n’attestent pas l’accès au vrai compte Super Administrateur ni la configuration du catalogue d’une base distante.

`history_days` et `voice_minutes` existent aussi comme champs techniques. La présentation V2 propose un quota vocal de 10/60/160/300 minutes par mois; la grille de formules du 6 novembre l’omet. Le code ne compte pas ces minutes et ne les expose pas aux abonnés. La saisie vocale reste un droit fonctionnel disponible; arbitrer les références avant de commercialiser un quota. La limite de membres de Découverte n’est pas définie dans la grille du 6 novembre. L’espace Livraison ajouté à Basique est un ajout demandé séparément.

**Verdict sur les formules : les plafonds documentés sont conformes dans le backend local et dans les lignes du catalogue Supabase staging. Le code local de la console et les routes sont modifiables uniquement par Super Administrateur, avec tests positifs/négatifs; la console et ce backend n’ont pas été déployés sur Render pour un essai d’édition hébergé. Aucune écriture de base ni modification de production n’a eu lieu.**
