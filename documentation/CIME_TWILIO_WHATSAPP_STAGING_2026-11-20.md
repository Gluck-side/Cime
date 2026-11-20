# Intégration Twilio WhatsApp — CIME STAGING

**État : configuration présente sur Render STAGING; le backend est en ligne, mais les webhooks restent à valider après correction d’une dépendance manquante.** Les valeurs secrètes n’ont pas été lues par Codex. Aucun échange réel n’a encore été réalisé; CIME ne doit donc pas afficher l’intégration comme opérationnelle.

## Audit de l’existant

- Avant cette évolution, aucun SDK Twilio, appel backend Twilio, webhook Twilio ni variable `TWILIO_*` n’était présent.
- La récupération de compte WhatsApp existante utilise Supabase Auth et constitue un flux séparé. Ce changement n’altère pas les codes d’authentification Supabase.
- Les liens `wa.me` ouvrent WhatsApp côté utilisateur; ils ne sont pas un envoi serveur par Twilio.
- Aucun schéma PostgreSQL ni aucune migration n’est requis pour cette intégration.

## Ce qui a été ajouté

- Configuration backend pour `TWILIO_ACCOUNT_SID`, `TWILIO_AUTH_TOKEN`, `TWILIO_WHATSAPP_FROM`, `TWILIO_WEBHOOK_BASE_URL` et `TWILIO_WHATSAPP_ALLOWED_RECIPIENTS`.
- Vérification de la signature `X-Twilio-Signature` sur les deux webhooks, avec l’URL HTTPS publique du service staging comme URL canonique. Les signatures sont calculées sur l’URL complète et les paramètres de formulaire, y compris les champs additionnels.
- `POST /api/v1/webhooks/twilio/whatsapp/inbound` valide l’expéditeur; les destinataires absents de la liste d’autorisation reçoivent une réponse TwiML vide. Les expéditeurs autorisés reçoivent un accusé de réception fixe.
- Un webhook entrant déjà vu (SID Twilio déjà journalisé) reçoit une réponse vide afin d’éviter de répéter l’accusé lors d’un renvoi.
- `POST /api/v1/webhooks/twilio/whatsapp/status` valide le callback et accepte les états Twilio connus. Les répétitions séquentielles du même état pour le même SID sont ignorées; les états distincts restent consignés dans le journal existant d’intégration.
- `POST /api/v1/admin/integrations/twilio-whatsapp/test-message` envoie uniquement un texte de test fixe. Le point est réservé aux administrateurs ayant `integrations.read`, refuse tout autre environnement que STAGING et refuse les numéros non autorisés.
- La carte Twilio apparaît dans « Intégrations et services »; le formulaire n’accepte qu’un numéro au format international. Aucun secret n’est transmis au navigateur.
- Les journaux excluent le corps des messages et les numéros. Le SID Twilio est conservé pour corréler les callbacks de livraison.

## Variables pour Render STAGING

Ajouter uniquement au service backend STAGING, après avoir créé/configuré le Sandbox dans le compte Twilio :

| Variable | Valeur attendue |
|---|---|
| `TWILIO_ACCOUNT_SID` | SID `AC…` du compte Twilio Trial |
| `TWILIO_AUTH_TOKEN` | Jeton d’authentification du compte; secret Render seulement |
| `TWILIO_WHATSAPP_FROM` | `whatsapp:+14155238886` (numéro partagé officiel du Sandbox) |
| `TWILIO_WEBHOOK_BASE_URL` | Origine HTTPS publique exacte de l’API STAGING, sans chemin ni slash final |
| `TWILIO_WHATSAPP_ALLOWED_RECIPIENTS` | Tableau JSON de numéros E.164, par exemple `[]`; n’ajouter que les appareils autorisés ayant rejoint le Sandbox |

Le fichier `.env.example` contient des champs vides et ne contient aucun identifiant. Ne jamais copier le jeton dans le code, Flutter, la console web, GitHub, les journaux ou le chat.

### Limite du compte Trial

Le backend de staging accepte au plus **quatre** numéros d’essai supplémentaires : le compte Trial dispose d’une limite globale de cinq numéros vérifiés, numéro principal du compte inclus. Chaque destinataire autorisé doit également avoir rejoint le Sandbox. Cette liste est une autorisation technique d’essai, pas une limite d’utilisateurs ou de commerçants CIME. Elle ne sera pas réutilisée comme plafond du futur compte payant.

Twilio Sandbox impose également ses propres conditions de test et de débit; les limites de l’offre peuvent évoluer et doivent être relues dans la console avant le pilote. Le Sandbox sert aux essais, pas à l’envoi de messages commerciaux.

## Configuration manuelle à réaliser

