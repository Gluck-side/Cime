# Préparation PayDunya Live — GLUCK ONE

Dernière mise à jour : 10 novembre 2026

## Décision de sécurité

PayDunya Live est maintenant **pris en charge par le code local, mais demeure désactivé**. Le mode par défaut reste Sandbox (`PAYDUNYA_MODE=test`, `PAYDUNYA_LIVE_ENABLED=false`). Le backend refuse le Sandbox en production et refuse Live hors production. Pour accepter une facture Live, il faut simultanément `APP_ENV=production`, `PAYDUNYA_MODE=live`, `PAYDUNYA_LIVE_ENABLED=true`, trois clés marchandes Live, `PAYDUNYA_CURRENCY=XOF`, un callback HTTPS et un enregistrement d’activation séparé créé par le Super Administrateur. L’absence de cet enregistrement garde les nouvelles demandes bloquées. Ces changements n’ont pas été poussés ou déployés; aucun compte marchand ni transaction externe n’a été testé.

Le passage en production constitue une opération financière réelle. Il exige le compte marchand activé, les clés Live déposées uniquement dans le coffre de l’hébergement, les URL publiques vérifiées, le parcours Sandbox de bout en bout réussi et une autorisation humaine avant la première activation. Le drapeau serveur et le réglage Super Administrateur sont deux garde-fous séparés. Aucune clé ni donnée de compte ne doit être transmise dans le chat, dans cette documentation ou dans Git.

## Intégration constatée

- Création de facture : `POST /api/v1/subscription/payment-intents`; le montant, la formule, la durée et le workspace sont calculés et conservés côté serveur.
- Vérification utilisateur : `POST /api/v1/subscription/payments/{reference}/verify`; la redirection navigateur seule n’active pas de forfait.
- Notification : `POST /api/v1/webhooks/paydunya`; le backend vérifie le hash SHA-512, la référence, le token, la formule, la durée, la devise et le montant, puis relit la facture chez PayDunya avant activation.
- Idempotence : le paiement et le workspace sont verrouillés pendant la confirmation; une répétition ne crée pas un second abonnement. Les notifications authentifiées reçues après cette mise à jour sont consignées dans `admin_audit_log` sans enregistrer le hash, les clés ni le corps brut.
- Contrôle administrateur : `GET /api/v1/admin/payment-provider` n’expose que des états booléens, des compteurs et des dates. Les réglages des nouvelles demandes sont journalisés et l’écriture est réservée au Super Administrateur.
- Historique : `GET /api/v1/admin/payments` accepte recherche par référence, statut, prestataire, période et workspace; `GET /api/v1/admin/payments/{id}` renvoie les détails et événements d’audit associés. Les liens de checkout et valeurs secrètes ne sont pas renvoyés.
- YengaPay demeure une méthode historique; aucune donnée historique n’est supprimée.

Les statuts locaux actuels sont `pending`, `verified` et `rejected`. `verified` est attribué après confirmation serveur, et non à la réception de l’IPN. Les remboursements ne sont pas implémentés. Le journal n’est exhaustif qu’à partir du déploiement de la consignation des IPN authentifiés; l’historique antérieur ne peut pas être reconstitué depuis la base actuelle.

## Paramètres et secrets

Le modèle Sandbox existant accepte les variables serveur suivantes, sans valeurs dans le dépôt :

| Variable | Usage |
|---|---|
| `PAYDUNYA_MODE` | `test` par défaut; `live` uniquement en production avec les garde-fous ci-dessous. |
| `PAYDUNYA_LIVE_ENABLED` | `false` par défaut; `true` requis avec `APP_ENV=production` et `PAYDUNYA_MODE=live`. |
| `PAYDUNYA_CURRENCY` | `XOF` seulement. |
| `PAYDUNYA_MASTER_KEY` | Secret serveur utilisé par l’API et la vérification IPN; valeur Sandbox en staging, valeur Live en production. |
| `PAYDUNYA_PRIVATE_KEY` | Secret serveur de l’application PayDunya dans l’environnement correspondant. |
| `PAYDUNYA_TOKEN` | Secret serveur de l’application PayDunya dans l’environnement correspondant. |
| `PAYDUNYA_CALLBACK_URL` | URL IPN HTTPS; obligatoire au démarrage lorsque le mode Live est autorisé. Sa joignabilité reste à tester. |
| `PAYDUNYA_RETURN_URL` | URL de retour HTTPS facultative. |
| `PAYDUNYA_CANCEL_URL` | URL d’annulation HTTPS facultative. |

