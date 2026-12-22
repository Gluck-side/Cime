# API GLUCK ONE

L’API FastAPI documente ses routes dans OpenAPI. Après lancement local, ouvrir `/docs` ou `/openapi.json`. Les routes métier protégées attendent `Authorization: Bearer <jeton Supabase>`.

Principales routes : `/api/v1/me`, `/products`, `/products/{id}/stock-adjustments`, `/sales`, `/purchases`, `/expenses`, `/summary/daily`, `/sync/push`, `/subscription/me`, `/subscription/payment-intents`, ainsi que `/admin/overview`, `/admin/users`, `/admin/plans` et `/admin/subscriptions/activate`. Le chemin exact des paiements est défini dans `app/payment_routes.py`.

Les erreurs utilisent les statuts HTTP et les détails FastAPI; les limites de formule et les conflits de stock ne sont pas masqués. Passez les UUID d’idempotence pour toute écriture susceptible d’être réessayée. Les paramètres d’authentification sont décrits dans `.env.example`.

## Réglage du prestataire de paiement

- `GET /api/v1/admin/payment-provider` : réservé aux comptes `admin` et `super_admin`; retourne l’état opérationnel non secret de PayDunya (Sandbox, credentials présents/absents, connexion et méthodes explicitement non vérifiées).
- `PUT /api/v1/admin/payment-provider` avec `{"enabled": true|false}` : réservé au `super_admin`. Le réglage s’applique aux nouvelles demandes et l’opération est inscrite au journal d’audit. L’activation est refusée si les credentials Sandbox côté serveur ou XOF ne sont pas configurés.

Le secret n’est jamais envoyé par ces routes. Les clés sont gérées dans l’environnement sécurisé du serveur. Désactiver PayDunya ne modifie ni l’historique ni les notifications de paiements existants.

