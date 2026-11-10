# PayDunya — intégration GLUCK ONE

**Rôle :** passerelle des nouvelles demandes d’abonnement. Le code local accepte Sandbox en staging et inclut un mode Live protégé; la configuration actuelle reste en Sandbox et les paiements Live ne sont pas activés. Les transactions YengaPay antérieures restent dans l’historique et leur webhook de compatibilité reste disponible pendant le rapprochement; aucun nouveau checkout YengaPay n’est créé.

## API utilisée

Le backend utilise l’API officielle HTTP/JSON PayDunya, sans SDK fournisseur. En `test`, création `POST https://app.paydunya.com/sandbox-api/v1/checkout-invoice/create` et confirmation `GET https://app.paydunya.com/sandbox-api/v1/checkout-invoice/confirm/{invoice_token}`. En `live`, mêmes routes sous `https://app.paydunya.com/api/v1/`. Les trois entêtes `PAYDUNYA-MASTER-KEY`, `PAYDUNYA-PRIVATE-KEY` et `PAYDUNYA-TOKEN` sont lus par FastAPI et restent côté serveur. Les URL de checkout sont limitées à HTTPS, l’hôte officiel et le chemin correspondant au mode; le token retourné doit correspondre exactement à celui du lien.

Chaque facture inclut une référence GLUCK unique et les identifiants du workspace, de la formule, du nombre de mois et la devise attendue dans `custom_data`. Le backend conserve le token de facture comme identifiant fournisseur. Une répétition de la demande réutilise la facture pendante plutôt que de créer une deuxième facture; une réponse réseau ambiguë laisse la demande en attente avec sa référence pour rapprochement.

## Validation serveur et activation

La redirection vers l’application n’active rien. Flutter propose une action volontaire « Vérifier » qui demande au backend de lire le statut PayDunya. Le backend vérifie le code de réponse et l’empreinte SHA-512 documentée, puis contrôle le statut `completed`, le token, la référence, le workspace, la formule, la durée et le montant exact avant d’activer l’abonnement associé au workspace. L’IPN `application/x-www-form-urlencoded` valide également le hash documenté et déclenche une nouvelle lecture du statut auprès de PayDunya. Les callbacks répétés sont sérialisés en verrouillant le paiement et les workspaces, puis traités idempotemment.

La réponse officielle d’état d’une facture ne documente pas toujours un champ devise. GLUCK ONE exige donc que le propriétaire confirme que l’application marchande Sandbox est configurée en XOF et que `PAYDUNYA_CURRENCY=XOF` soit explicitement renseigné. Si un champ devise est présent dans la réponse fournisseur, il doit également être `XOF`. Cette configuration ne remplace pas la confirmation humaine du compte et de la devise.

## Variables serveur

Renseigner ces valeurs dans le gestionnaire de secrets du backend ou dans `gluck_one_backend/.env` local (fichier ignoré par Git). Le dépôt ne contient que des champs vides dans `.env.example`.

| Variable | Usage |
|---|---|
| `PAYDUNYA_MODE` | `test` par défaut; `live` uniquement dans `APP_ENV=production`. |
| `PAYDUNYA_LIVE_ENABLED` | `false` par défaut; `true` requis pour charger le mode Live. |
| `PAYDUNYA_CURRENCY` | `XOF`, après confirmation dans l’application PayDunya correspondant à l’environnement. |
| `PAYDUNYA_MASTER_KEY` | Secret utilisé pour l’empreinte IPN. |
| `PAYDUNYA_PRIVATE_KEY` | Secret API propre au Sandbox ou à Live. |
| `PAYDUNYA_TOKEN` | Secret d’identification propre à l’environnement PayDunya. |
| `PAYDUNYA_STORE_NAME` | Nom marchand présenté sur la facture. |
| `PAYDUNYA_CALLBACK_URL` | URL HTTPS publique de `/api/v1/webhooks/paydunya`; obligatoire si le garde-fou Live est activé. |
| `PAYDUNYA_RETURN_URL` | URL HTTPS de retour facultative; elle n’active pas l’abonnement. |
| `PAYDUNYA_CANCEL_URL` | URL HTTPS d’annulation facultative. |

Ne jamais placer ces secrets dans Flutter, React, les variables `VITE_*`, un rapport ou un journal. Le dépôt ne contient que les noms de variables accompagnés de valeurs explicites `replace_with_...` dans les exemples; ces valeurs ne sont pas des clés et doivent être remplacées uniquement dans le coffre serveur. Aucun secret PayDunya n’était présent dans ce worktree au moment de l’intégration.

## Tests et état réel

Les tests unitaires et API utilisent des réponses synthétiques : endpoints Sandbox et Live, garde-fous de configuration, correspondance stricte du token checkout, empreinte, permissions workspace, montant, idempotence et refus d’une devise/métadonnée incohérente. Ils ne prouvent pas l’accès fournisseur. Aucun appel PayDunya externe, paiement Sandbox ou paiement Live n’a été exécuté faute de variables marchandes accessibles à l’environnement Codex. Le Live ne peut accepter une demande en production qu’avec les clés configurées, le flag serveur et une activation Super Admin explicite.

Pour le test marchand ultérieur : renseigner les clés Sandbox dans un environnement staging à base de données dédiée, confirmer XOF, puis créer et payer une facture de test. Vérifier l’IPN après disponibilité d’une URL HTTPS; tester refus, attente, annulation, doublon et montant incorrect. Garder `PAYDUNYA_LIVE_ENABLED=false` et ne pas activer Live avant la validation complète de staging et le Go/No-Go commercial.

## Références officielles

- [Documentation PayDunya — HTTP/JSON, checkout, confirmation d’état et IPN](https://developers.paydunya.com/doc/FR/http_json)
- [Introduction PayDunya — compte fictif, application Sandbox et opérateurs](https://developers.paydunya.com/doc/FR/introduction)
- [Documentation PayDunya Python — hash SHA-512 et IPN](https://developers.paydunya.com/doc/FR/Python)

## État Sandbox — 3 novembre 2026

Le modèle `gluck_one_backend/.env.example` comprend maintenant les variables PayDunya et placeholders fictifs : mode test, devise XOF à confirmer, trois clés serveur, nom marchand et URL callback/retour/annulation. Les URL restent vides jusqu’au staging HTTPS. Aucun secret n’est chargé dans cette session et aucun appel PayDunya Sandbox n’a été exécuté. Tests actuels synthétiques; production refusée par configuration.
