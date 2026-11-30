# VIGIE avec Cloudflare Workers AI

## État

Le backend contient maintenant un adaptateur facultatif vers l’API REST Workers AI. Le réglage par défaut reste `local_rules`; aucune requête Cloudflare n’est envoyée tant que le fournisseur n’est pas sélectionné et que ses identifiants ne sont pas ajoutés au backend. Rien n’a été déployé et aucun compte Cloudflare n’a été modifié.

L’adaptateur aide à reconnaître le type d’opération et le produit à partir du catalogue de l’espace actif. Les prix, quantités, totaux et enregistrements restent contrôlés côté CIME. L’IA ne reçoit pas l’historique des ventes, les soldes, les identifiants d’espace ni les propositions de règlement de dettes; les règlements de dettes restent traités localement. Le backend ne sauvegarde toujours rien avant la confirmation explicite du commerçant.

## Variables pour le service backend STAGING

À configurer dans l’interface Render, sur le seul service STAGING :

| Variable | Valeur |
| --- | --- |
| `VIGIE_AI_PROVIDER` | `cloudflare` pour activer; `local_rules` pour revenir au comportement local |
| `CLOUDFLARE_ACCOUNT_ID` | Identifiant du compte Cloudflare (non secret) |
| `CLOUDFLARE_API_TOKEN` | Jeton API Workers AI; saisir comme valeur secrète, jamais dans Git ou Flutter |
| `CLOUDFLARE_AI_MODEL` | Facultatif; défaut `@cf/meta/llama-3.1-8b-instruct-fp8` |

Créer un jeton Cloudflare dédié et limité à Workers AI. La documentation REST officielle indique que le modèle est appelé par `POST /client/v4/accounts/{account_id}/ai/run/{model_name}` avec `Authorization: Bearer …`; son guide REST demande les permissions Workers AI Read et Workers AI Edit. Le code appelle l’API officielle depuis le backend et impose un délai d’attente court.

## Données et limites

Lorsque Cloudflare est activé, le texte de la demande et jusqu’à 200 noms/unités de produits actifs sont envoyés à Workers AI pour l’interprétation. Les noms de clients connus et les adresses e-mail présentes dans le texte sont masqués avant l’envoi. Éviter de dicter des informations confidentielles dans une demande VIGIE. Les paiements de dettes ne sont pas envoyés à Cloudflare.

Prévoir un quota et surveiller la consommation Cloudflare avant d’ouvrir l’accès à tous les commerçants. Une indisponibilité, une réponse illisible ou une configuration absente déclenche un retour aux règles locales; la réponse indique ce repli. Aucune réponse IA n’est journalisée.

## Mise en service

1. Ajouter les trois premières variables dans le service backend STAGING; ne jamais mettre le jeton dans Flutter ou dans les variables d’un site public.
2. Redéployer uniquement le backend STAGING après revue et accord de déploiement.
3. Tester avec un espace et des produits de test, puis vérifier qu’aucune opération n’est enregistrée avant confirmation.
4. Pour désactiver immédiatement le fournisseur externe, régler `VIGIE_AI_PROVIDER=local_rules` et redéployer le backend.

Aucun changement Flutter ni recompilation Android/Windows n’est requis pour cette intégration, car l’appel reste côté backend. Une nouvelle version backend est toutefois nécessaire pour la mettre en service.
