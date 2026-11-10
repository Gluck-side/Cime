# Outils métier spécialisés — API backend

État (9 novembre 2026) : l’API backend et l’écran Flutter générique d’outils métier exposent aussi le domaine Livraison; ses fiches peuvent être créées, modifiées et archivées selon les droits du workspace. Livraison est disponible à partir de Basique. Les migrations locales Association/tontine, marché, index et livraison ne sont pas encore appliquées au staging isolé `GLUCK-ONE-STAGING` (`sytvjinzmrjrrmztufsd`, région `eu-central-1`); le ledger Supabase staging doit d’abord être réconcilié avec les migrations locales, puis les nouvelles migrations doivent être autorisées et validées. Le ref `ajdjswrdgcorthyedljo` est la production et n’a pas été utilisé. Le service Render `GLUCK-ONE` est dans l’environnement Production : aucun déploiement n’a été fait.

## Accès

Les routes sont servies par FastAPI sous `/api/v1/domain`.

- `GET /catalog` retourne le domaine et les fiches disponibles pour l’espace actif.
- `GET /summary` retourne les totaux de cotisations par source et devise dans un espace Association / tontine.
- `GET /records` liste les fiches, avec filtres `record_type`, `include_archived`, `limit` et `offset`.
- `POST /records` crée une fiche métier validée.
- `GET /records/{record_id}` consulte une fiche.
- `PATCH /records/{record_id}` modifie une fiche avec `expected_revision` pour prévenir les écrasements concurrents.
- `DELETE /records/{record_id}?expected_revision=N` archive la fiche ; aucune suppression physique n’est effectuée.

Les requêtes nécessitent un JWT valide. `X-Workspace-ID` sélectionne l’espace autorisé. L’API dérive le domaine du workspace côté serveur et ne permet pas au client d’imposer un autre workspace ou domaine. La lecture requiert `workspace.read` ; les écritures requièrent actuellement `workspace.settings.manage`.

## Domaines et fiches

| Domaine | Fiches disponibles |
|---|---|
| Famille | budget, tâche |
| Entreprise | contact, devis |
| Association / tontine (Basique et supérieur) | participant, cotisation/revenu par source, cycle et période de tontine, formule et distribution de bénéfice |
| Agriculture | parcelle, cycle de culture, activité, récolte |
| Élevage | animal, lot, lot de volailles, lot d’éclosion, observation de santé, contrôle de bien-être, événement de reproduction, alimentation, production |
| Restauration | article de menu, recette, commande de service, contrôle d’hygiène consigné |
| Hôtellerie | chambre, réservation, maintenance |
| Import-export | expédition, coût d’expédition, référence documentaire |
| Livraison (Basique et supérieur) | course, client, adresses, frais, livreur, date et statut |

Famille, entreprise, agriculture et élevage s’appuient sur les droits de workspace existants. L’espace Association / tontine exige Basique ou supérieur. Les espaces et opérations de restauration, d’hôtellerie et d’import-export sont refusés côté serveur en dessous de Standard, même si un client tente de falsifier ses fonctionnalités.

L’espace Livraison utilise les droits de workspace de base et peut être créé dès qu’un abonnement Basique autorise les espaces supplémentaires. Les courses, lieux, frais et étapes sont consignés manuellement; aucune géolocalisation, affectation automatique ou collecte de paiement n’est fournie.

Dans l’espace Association / tontine, les cotisations sont suivies par participant, source, montant, devise et date; le résumé additionne chaque source séparément par devise. Un cycle peut fixer l’ordre des bénéficiaires ou laisser le groupe choisir le bénéficiaire de chaque période. Les formules de bénéfice sont le partage égal, la pondération par les cotisations d’une période, ou des pourcentages personnalisés totalisant 100 %, avec une réserve facultative. Chaque bénéfice déclaré crée un enregistrement de distribution; le backend calcule les parts et affecte les arrondis pour conserver exactement le montant distribuable.

## Exemple de création

```json
{
  "record_type": "animal",
  "title": "Lapine Bella",
  "idempotency_key": "b2f4b4d3-43b7-4eb8-a854-d5e67ded71df",
  "data": {
    "identification": "LAP-001",
    "species_code": "rabbit",
    "species_name": "Lapin",
    "purpose": "breeding",
    "sex": "female"
  }
}
```

Les schémas détaillés sont renvoyés par `/catalog` et publiés dans OpenAPI. Les montants calculables (devis, commandes, estimations d’expédition et distributions de bénéfices) sont produits ou contrôlés côté backend. Une conversion en XOF d’une monnaie autre que XOF exige un taux renseigné par l’utilisateur ; aucun taux de change externe n’est supposé.

## Contrôles et limites

- Isolation par workspace, contrôle du rôle à chaque écriture, limitation des listes, archivage logique conservé, idempotence et révisions optimistes. Une fiche archivée ne peut pas encore être restaurée par l’API.
- Les références (parcelle/cycle, animaux/lots, produits, ventes, chambres, expéditions) sont vérifiées dans le même workspace.
- Les réservations qui se chevauchent pour une même chambre sont refusées ; les écritures prennent un verrou du workspace.
- L’élevage accepte des codes et noms d’espèces extensibles. Les contrôles consignent l’eau, l’alimentation, l’abri, l’espace et les signes de détresse ; ils ne remplacent pas un vétérinaire ni une certification de bien-être.
- Les contrôles d’hygiène en restauration sont des journaux de gestion, pas une certification sanitaire.
- Les documents import-export sont des références de stockage, pas un service de stockage de fichiers ni un moteur de conformité douanière.
- Les participants de l’association sont des fiches de suivi, sans compte GLUCK ONE et sans consommation de sièges de connexion. Les cotisations, bénéfices et versements sont saisis par l’utilisateur; l’application ne déplace pas d’argent. Le bénéfice à partager est déclaré manuellement et n’est pas calculé automatiquement à partir des ventes et dépenses comptables.
- Les écritures de cotisation et de distribution sont des outils de gestion interne, pas une comptabilité certifiée, un registre légal, une garantie de rendement ni un moyen de paiement.
- Les recettes et commandes n’automatisent pas encore la décrémentation de stock. Les réservations ne couvrent pas encore le paiement ou l’ensemble du séjour.
- Le suivi de livraison enregistre les informations fournies par l’utilisateur; il ne trace pas le livreur et ne confirme pas indépendamment la remise du colis.
- L’écran Flutter générique expose les formulaires par schéma, le résumé des cotisations par source, les règles de tontine et les répartitions; aucun mode hors connexion n’est fourni pour ces fiches métier.

## Base de données

La migration Supabase `20261106002031_workspace_domain_tools.sql` crée `public.workspace_domain_records`, ses contraintes et index, active et force RLS, puis définit les politiques de lecture/écriture par permission de workspace. Les migrations Supabase `20261107120000_association_tontine_tools.sql`, `20261108120000_marketplace.sql`, `20261108130000_add_fk_covering_indexes.sql` et `20261109120000_delivery_workspace.sql` sont locales et n’ont pas été appliquées. Le staging Supabase est sain, mais le ledger distant doit d’abord être réconcilié et les nouvelles migrations doivent être autorisées avant application. La production n’a pas été touchée. Le service Render `GLUCK-ONE` doit rester considéré comme production.

