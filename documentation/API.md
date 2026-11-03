# API GLUCK ONE

L’API FastAPI documente ses routes dans OpenAPI. Après lancement local, ouvrir `/docs` ou `/openapi.json`. Les routes métier protégées attendent `Authorization: Bearer <jeton Supabase>`.

Principales routes : `/api/v1/me`, `/products`, `/products/{id}/stock-adjustments`, `/sales`, `/purchases`, `/expenses`, `/summary/daily`, `/sync/push`, `/subscription/me`, `/subscription/payment-intents`, ainsi que `/admin/overview`, `/admin/users`, `/admin/plans` et `/admin/subscriptions/activate`. Le chemin exact des paiements est défini dans `app/payment_routes.py`.

Les erreurs utilisent les statuts HTTP et les détails FastAPI; les limites de formule et les conflits de stock ne sont pas masqués. Passez les UUID d’idempotence pour toute écriture susceptible d’être réessayée. Les paramètres d’authentification sont décrits dans `.env.example`.

