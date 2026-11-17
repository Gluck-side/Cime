# CIME — Remédiation P0 de sécurité

**Date :** 17 novembre 2026
**Périmètre :** corrections locales du checkout, sans appel à Supabase/Render/PayDunya et sans migration distante.
**Statut :** corrections locales terminées et validations locales réussies; validation staging et tests physiques restent obligatoires avant tout verdict de sécurité.

## Remédiations apportées

| Constat de l’audit | Correction locale | Vérification |
|---|---|---|
| Session et refresh token conservés dans SharedPreferences | Stockage dédié via `flutter_secure_storage` : Keystore Android et coffre protégé Windows. L’ancienne session est migrée vers le coffre avant suppression de la copie Preferences. Le vérificateur PKCE est aussi transféré vers ce stockage. | Tests unitaires de migration, écriture, suppression, PKCE; vérification native encore requise sur téléphone et Windows. |
| Les JWT restent acceptés après déconnexion/révocation Supabase | L’API exige `session_id`, vérifie cette session dans `auth.sessions` sur chaque requête protégée en staging/production, et garde une liste locale de révocation par session. L’app appelle `/api/v1/auth/logout` avant le SDK Supabase; si l’API est indisponible, le SDK tente la déconnexion distante puis efface au minimum la session locale. | Tests unitaires pour session absente, refus en erreur de base et révocation API; la lecture réelle de `auth.sessions` reste à valider en staging. |
| Un profil absent est recréé à chaque appel | Une identité sans ligne `profiles` reçoit `403 profile_not_provisioned`; aucune création ne se produit dans l’authentification. Une migration locale ajoute un déclencheur à la création d’une identité Supabase, et uniquement à cet événement. | Test backend qui confirme l’absence de recréation; test réel du déclencheur à faire sur Supabase local/staging. |
| Le support admin remettait un mot de passe provisoire de 6 chiffres alors que CIME exige 8 caractères pour le remplacer | Le Super Admin remet maintenant un mot de passe provisoire alphanumérique de 16 caractères, non journalisé; l’interface l’identifie comme un mot de passe à changer à la prochaine connexion. | Test unitaire backend avec requête Supabase simulée : vérifie la longueur minimale, l’envoi et l’absence du secret dans l’audit. Aucun appel Supabase réel. |
| Mode JWT `hs256_legacy` activable en environnement commercial | Configuration staging/production exige `SUPABASE_JWT_MODE=jwks`; les algorithmes JWKS sont limités à `ES256` et `RS256`. Le mode HMAC demeure disponible en développement/test seulement. | Tests de validation de configuration et de claims `session_id` requis. |
| Accès inter-espaces | Le résolveur existant exige le propriétaire ou une adhésion active pour un `X-Workspace-ID`; les routes d’activité restent filtrées par l’espace vérifié côté serveur. Les adhésions suspendues/révoquées échouent. | Suite backend complète réussie, dont les tests `test_workspaces.py`. |

## Résultats de validation locale

- Backend : **251 tests réussis** (`pytest -q`, 17 novembre 2026; socket loopback local du TestClient autorisé pour le runner).
- Flutter : **102 tests réussis**; tests ciblés de stockage sécurisé, session API et parcours Vigie réussis.
- Test Flutter de calcul total/solde : **4 tests réussis** (exécution précédente).
- Analyse Dart ciblée sur le stockage/session et les points d’intégration : **aucune anomalie**.
- Administration React : `pnpm run build` (TypeScript puis Vite) réussi après la correction de récupération assistée.
- Les tests locaux n’atteignent pas Supabase distant, Render, PayDunya ni les paiements réels.
- L’exécution Flutter complète retentée pendant cette passe n’a pas rendu de résultat exploitable dans l’environnement; le dernier résultat exploitable reste la validation précédente de 102 tests. À répéter dans un environnement Flutter fonctionnel avant livraison.

## Migrations locales ajoutées

- `gluck_one_backend/alembic/versions/20261117100000_auth_session_security.py` : table backend de révocations; sur PostgreSQL compatible Supabase, déclencheur de création du profil à l’inscription Auth.
- `supabase/migrations/20261117100000_auth_session_security.sql` : version Supabase locale, avec RLS et révocation des accès directs API à la table backend.

Ces fichiers ne sont **pas appliqués** à un projet distant. Le CLI Supabase n’est pas installé dans l’environnement local; le fichier SQL a été créé en suivant le format/versionnement des migrations déjà présentes. Il faut comparer le plan de migration et le schéma effectif avant application au staging. Aucune opération de production ou de paiement n’a été tentée.

## Risques résiduels et limites

