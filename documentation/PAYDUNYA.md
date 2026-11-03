# PayDunya — intégration GLUCK ONE

**Rôle :** passerelle des nouvelles demandes de paiement d’abonnement, en mode Sandbox uniquement. Les transactions YengaPay antérieures restent dans l’historique et leur webhook de compatibilité reste disponible pendant le rapprochement; aucun nouveau checkout YengaPay n’est créé.

## API utilisée

Le backend utilise l’API officielle HTTP/JSON PayDunya, sans SDK fournisseur : création `POST https://app.paydunya.com/sandbox-api/v1/checkout-invoice/create`, puis statut `GET https://app.paydunya.com/sandbox-api/v1/checkout-invoice/confirm/{invoice_token}`. Les trois entêtes `PAYDUNYA-MASTER-KEY`, `PAYDUNYA-PRIVATE-KEY` et `PAYDUNYA-TOKEN` sont lus par FastAPI et restent côté serveur. La page de checkout retournée est acceptée uniquement sur HTTPS et l’hôte officiel `app.paydunya.com` sous le chemin Sandbox attendu.

Chaque facture inclut une référence GLUCK unique et les identifiants du workspace, de la formule, du nombre de mois et la devise attendue dans `custom_data`. Le backend conserve le token de facture comme identifiant fournisseur. Une répétition de la demande réutilise la facture pendante plutôt que de créer une deuxième facture; une réponse réseau ambiguë laisse la demande en attente avec sa référence pour rapprochement.

## Validation serveur et activation

La redirection vers l’application n’active rien. Flutter propose une action volontaire « Vérifier » qui demande au backend de lire le statut PayDunya. Le backend vérifie le code de réponse et l’empreinte SHA-512 documentée, puis contrôle le statut `completed`, le token, la référence, le workspace, la formule, la durée et le montant exact avant d’activer l’abonnement associé au workspace. L’IPN `application/x-www-form-urlencoded` valide également le hash documenté et déclenche une nouvelle lecture du statut auprès de PayDunya. Les callbacks répétés sont sérialisés en verrouillant le paiement et les workspaces, puis traités idempotemment.

La réponse officielle d’état d’une facture ne documente pas toujours un champ devise. GLUCK ONE exige donc que le propriétaire confirme que l’application marchande Sandbox est configurée en XOF et que `PAYDUNYA_CURRENCY=XOF` soit explicitement renseigné. Si un champ devise est présent dans la réponse fournisseur, il doit également être `XOF`. Cette configuration ne remplace pas la confirmation humaine du compte et de la devise.

## Variables serveur

Renseigner ces valeurs dans le gestionnaire de secrets du backend ou dans `gluck_one_backend/.env` local (fichier ignoré par Git). Le dépôt ne contient que des champs vides dans `.env.example`.

| Variable | Usage |
|---|---|
| `PAYDUNYA_MODE` | `test` uniquement dans cette livraison; tout autre mode est refusé. |
| `PAYDUNYA_CURRENCY` | `XOF`, après confirmation dans l’application PayDunya Sandbox. |
| `PAYDUNYA_MASTER_KEY` | Secret utilisé pour l’empreinte IPN. |
| `PAYDUNYA_PRIVATE_KEY` | Secret API Sandbox. |
| `PAYDUNYA_TOKEN` | Secret d’identification AppDunya Sandbox. |
| `PAYDUNYA_STORE_NAME` | Nom marchand présenté sur la facture. |
| `PAYDUNYA_CALLBACK_URL` | URL HTTPS publique de `/api/v1/webhooks/paydunya`; laisser vide tant que le backend staging n’est pas publié en HTTPS. |
| `PAYDUNYA_RETURN_URL` | URL HTTPS de retour facultative; elle n’active pas l’abonnement. |
| `PAYDUNYA_CANCEL_URL` | URL HTTPS d’annulation facultative. |

Ne jamais placer ces secrets dans Flutter, React, les variables `VITE_*`, un rapport ou un journal. Le dépôt ne contient que les noms de variables accompagnés de valeurs explicites `replace_with_...` dans les exemples; ces valeurs ne sont pas des clés et doivent être remplacées uniquement dans le coffre serveur. Aucun secret PayDunya n’était présent dans ce worktree au moment de l’intégration.

## Tests et état réel

Les tests unitaires et API utilisent des réponses synthétiques : payload de création, validation de l’hôte checkout, empreinte, token, permissions workspace, montant, idempotence et refus d’une devise/métadonnée incohérente. Ils ne prouvent pas l’accès au Sandbox. Aucun appel PayDunya externe ni paiement Sandbox n’a été exécuté faute de variables Sandbox accessibles à l’environnement Codex.

Pour le test marchand ultérieur : renseigner localement les clés Sandbox, confirmer XOF dans le tableau de bord PayDunya, démarrer l’API sur un environnement staging à base de données dédiée, puis créer et payer une facture avec le client fictif officiel. Vérifier l’IPN seulement après disponibilité d’une URL HTTPS staging; tester refus, attente, annulation, doublon et montant incorrect. Aucun mode Production ou paiement réel ne doit être activé dans cette branche.

## Références officielles

- [Documentation PayDunya — HTTP/JSON, checkout, confirmation d’état et IPN](https://developers.paydunya.com/doc/FR/http_json)
- [Introduction PayDunya — compte fictif, application Sandbox et opérateurs](https://developers.paydunya.com/doc/FR/introduction)
- [Documentation PayDunya Python — hash SHA-512 et IPN](https://developers.paydunya.com/doc/FR/Python)

## État Sandbox — 3 novembre 2026

Le modèle `gluck_one_backend/.env.example` comprend maintenant les variables PayDunya et placeholders fictifs : mode test, devise XOF à confirmer, trois clés serveur, nom marchand et URL callback/retour/annulation. Les URL restent vides jusqu’au staging HTTPS. Aucun secret n’est chargé dans cette session et aucun appel PayDunya Sandbox n’a été exécuté. Tests actuels synthétiques; production refusée par configuration.