1. Dans Twilio Console, activer **WhatsApp Sandbox** et conserver le numéro partagé `+14155238886`.
2. Dans les paramètres du Sandbox, configurer l’arrivée des messages en `POST` vers `https://<origine-STAGING>/api/v1/webhooks/twilio/whatsapp/inbound`.
3. **Fait :** les cinq variables ci-dessus sont enregistrées sur le backend STAGING `cime-staging` (`https://gluck-one-staging-j6pr.onrender.com`). Seuls les noms ont été vérifiés; les valeurs secrètes n’ont pas été consultées.
4. Ajouter le numéro de test du propriétaire et, au besoin, jusqu’à trois autres destinataires autorisés dans la liste JSON. Chaque personne doit envoyer le code `join <code du Sandbox>` depuis son WhatsApp et confirmer la réponse Twilio.
5. Le déploiement staging autorisé est en ligne. Le contrôle a mis au jour l’absence de `python-multipart`, nécessaire à la lecture par Starlette des formulaires Twilio; cette dépendance est ajoutée avec verrouillage par empreintes avant le prochain déploiement staging.
6. Depuis la Salle de Supercontrôle STAGING, envoyer le message fixe à un destinataire autorisé. Vérifier sa réception physique, puis répondre au message et vérifier l’accusé de réception.
7. Vérifier que les callbacks de statut passent par HTTPS, que les statuts apparaissent dans l’historique d’intégration et qu’une signature invalide reçoit `403`.
8. Vérifier dans les journaux Render qu’aucun corps de message, numéro complet, jeton ni en-tête de signature n’a été journalisé.

Twilio calcule `X-Twilio-Signature` à partir de l’URL publique exacte et des paramètres de requête, au moyen du jeton d’authentification. Le mécanisme suit l’algorithme documenté par Twilio; l’URL configurée explicitement évite de faire confiance au champ `Host` transmis par le client. Voir [la documentation Twilio sur la sécurité des webhooks](https://www.twilio.com/docs/usage/webhooks/webhooks-security).

Le webhook entrant doit répondre en XML TwiML. Les réponses libres aux messages de clients, modèles approuvés, campagnes, gestion des consentements et envois transactionnels généraux ne sont pas inclus. Voir [la documentation Twilio WhatsApp Sandbox](https://www.twilio.com/docs/whatsapp/sandbox).

## Tests automatisés

Fichier : `gluck_one_backend/tests/test_twilio_whatsapp.py`.

- Validation de configuration, plafond Trial, blocage production et usage obligatoire du numéro Sandbox.
- Vérification de signature, paramètres répétés, signature altérée, URL altérée et signature absente.
- Réponse du webhook entrant uniquement pour l’expéditeur autorisé.
- Vérification et journalisation d’un statut de livraison signé sans numéro ni message, avec suppression d’un callback de statut répété.
- Construction de la requête d’envoi fixe avec callback HTTPS; le client HTTP est simulé.
- Refus avant réseau d’un destinataire non autorisé.
- Refus d’envoi à un profil commerçant sans permission administrateur.

## État des validations et limites

- Suites Twilio et Supercontrôle Admin : **32 tests réussis** (9 tests Twilio et 23 tests Admin), dont un test HTTP réel du webhook entrant avec parsing `application/x-www-form-urlencoded` par Starlette.
- `py_compile` a réussi sur les modules backend modifiés.
- Le build TypeScript/Vite de l’Admin a réussi (`npm run build`).
- Bandit sur les deux modules Twilio : aucun signalement après remplacement de l’assertion par un contrôle explicite.
- `git diff --check` ne signale pas d’erreur dans le lot préparé.
- Les tests d’envoi remplacent le client HTTP; aucun appel Twilio réel n’a été effectué.
- Les cinq variables Twilio sont sauvegardées dans Render STAGING; le numéro Sandbox a été corrigé au format attendu sans exposer ni consulter les secrets.
- Le déploiement Render du commit `74ccb1f` a été confirmé Live. `/health` et `/ready` répondent tous deux 200, avec la base staging indiquée accessible.
- Le contrôle HTTP des webhooks a révélé l’absence de `python-multipart`; Starlette renvoyait 500 avant même la vérification de signature. La dépendance a été ajoutée au manifeste et aux deux verrous, avec hashes PyPI, et le test HTTP local passe. Le prochain déploiement staging doit encore confirmer le correctif en ligne.
- Les URL du Sandbox Twilio ne sont pas encore configurées dans la console Twilio.
- Aucune modification Supabase ni migration n’a été réalisée.
- Aucun échange réel Sandbox, réponse sur téléphone ou callback réseau n’a été validé. CIME n’est pas encore déclarée opérationnelle pour cette intégration.
- Les événements de statut sont conservés dans le journal administratif existant, sans durée de rétention définie dans le code. Une politique de purge devra être décidée avant une utilisation à grande échelle.

## Sécurité et exploitation

- En STAGING uniquement; toute présence de configuration Twilio fait échouer le démarrage si `APP_ENV=production`.
- Uniquement le compte/Sender Sandbox; l’envoi utilise un corps fixe, une URL Twilio HTTPS fixe, une réponse HTTP sans suivi de redirection et un délai réseau borné.
- Les callbacks rejettent les signatures invalides et types de contenu inattendus.
- Aucun message entrant n’est persisté. Le journal existant conserve l’identifiant Twilio et l’état pour la corrélation; il ne conserve pas le numéro ni le texte.
- Aucune migration de données n’est nécessaire.
