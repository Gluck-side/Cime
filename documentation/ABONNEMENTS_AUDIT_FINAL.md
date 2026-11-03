# Audit final — abonnements, quotas et droits GLUCK ONE

**Date de contrôle : 2 novembre 2026**  
**Périmètre :** catalogue de formules, droits, quotas, demandes et validation manuelle des paiements, affichage Flutter, synchronisation historique et administration.  
**Décision :** les fonctionnalités locales décrites comme validées le sont dans les limites des tests ci-dessous. **Le système n’est pas déclaré prêt pour la production** : Supabase/PostgreSQL réel, configuration des marchands et procédures commerciales n’ont pas été vérifiés.

## Résumé des statuts

| Sujet | Statut | Preuve et limite |
|---|---|---|
| Prix et quotas du document de présentation | **VALIDÉ** | Test de catalogue automatisé couvrant les quatre formules et les six valeurs. |
| Calcul des droits à partir de l’abonnement effectif | **VALIDÉ** | Tests backend, dont accès refusé à une fonction désactivée explicitement. |
| Limites produits, opérations et crédits ouverts | **PARTIEL** | Vérification et verrouillage de la ligne `profiles` présents côté serveur. Le verrouillage concurrent n’a pas été testé sur un vrai PostgreSQL. |
| Fenêtre d’historique synchronisée | **VALIDÉ** | Test API : l’historique Découverte n’expose pas une vente vieille de cinq jours. Les produits restent téléchargeables pour préserver l’état courant du stock. |
| Minutes vocales | **NON VALIDÉ** | Valeur commerciale conservée et affichée, mais aucune consommation n’est mesurée et aucune capture vocale n’est livrée. |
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

- `voice_minutes` est conservé dans les quatre formules, mais l’usage reste `null` et porte le statut `not_tracked_feature_not_available`. La saisie vocale, le suivi des minutes et leur blocage par quota restent à développer avant de vendre cette fonction.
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
4. Décider si la saisie vocale et ses quotas sont retirés de la première offre commerciale ou développés et testés avant sa vente.
5. Faire exécuter les tests de charge/verrouillage sur PostgreSQL préproduction, puis appliquer les migrations après sauvegarde vérifiée et autorisation du propriétaire.
6. Configurer et protéger la clé de signature officielle Android dans l’environnement sécurisé du propriétaire ; décider et mettre en place la signature du paquet Windows avant publication. Ne pas placer de clé privée dans le dépôt.

**Conclusion :** le cycle local de demande et de revue manuelle est techniquement raccordé et testé. Les valeurs commerciales correspondent au document de présentation. Les fonctions marquées non implémentées et l’absence de validation du service réel empêchent d’affirmer que les abonnements sont déployés ou prêts à être vendus.