1. **Permission PostgreSQL staging non vérifiée.** L’utilisateur configuré par `DATABASE_URL` doit pouvoir lire `auth.sessions(id,user_id)`. Si la requête échoue, CIME répond `503 session_validation_unavailable` et refuse les requêtes protégées; le backend ne retombe pas en vérification stateless. Il faut vérifier et accorder uniquement le privilège nécessaire au rôle d’exécution staging. Ne pas exécuter le backend en production avec un mode `local`.
2. **Migration de la table de révocation requise.** `/ready` inclut `revoked_auth_sessions`; avant cette migration, le service doit rester non prêt. Pas de migration distante exécutée par ce travail.
3. **Inscription des nouveaux comptes.** La création du profil repose maintenant sur le déclencheur `auth.users` de Supabase. Les nouveaux comptes ne pourront pas terminer leur première connexion tant que ce déclencheur n’est pas installé. Les comptes existants doivent conserver leur profil; tout compte Auth sans profil doit passer par le support au lieu d’être recréé automatiquement.
4. **Session sécurisée non migrée avant mise à jour.** La copie SharedPreferences existante n’est supprimée qu’au premier démarrage de la version contenant cette migration. Les versions antérieures installées conservent leur comportement jusqu’à mise à jour.
5. **Portée de la liste locale de révocation.** Les identifiants de session révoqués sont conservés, sans date de purge automatique. Une procédure de rétention sûre doit être définie avant forte croissance; une entrée ne doit jamais être purgée si la session Supabase est encore active.
6. **Matériel et système d’exploitation.** Les tests Flutter utilisent un coffre factice; ils ne prouvent pas le comportement du Keystore Android, DPAPI/stockage Windows, restauration de sauvegarde, réinstallation, ou protection sur appareil compromis.
7. **RLS effectif et comptes privilégiés.** Les rôles/grants de Supabase, l’identité de `DATABASE_URL`, les réglages Auth et l’état du déploiement Render demeurent à contrôler sur le seul staging. Les fichiers SQL locaux ne prouvent pas leur application.

## Procédure de validation staging

1. Confirmer l’identifiant du projet staging et `DATABASE_URL` sans afficher l’URI; vérifier explicitement qu’ils correspondent au staging. Ne pas sélectionner Production.
2. Examiner le diff des deux migrations locales et le résultat du dry-run. Vérifier `revoked_auth_sessions`, le déclencheur `auth.users`, la fonction `SECURITY DEFINER` (schéma privé, `search_path` fixe, droits révoqués) et les grants de lecture de `auth.sessions`.
3. N’appliquer les migrations distantes qu’après autorisation explicite distincte. Cette mission ne fournit pas cette autorisation.
4. Configurer `APP_ENV=staging`, `SUPABASE_JWT_MODE=jwks`, `SUPABASE_SESSION_VALIDATION=supabase_db`, l’issuer/audience staging exacts et une clé client publishable. Confirmer que le rôle DB ne possède pas `SUPERUSER`/`BYPASSRLS`, et qu’il dispose du seul accès nécessaire à `auth.sessions`.
5. Créer un compte fictif neuf; confirmer que le déclencheur crée un profil commerçant et son espace personnel une fois. Supprimer uniquement un compte de test selon procédure staging, puis vérifier qu’un ancien jeton n’entraîne jamais la recréation du profil.
6. Connecter deux utilisateurs fictifs sur deux espaces. Vérifier lecture/écriture de l’espace autorisé, refus d’un espace inconnu, d’un tiers, d’un membre suspendu et d’un membre révoqué.
7. Déconnecter un utilisateur, puis rejouer son ancien JWT depuis un client de test: l’API doit répondre 401. Révoquer une session depuis le dashboard Supabase et vérifier le même résultat avant expiration du JWT. Tester aussi une panne de lecture `auth.sessions`: réponse 503 fermée.
8. Vérifier Android et Windows : connexion, récupération de session après redémarrage, migration depuis l’ancienne préférence, fermeture de session, et absence du refresh token dans les fichiers ordinaires/logs/artefacts.
9. Répéter la suite Flutter complète et l’analyse Dart, puis compiler Android/Windows; conserver les journaux de résultat sans secret. Aucun paiement réel ne fait partie de ces tests.

## Interventions humaines restantes

- Autoriser explicitement, le moment venu, l’application des migrations au staging uniquement après dry-run et confirmation du bon projet.
- Faire vérifier/configurer les privilèges DB staging pour `auth.sessions`; l’application ne contourne pas ce contrôle en cas d’erreur.
- Effectuer les tests physiques Android et Windows et les essais de récupération/déconnexion sur plusieurs sessions.
- Faire vérifier l’application des migrations, les réglages Auth, RLS et les grants du staging par une personne ayant accès au tableau de bord Supabase.
- Conserver Production et PayDunya Live intacts pendant ces validations.

## État final

Ce lot durcit les chemins locaux et les tests backend passent, mais **ne certifie pas CIME comme sécurisée ni commercialisable**. La validation dépend de la migration et des contrôles staging ci-dessus, des tests Flutter/builds Android et Windows répétés, et des essais sur appareils réels.
