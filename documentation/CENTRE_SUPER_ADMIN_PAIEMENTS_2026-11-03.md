# Centre Super Administrateur — paiements et réglages opérationnels

Mise à jour : 3 novembre 2026
Branche : `stabilisation/preproduction`
Commit de base : `278f5b00fe63c704a35b4cedd7b02915eb1999f7`

## Fonctionnalités déjà présentes

La console existante permet de consulter les comptes, espaces, abonnements, paiements, formules, fonctionnalités, quotas, état DB/backend, intégrations et journal d’audit. Le contact WhatsApp est modifiable par Super Administrateur, stocké côté backend et journalisé. Les routes API contrôlent le rôle serveur.

## Modification réalisée dans ce lot

Ajout d’un panneau **Prestataire de paiement** et d’un réglage persistant pour activer ou suspendre PayDunya lors de la création de nouvelles demandes de paiement.

- Le backend accepte uniquement le prestataire intégré `paydunya` ; son environnement reste Sandbox et la devise attendue reste XOF.
- L’API de consultation renvoie des booléens de configuration, sans révéler de clé ou de valeur secrète.
- Seul `super_admin` peut modifier l’interrupteur. L’action est confirmée dans l’interface, exécutée côté serveur et inscrite dans `admin_audit_log` avec l’ancienne et la nouvelle valeur.
- Le backend refuse la réactivation tant que les trois credentials Sandbox ne sont pas présents et que le mode `test`/devise `XOF` ne sont pas valides; la console désactive aussi le bouton dans ce cas.
- La désactivation bloque les nouvelles factures avant tout appel à PayDunya. Les paiements déjà enregistrés, notifications et références historiques ne sont pas désactivés ni supprimés.
- YengaPay reste uniquement historique; aucune route de nouveau paiement YengaPay n’est activée.
- La configuration des clés reste hors de la console, dans l’environnement sécurisé du backend.

## Limites affichées sans simulation

L’écran distingue la présence des identifiants de la connexion réelle. Aucun ping fournisseur neutre n’est disponible dans l’intégration actuelle; la console n’affiche donc pas « connecté » et n’enregistre pas de date de vérification fictive. Les moyens réellement disponibles dépendent du compte marchand et restent **non vérifiés** tant qu’un test de checkout réel Sandbox n’a pas été effectué. Aucun paiement réel n’a été créé.

Les notifications, annonces, collecte centralisée des erreurs, sauvegardes/restauration et alertes restent non intégrées; l’interface conserve leur statut réel au lieu de présenter des interrupteurs simulés.

## Stockage et migrations

Nouveau modèle `payment_provider_settings` à ligne unique, inaccessible aux rôles client via RLS, et accessible au backend. Une ligne initiale conserve le comportement existant (PayDunya activé par défaut) jusqu’à ce que le Super Administrateur choisisse de le suspendre. Les secrets ne sont pas stockés dans cette table.

Migrations locales ajoutées :

- `gluck_one_backend/alembic/versions/20261106100000_payment_provider_controls.py`
- `supabase/migrations/20261106100000_payment_provider_admin_controls.sql`

**Aucune migration distante n’a été appliquée.** Le projet `GLUCK-ONE` (ref `ajdjswrdgcorthyedljo`) est confirmé comme staging dans la mission jointe et les contrôles en lecture seule ont trouvé 0 migration, 0 table publique, 0 utilisateur Auth et aucun objet Storage. Malgré cela, l’auto-review a rejeté l’application de la migration DDL, estimant qu’une confirmation directe pour cette opération distante précise manque. Aucun contournement n’a été tenté. Les migrations restent à appliquer après résolution de ce blocage d’autorisation.

## Vérifications de code

- Backend ciblé : **24 tests passés** (`test_admin.py`, `test_paydunya.py`), incluant le refus de réactivation sans credentials.
- Backend complet : **147 tests passés** après la dernière modification.
- Frontend Admin : `pnpm run build` réussi (`tsc --noEmit`, Vite 71 modules).
- Chaîne Alembic : une seule tête `20261106_payment_provider`.
- Génération SQL Alembic offline avec dialecte PostgreSQL : réussie. Aucun serveur PostgreSQL n’a été contacté par cette commande.
- Tests d’API exécutés au moyen de TestClient local après autorisation réseau loopback; aucun paiement externe n’a été déclenché.
- `git diff --check` réussi; avertissements de normalisation LF/CRLF uniquement.

Ces tests ne prouvent pas encore l’application des migrations PostgreSQL/Supabase, l’authentification réelle Supabase, RLS en hébergement, ni la disponibilité du compte marchand PayDunya.

## Intervention restante

Autoriser explicitement l’application des migrations versionnées sur le projet staging `ajdjswrdgcorthyedljo` (schéma vide constaté), incluant l’initialisation GLUCK ONE et la migration de révocation EXECUTE de `rls_auto_enable()`. Après autorisation, vérifier les migrations, advisories, politiques RLS et tests Auth/isolation. Aucun changement de production n’est requis ni autorisé.
