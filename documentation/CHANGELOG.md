# Journal des changements

## 2026-11-01 — Mission de consolidation et d'inspection

- Ajout d'un verrou de ligne PostgreSQL sur le paiement YengaPay durant le traitement du webhook pour éviter le traitement simultané d'un callback répété; la suite backend passe (56 tests).
- Ajout d'un workflow CI pour les tests Flutter, backend, Admin, Bandit, pip-audit et Gitleaks; il n'a pas encore été exécuté sur GitHub.
- Ajout d'audits initial et sécurité, du guide d'inspection humaine et d'instructions de contribution.
- Ajout des scripts de démarrage/arrêt locaux isolés; leurs résultats doivent être consignés après leur premier lancement.
- Renforcement des exclusions Git pour secrets locaux, environnements, caches, builds, sorties et sauvegardes; aucune donnée locale n'a été supprimée.
- Aucun changement de fonctionnalités Flutter, de tarifs ou d'intégration externe.
