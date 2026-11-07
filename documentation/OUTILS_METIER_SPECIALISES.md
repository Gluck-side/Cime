# Outils métier spécialisés — API backend

État (7 novembre 2026) : l’API backend et l’écran Flutter générique d’outils métier sont développés; les fiches peuvent être créées, modifiées et archivées selon les droits du workspace. La migration `20261106002031_workspace_domain_tools` est appliquée au projet staging isolé `GLUCK-ONE-STAGING` (`sytvjinzmrjrrmztufsd`, région `eu-central-1`); le décompte vérifié des fiches métier est nul. Le ref `ajdjswrdgcorthyedljo`, cité à tort comme staging dans une version antérieure de ce document, est la production et n’a pas été utilisé dans cette campagne. La PR #3 est ouverte; le déploiement Render et la connexion PostgreSQL staging restent à valider.

## Accès

Les routes sont servies par FastAPI sous `/api/v1/domain`.

- `GET /catalog` retourne le domaine et les fiches disponibles pour l’espace actif.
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
| Agriculture | parcelle, cycle de culture, activité, récolte |
| Élevage | animal, lot, lot de volailles, lot d’éclosion, observation de santé, contrôle de bien-être, événement de reproduction, alimentation, production |
| Restauration | article de menu, recette, commande de service, contrôle d’hygiène consigné |
| Hôtellerie | chambre, réservation, maintenance |
| Import-export | expédition, coût d’expédition, référence documentaire |

Famille, entreprise, agriculture et élevage s’appuient sur les droits de workspace existants. Les espaces et opérations de restauration, d’hôtellerie et d’import-export sont refusés côté serveur en dessous de Standard, même si un client tente de falsifier ses fonctionnalités.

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

Les schémas détaillés sont renvoyés par `/catalog` et publiés dans OpenAPI. Les montants calculables (devis, commandes et estimation XOF des frais d’expédition) sont produits ou contrôlés côté backend. Une conversion en XOF d’une monnaie autre que XOF exige un taux renseigné par l’utilisateur ; aucun taux de change externe n’est supposé.

## Contrôles et limites

- Isolation par workspace, contrôle du rôle à chaque écriture, limitation des listes, archivage logique conservé, idempotence et révisions optimistes. Une fiche archivée ne peut pas encore être restaurée par l’API.
- Les références (parcelle/cycle, animaux/lots, produits, ventes, chambres, expéditions) sont vérifiées dans le même workspace.
- Les réservations qui se chevauchent pour une même chambre sont refusées ; les écritures prennent un verrou du workspace.
- L’élevage accepte des codes et noms d’espèces extensibles. Les contrôles consignent l’eau, l’alimentation, l’abri, l’espace et les signes de détresse ; ils ne remplacent pas un vétérinaire ni une certification de bien-être.
- Les contrôles d’hygiène en restauration sont des journaux de gestion, pas une certification sanitaire.
- Les documents import-export sont des références de stockage, pas un service de stockage de fichiers ni un moteur de conformité douanière.
- Les recettes et commandes n’automatisent pas encore la décrémentation de stock. Les réservations ne couvrent pas encore le paiement ou l’ensemble du séjour.
- L’écran Flutter des outils métier est connecté à ces routes et génère les formulaires depuis les schémas JSON de `/catalog` : champs requis, listes de choix, nombres, booléens, objets et listes d’objets. Le test Flutter couvre le parcours de création d’un budget familial; les formulaires de chaque fiche ne font pas encore l’objet d’une recette dédiée.
- Il s’agit de fiches génériques consultables, créables, modifiables et archivables, pas encore de parcours métier complets : les écritures sont réservées aux rôles disposant de `workspace.settings.manage` (admin/manager); les rôles opérationnels peuvent consulter. Les recettes et commandes n’automatisent pas encore la décrémentation de stock, les réservations n’incluent pas le cycle complet du séjour ou du paiement, et aucun flux multi-étape propre à chaque secteur n’est implémenté.

## Base de données

La migration Supabase `20261106002031_workspace_domain_tools.sql` crée `public.workspace_domain_records`, ses contraintes et index, active et force RLS, puis définit les politiques de lecture/écriture par permission de workspace. Elle est inscrite dans le ledger distant de `GLUCK-ONE-STAGING` (`sytvjinzmrjrrmztufsd`); RLS est activé et forcé. La production n’a pas été touchée. La migration Alembic locale est également préparée, mais son application à une base PostgreSQL externe n’a pas été réalisée. L’API `/ready` attend cette table; le service Render ne pointe pas encore vers PostgreSQL staging.

