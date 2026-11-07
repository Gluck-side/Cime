# Préproduction GLUCK ONE — état vérifié

Dernière vérification : 7 novembre 2026. Ce document décrit les environnements et les opérations réellement constatés; les anciens rapports datés ailleurs dans le dépôt sont historiques.

## Environnements

- **Staging Supabase** : projet distinct `GLUCK-ONE-STAGING`, ref `sytvjinzmrjrrmztufsd`, région `eu-central-1`, PostgreSQL 17.11, état `ACTIVE_HEALTHY`.
- **Données staging** : les tables Auth, profils, espaces, produits, ventes, abonnements et paiements sont à zéro. Aucune donnée de production n’a été copiée.
- **Migrations** : 12 entrées; dernière migration `20261107122223_rls_policy_cleanup`.
- **Production Supabase** : projet distinct `GLUCK-ONE`, ref `ajdjswrdgcorthyedljo`, PostgreSQL 17.11. Dans cette campagne, aucune migration ou modification de configuration n’a été appliquée à ce projet.
- **Render** : service `GLUCK-ONE`, branche `stabilisation/preproduction`, région Oregon, offre Free, déploiement automatique après commit. La variable `DATABASE_URL` n’était pas configurée lors de la dernière inspection; l’application n’est donc pas encore reliée au PostgreSQL staging. `healthCheckPath` est vide.

## Migration RLS appliquée au staging

La migration `20261107122223_rls_policy_cleanup` a été appliquée au seul projet staging, puis vérifiée par lecture de `pg_policies`.

- Les dix anciennes politiques de lecture `USING (false)` restent présentes, mais ciblent désormais `postgres` plutôt que `authenticated`; aucun objet de politique n’a été supprimé.
- `profile_read_self`, `profile_name_update_self` et `workspace_member_read` emploient `(SELECT auth.uid())`.
- Après migration, les avertissements de performance concernant les politiques permissives redondantes et les appels initplan RLS ne sont plus présents.
- Restent des informations d’indexation : 35 clés étrangères sans index couvrant et 15 index signalés inutilisés. Ne pas ajouter ou supprimer d’index sur la base d’un staging vide.
- Les quatre alertes de sécurité `rls_enabled_no_policy` concernent des tables d’administration/configuration sans accès client direct. Les advisories de santé sont vides. Les permissions effectives backend et l’isolation utilisateur doivent encore être testées avec des comptes staging.

## Connexion Render au staging — étape restante

Le mot de passe PostgreSQL staging doit être réinitialisé dans la console Supabase du projet `sytvjinzmrjrrmztufsd`. L’API SQL n’a pas les droits `ALTER ROLE`. Le propriétaire doit lui-même soumettre le changement de mot de passe dans le dashboard et le conserver dans son gestionnaire de secrets. Ne jamais le coller dans le dépôt ou le chat.

Après cette étape, configurer `DATABASE_URL` sur le seul service Render `GLUCK-ONE`, avec le pooler Supavisor en mode session et SSL. Modèle non secret :

```text
postgresql+psycopg://postgres.sytvjinzmrjrrmztufsd:<MOT_DE_PASSE_URL_ENCODE>@aws-0-eu-central-1.pooler.supabase.com:5432/postgres?sslmode=require
```

Encoder les caractères réservés du mot de passe pour l’URI. La variable doit être ajoutée en fusionnant les paramètres existants. Enregistrer les changements provoquera le déploiement Render; vérifier ensuite que le service actif utilise PostgreSQL staging, sans exposer la valeur du secret.

La dernière vérification CUA a indiqué que l’usage du navigateur local n’était pas disponible dans cette session. Cette session ne résout pas non plus le domaine public Render; `/health` et `/ready` n’ont donc pas encore été validés depuis cet environnement.

## Recette staging à terminer

Après connexion de la base et déploiement du code candidat :

1. Vérifier `/health` et `/ready`; le dernier doit confirmer le schéma PostgreSQL attendu.
2. Créer seulement des comptes et espaces synthétiques; tester Auth, les rôles, l’isolation entre espaces, les invitations et les limites de forfait.
3. Tester synchronisation multi-appareil, reprise après réseau intermittent et concurrence des opérations sur PostgreSQL réel.
4. Effectuer un parcours PayDunya Sandbox et contrôler la notification/IPN, son idempotence, le montant, la devise et l’état d’abonnement.
5. Tester sauvegarde et restauration sur une cible jetable staging séparée. Ne pas restaurer ou migrer vers la production.

La PR #3 vers `stabilisation/preproduction` est ouverte et sa CI est verte sur le commit de code `aace77c`. Elle n’a pas été fusionnée; aucun déploiement déclenché par cette PR n’a été exécuté. Les paiements réels restent désactivés.