La présence des trois identifiants ne prouve pas leur validité. L’API PayDunya documente la création et la confirmation de facture, mais aucun contrôle neutre de connexion n’est utilisé par la console. La page ne crée donc pas de facture « de test » cachée.

Références officielles : [documentation PayDunya HTTP/JSON](https://developers.paydunya.com/doc/FR/http_json) et [documentation SoftPay](https://developers.paydunya.com/doc/FR/softpay). Elles distinguent les endpoints de test `/sandbox-api/v1/` et de production `/api/v1/`, ainsi que les chemins de checkout Sandbox et Live. Elles décrivent la confirmation par token, le callback IPN et les statuts fournisseur. Les moyens de paiement disponibles doivent être vérifiés dans le compte marchand; ils ne sont pas déduits du code de GLUCK ONE.

## Salle de Supercontrôle

La section des paiements expose maintenant :

- l’environnement réellement renvoyé par le backend, la présence des secrets sans valeurs, l’état de connexion (non vérifié tant qu’aucune vérification valable n’a eu lieu), la devise et le réglage des nouvelles demandes ;
- la configuration des URLs HTTPS sous forme de booléens, sans publier leur contenu ni prétendre qu’elles sont joignables ;
- les nombres de transactions PayDunya par statut, la dernière confirmation serveur et la dernière notification authentifiée consignée ;
- la recherche, le filtrage et le détail de transactions enregistrées, avec les événements d’audit disponibles ;
- une checklist dédiée au lancement Live indiquant clairement les blocages techniques, les preuves manquantes et les interventions du responsable marchand.

La console n’affirme pas enregistrer les erreurs du prestataire : aucun journal d’erreurs opérationnel complet n’existe actuellement. L’historique IPN affiché n’est pas rétroactif et n’atteste pas la livraison ou la réception d’une notification ancienne.

## Checklist Go/No-Go

| Contrôle | État à la clôture de cette mission | Preuve / action restante |
|---|---|---|
| Garde-fous Live | Validés par tests locaux simulés | Mode par défaut `test`, flag Live faux par défaut, blocage hors production, clés XOF et callback HTTPS requis, réglage Super Administrateur explicite en production. Aucun changement d’hébergement n’a été fait. |
| Présence des clés Sandbox | À vérifier dans l’environnement d’hébergement | Indicateur sans valeurs; une présence ne vaut pas test réseau. |
| Création de facture | Tests simulés disponibles; test marchand à faire | Un test Sandbox volontaire est nécessaire pour la preuve fournisseur. |
| Authentification IPN | Couverture automatisée locale | Tester l’URL publique avec le compte Sandbox; aucun callback Live. |
| Doublons | Test automatisé ajouté | Une notification répétée ne doit produire qu’un abonnement. |
| Montant/devise/workspace | Contrôles et tests backend | Tester les scénarios négatifs Sandbox; XOF uniquement. |
| Timeout et rapprochement | Partiel | Délai borné; pas de rejeu automatique. Une issue inconnue est rapprochée avant toute nouvelle facture. |
| Credentials Live isolés | Non configuré | Déposer les valeurs Live uniquement dans le coffre de l’environnement de production; présence et validité non vérifiées. |
| IPN Live HTTPS | Non vérifié | URL exigée par le garde-fou mais sa disponibilité publique et la réception réelle restent à tester. |
| URLs Live de retour/annulation | Non vérifiées | À définir puis tester sur les domaines de production. |
| Statuts / remboursements | Partiel | Les états locaux sont limités aux statuts implémentés; le remboursement nécessite une procédure et API validées. |
| Permissions admin | Couverture automatisée locale | La CI du commit livré et les tests négatifs sur l’environnement cible restent requis. |
| Parcours Sandbox bout en bout | Non vérifié | Tests simulés seulement; un essai du compte marchand reste nécessaire. |
| Compte marchand et formalités | Intervention humaine | Le représentant habilité valide compte, conditions, méthodes, règlements et éventuels frais auprès de PayDunya. |
| Autorisation Live finale | En attente du Go/No-Go global | La fonctionnalité Live est désactivée; aucun paiement réel n’a été créé. N’activer le drapeau serveur et le réglage Super Administrateur qu’après validation de staging et autorisation du propriétaire. |

## Actions humaines regroupées

1. Dans l’espace PayDunya Business, confirmer l’activation du compte marchand, les formalités, la devise XOF, les méthodes de paiement, les conditions commerciales et l’accès Sandbox.
2. Déposer les clés Sandbox exclusivement dans le coffre de secrets de l’hébergement de staging et renseigner une URL IPN HTTPS accessible. Ne pas copier les clés vers le navigateur ni vers Git.
3. Après déploiement de cette version en staging, réaliser avec le compte marchand un paiement Sandbox réussi et un scénario d’échec/annulation, puis comparer les statuts et événements dans la Salle de Supercontrôle.
4. Avant toute vente réelle, obtenir la décision finale de lancement Live après les tests de staging, définir les secrets/URLs dans l’environnement de production, puis activer séparément le drapeau serveur et le réglage Super Administrateur. Cette revalidation n’a préparé aucun secret, n’a pas basculé de mode, n’a créé aucune facture réelle et n’a rien déployé en production.

## Références techniques

- Backend : `gluck_one_backend/app/config.py`, `app/paydunya.py`, `app/payment_routes.py`, `app/admin.py`.
- Console : `gluck_one_admin/src/main.tsx` et `src/style.css`.
- Tests : `gluck_one_backend/tests/test_paydunya.py` et `tests/test_admin.py`.
- Schéma utilisé : table existante `subscription_payments` et journal existant `admin_audit_log`; aucune migration distante ni nouvelle migration n’est incluse dans cette amélioration.


## Validation du code livré — 4 novembre 2026

Le code de contrôle PayDunya a été publié sur `stabilisation/preproduction` au commit `d1847ecefeb0aa064d0f236e6f0c9a0824666e4d`. Le workflow [quality #23](https://github.com/Gluck-side/GLUCK-ONE/actions/runs/41793803676) est vert : tests/audit backend, build/audit Admin, analyse/tests Flutter et Gitleaks. Les 149 tests backend locaux et le build Admin local sont également réussis.

Cette preuve concerne le code et la CI uniquement. Elle ne valide pas la connexion au compte marchand, un IPN public, une transaction Sandbox, l’environnement Supabase, une sauvegarde, ni le mode Live. Le mode Live demeure non pris en charge et désactivé; la PR #1 reste ouverte et non fusionnée.


## Limite de vérification de la devise — 4 novembre 2026

La réponse de confirmation HTTP/JSON montrée dans la documentation PayDunya expose le montant, le mode et le statut, mais ne documente pas un champ devise obligatoire. Le backend impose `PAYDUNYA_CURRENCY=XOF` et rejette toute devise différente si PayDunya en renvoie une; en l’absence du champ, la réponse ne permet pas de prouver la devise transaction par transaction. La confirmation que l’application et le compte marchand PayDunya facturent bien en XOF reste donc une vérification obligatoire du représentant marchand. Un test négatif automatisé confirme qu’une devise explicitement renvoyée comme USD est rejetée; il est simulé et n’appelle pas le fournisseur.

Référence : [documentation PayDunya HTTP/JSON — réponse de confirmation](https://developers.paydunya.com/doc/FR/http_json).


## Test devise et CI finale — 4 novembre 2026

Le test négatif de devise explicite incompatible (`USD`) est présent dans `tests/test_paydunya.py` et vérifié par le run [GitHub Actions quality #27](https://github.com/Gluck-side/GLUCK-ONE/actions/runs/41799122249), réussi sur `ffb5cf0a051a4511735b01ad10e06417ad2c766e`. Les jobs Python/sécurité, Admin, Flutter et Gitleaks sont verts. Ceci reste un test simulé : l’exemple officiel de réponse HTTP/JSON ne garantit pas un champ devise obligatoire, donc le représentant marchand doit confirmer XOF dans le compte PayDunya. Aucun essai réel Sandbox ou Live n’a été réalisé.


## Revalidation locale du code à garde-fous Live — 10 novembre 2026

Le code local sélectionne maintenant les endpoints et URLs checkout officiels selon `PAYDUNYA_MODE`, valide que le token correspond à l’URL et refuse Live hors production. Une confirmation dont le champ `mode` diffère de l’environnement actif est également rejetée; le champ est obligatoire dans les réponses Live. En production, Live exige `PAYDUNYA_LIVE_ENABLED=true`, les trois identifiants, XOF et un callback HTTPS. Le backend exige aussi un enregistrement Super Admin audité en mode Live; une activation Sandbox héritée n’est pas réutilisée. Les tests couvrent les appels avec faux transport et le tarif annuel de 10 mois; **202 tests backend** passent, Bandit ne remonte aucun constat et `pip check` est propre. Le build Admin TypeScript/Vite réussit. Aucun secret Live, appel PayDunya, paiement Sandbox, paiement Live, déploiement ou modification de service n’a été réalisé. Le `pnpm audit --prod` de recontrôle n’a pas abouti à cause d’une erreur DNS; le contrôle antérieur du jour était propre et les dépendances n’ont pas changé.
