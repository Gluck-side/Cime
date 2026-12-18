# Déclenchement des notifications CIME avec Supabase Cron

Cette préparation permet à Supabase d'appeler le backend CIME toutes les 15 minutes. Le backend recherche les commandes à rappeler, crée les notifications idempotentes et tente leur envoi via FCM. Le job continue à tourner même si l'application est fermée.

> État au 18 décembre 2026 : le code backend est déployé sur Render et les tables nécessaires sont créées par une migration additive. Aucun secret n'a été configuré dans Render/Vault et aucun job Cron n'a été créé. L'envoi FCM en arrière-plan reste donc en attente de ces paramètres.

## Prérequis côté serveur

Dans les variables secrètes du Web Service Render, définir :

- `NOTIFICATION_DISPATCH_SECRET` : valeur aléatoire d'au moins 32 caractères;
- `FIREBASE_SERVICE_ACCOUNT_JSON` : JSON du compte de service Firebase Cloud Messaging.

Ne pas copier ces valeurs dans Git, dans Flutter, ni dans un message. Pour Supabase Vault, enregistrer la même valeur `NOTIFICATION_DISPATCH_SECRET` que celle de Render, avec le nom `cime_notification_dispatch_secret`.

## Préparation Supabase

Dans le tableau de bord du projet Supabase concerné, ouvrir **Integrations → Vault** (ou **Database → Vault**, selon la version de l'interface) et enregistrer ces secrets :

| Nom dans Vault | Valeur |
|---|---|
| `cime_api_base_url` | URL HTTPS publique réelle du backend Render, sans barre oblique finale |
| `cime_notification_dispatch_secret` | La même valeur que `NOTIFICATION_DISPATCH_SECRET` dans Render |

Saisir les valeurs directement dans Vault, pas dans le dépôt, le code Flutter, ni un script partagé. Vérifier que les extensions `pg_cron`, `pg_net` et `vault` sont disponibles/activées.

## Créer le job (après configuration des secrets)

Exécuter ce SQL une seule fois dans le SQL Editor :

```sql
select cron.schedule(
  'cime-notification-dispatch-every-15-minutes',
  '*/15 * * * *',
  $$
  select net.http_post(
    url := (select decrypted_secret
            from vault.decrypted_secrets
            where name = 'cime_api_base_url')
          || '/api/v1/internal/notifications/dispatch',
    headers := jsonb_build_object(
      'Content-Type', 'application/json',
      'Authorization', 'Bearer ' ||
        (select decrypted_secret
         from vault.decrypted_secrets
         where name = 'cime_notification_dispatch_secret')
    ),
    body := '{}'::jsonb
  ) as request_id;
  $$
);
```

Supabase Cron garde l'historique des exécutions dans `cron.job_run_details`. Pour consulter le job :

```sql
select jobid, schedule, command, active
from cron.job
where jobname = 'cime-notification-dispatch-every-15-minutes';
```

Pour examiner les exécutions récentes :

```sql
select jobid, start_time, end_time, status, return_message
from cron.job_run_details
where jobid = (
  select jobid from cron.job
  where jobname = 'cime-notification-dispatch-every-15-minutes'
)
order by start_time desc
limit 20;
```

Pour désactiver le job :

```sql
select cron.unschedule('cime-notification-dispatch-every-15-minutes');
```

## Sécurité et limites

- Le secret d'appel ne quitte pas le backend et Supabase Vault; il n'est jamais une variable Flutter.
- Supabase indique que `pg_net` conserve temporairement les requêtes en attente dans `net.http_request_queue`, y compris les en-têtes déchiffrés. Restreindre l'accès SQL aux personnes de confiance et éviter les consultations/exports de cette file.
- Le secret d'appel est nécessairement présent dans la requête HTTPS interne vers le backend; cette configuration évite de le placer dans la définition Cron en clair.
- L'appel Cron ne suffit pas à produire une notification système. Chaque téléphone doit avoir un jeton FCM actif enregistré sur l'API CIME.
- Une notification FCM peut être présentée par Android lorsque l'application est en arrière-plan ou fermée normalement, si la permission est accordée. Un arrêt forcé ou les restrictions du fabricant peuvent retarder la réception jusqu'à la réouverture.
- Firebase Cloud Messaging est indiqué sans frais par Firebase; l'usage de Supabase Cron n'ajoute pas de service externe. Les limites du plan Supabase et la disponibilité des extensions restent celles du projet existant.
- Les notifications natives Windows nécessitent un mécanisme Windows distinct; ce job backend n'installe pas à lui seul une intégration Windows.
