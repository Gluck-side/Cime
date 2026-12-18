# Commandes et rappels de livraison

Le flux de commandes distingue les engagements en attente des opérations comptables terminées :

- une commande fournisseur n'augmente le stock et ne crée un achat qu'à sa réception ;
- une commande client ne diminue le stock et ne crée une vente qu'à sa livraison ;
- le client peut verser un acompte à la commande, puis payer le solde à la livraison ou le conserver comme créance ;
- les commandes restent modifiables tant qu'elles sont en attente ;
- les actions faites hors connexion restent dans la file locale et sont appliquées dans l'ordre lors de la synchronisation.

## Notifications de livraison

Le backend crée une notification d'inbox lorsqu'une livraison est prévue dans les 24 heures, puis une seule notification de rappel à l'échéance. Pour que cela se produise même lorsque CIME est fermée, un ordonnanceur serveur doit appeler périodiquement `POST /api/v1/internal/notifications/dispatch`. La préparation vise Supabase Cron et `pg_net`, sans Render Cron supplémentaire; le SQL d'activation est fourni dans `documentation/SUPABASE_CRON_NOTIFICATIONS.md` et n'a pas été exécuté.

Le backend peut envoyer les notifications système via Firebase Cloud Messaging (FCM). Variables Render attendues :

- `FIREBASE_SERVICE_ACCOUNT_JSON` : JSON du compte de service Firebase, à conserver comme secret Render ;
- `NOTIFICATION_DISPATCH_SECRET` : secret aléatoire d'au moins 32 caractères, identique au secret conservé dans Supabase Vault pour l'appel Cron.

L'inscription Flutter au jeton FCM et la demande de permission Android sont maintenant intégrées dans cette branche. La configuration Android du projet Firebase `cime-product-c8cd6` est installée localement dans `android/app/google-services.json` et exclue de Git; l'enregistrement s'active après connexion utilisateur. Une nouvelle version installée sera nécessaire pour enregistrer les appareils; modifier seulement Supabase ou Render ne peut pas ajouter cette capacité aux APK déjà installés. La réception dépend également des permissions et restrictions de batterie du système. Le support Windows demandera une intégration de notifications Windows distincte.

## Déploiement

État au 18 décembre 2026 : le backend est déployé sur le service Render `CIME-PRODUCT` (commit `e1889bc`) et la migration additive des commandes/notifications est appliquée sur Supabase `Cime-PRODUCT`. `pg_cron`, `pg_net` et Vault sont disponibles; aucun job Cron n'est créé. Les secrets `FIREBASE_SERVICE_ACCOUNT_JSON` et `NOTIFICATION_DISPATCH_SECRET` ne sont pas configurés dans Render/Vault. Le compte de service FCM reste côté serveur; aucune clé privée Firebase ne doit entrer dans Flutter ou dans Git.

Les fichiers `requirements.lock` et `requirements-dev.lock` incluent `firebase-admin`; ils ont été régénérés pendant la préparation.
