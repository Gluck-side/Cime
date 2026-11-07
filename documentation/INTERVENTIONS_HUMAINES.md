# Actions restantes pour commercialiser GLUCK ONE

État mis à jour le 7 novembre 2026. Les changements de code et contrôles CI ne remplacent pas les opérations listées ci-dessous. Ne partagez jamais un mot de passe, une clé privée, un code de validation ou une donnée bancaire dans le dépôt ou le chat.

## 1. Relier le staging à PostgreSQL

Le projet Supabase séparé `GLUCK-ONE-STAGING` (`sytvjinzmrjrrmztufsd`) est actif, vide de comptes et données métier, et possède 12 migrations. La migration RLS de nettoyage a été appliquée et vérifiée. Le service Render `GLUCK-ONE` n’a pas encore `DATABASE_URL`.

1. Dans le dashboard Supabase, confirmez le nom et le ref `sytvjinzmrjrrmztufsd`, puis réinitialisez le mot de passe PostgreSQL de **staging**. Cette soumission finale doit être effectuée par le propriétaire du compte.
2. Conservez le mot de passe dans votre gestionnaire de secrets. Ne le transmettez pas dans le chat.
3. Ajoutez au service Render `GLUCK-ONE` la variable `DATABASE_URL` avec le pooler de session Supabase en région Frankfurt et SSL, selon le modèle non secret de [PREPRODUCTION_STAGING.md](PREPRODUCTION_STAGING.md). Ne modifiez aucun service de production.
4. Après le déploiement staging, vérifiez `/health` et `/ready`, puis confirmez dans les logs que la base active est PostgreSQL staging et qu’aucune valeur de secret n’est journalisée.

L’accès navigateur local de cette session a récemment été signalé comme désactivé. Si vous utilisez le dashboard vous-même, vous pouvez terminer ces opérations directement; autrement, activez l’accès local dans Work et relancez la session. Ne mettez pas de secret dans la conversation.

## 2. Effectuer la recette avec des données synthétiques

Après le raccordement du staging, créer des comptes fictifs et vérifier :

- inscription/connexion Auth, récupération et changement obligatoire du PIN, expiration et révocation des sessions;
- droits des rôles, isolation RLS entre utilisateurs et espaces, invitations et quotas;
- ventes, achats, stocks et opérations métier par type d’espace;
- synchronisation multi-appareil, doublons idempotents, réseau intermittent et reprise;
- parcours PayDunya **Sandbox** de réussite, échec, annulation, notification signée et répétition idempotente;
- sauvegarde puis restauration sur un projet staging jetable séparé.

Ne pas utiliser de données réelles de clients pour cette recette.

## 3. Préparer Android

Le dépôt compile Android Release en CI pour APK et AAB; le niveau minimal configuré est API 24 (Android 7.0). Les builds CI ne sont pas signés pour la distribution.

- Configurer un keystore d’upload privé au moyen de secrets protégés CI : `ANDROID_KEYSTORE_PATH`, `ANDROID_KEY_ALIAS`, `ANDROID_KEYSTORE_PASSWORD`, `ANDROID_KEY_PASSWORD`.
- Configurer le compte Play Console, l’identité et la fiche de l’application, Play App Signing, politique de confidentialité et pays de diffusion.
- Publier d’abord sur un canal de test fermé, installer sur des téléphones représentatifs (dont un appareil Android 7/API 24), et valider les parcours hors ligne, PDF, appareil photo/fichiers si utilisés et mise à jour.

Aucun APK/AAB de production signé ni essai récent sur appareil physique n’est attesté.

## 4. Préparer Windows

Le build Windows Release compile, mais le dépôt ne fournit pas d’installateur signé. Décider entre version portable, MSIX ou installateur, puis préparer l’identité éditeur/certificat et le canal de diffusion. Tout certificat ou service payant requiert une validation budgétaire. Tester l’installation, la mise à jour, la désinstallation et la conservation des données sur une machine cible.

## 5. Confirmer les conditions commerciales

Avant d’accepter des clients payants, le propriétaire doit confirmer les conditions du compte marchand PayDunya et les méthodes XOF réellement disponibles en Sandbox, publier les conditions d’utilisation et la politique de confidentialité, vérifier les obligations locales de protection des données, fiscalité et facturation, fournir un canal de support opérationnel, et décider des plafonds de prix/quota qui restent indéterminés.

Aucune transaction réelle n’a été effectuée. Le backend et les parcours restent limités au mode Sandbox; une activation Live exigerait une autorisation séparée. Le service Render utilise actuellement l’offre Free, qui ne convient pas à une mise en production commerciale. Tout passage à une offre payante ou création de ressource facturée doit être validé côté budget.

## 6. Dépôt et décision de publication

La PR #3 (`feature/gluck-one-domain-tools` vers `stabilisation/preproduction`) est ouverte. La CI du commit de code `aace77c` réussit les six jobs : Admin, Flutter, backend/sécurité, Android APK/AAB, Windows et Gitleaks. La fusion déclenche le déploiement automatique de préproduction; attendre que le service soit relié au staging avant de le fusionner. Ne pas fusionner vers production ni activer des paiements réels dans cette étape.