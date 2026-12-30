# Audit final — Administration CIME

**Date : 2 novembre 2026**  
**Périmètre :** interface React/Vite existante, routes FastAPI d’administration, modèles et tests associés. Les vérifications ont été faites sur code et environnement local. Aucun compte Supabase/YengaPay réel ni service de production n’était disponible. Aucun paiement n’a été créé.

## Conclusion

L’administration est désormais un centre de supervision **partiel et connecté aux routes backend locales** : état de santé API/base, inventaire de configuration, tests de connexion sans paiement, abonnements, formules, utilisateurs, paiements et journal d’audit. Elle ne peut pas être considérée comme un centre de production complet. Les intégrations ne sont pas configurées dans l’environnement local et les services de notification, support, annonces, gestion des secrets, restauration et journalisation des erreurs ne sont pas implémentés.

**Statut de production : NON VALIDÉ.** Le backend local utilise `APP_ENV=development`; l’URL Supabase est un placeholder et les identifiants YengaPay sont absents. Les ports backend/Admin n’étaient pas en écoute lors du contrôle préalable. Aucun accès distant n’a été tenté.

## Fonctions existantes — audit avant changement

| Fonction | Statut initial | Preuve dans le projet |
|---|---|---|
| Connexion d’administration | PARTIEL | Connexion e-mail/mot de passe via Supabase JS et jeton Bearer transmis à FastAPI. |
| Contrôle des rôles | VALIDÉ dans le backend local | `require_admin` relit le profil serveur et autorise les rôles `admin` et `super_admin`; les utilisateurs ordinaires sont refusés. Le rôle JWT/user metadata n’attribue pas le rôle du profil. |
| Distinction propriétaire/admin | NON VALIDÉ | Modèle `Role` contient `admin` et `super_admin`, mais aucune différence de permission et aucun rôle `owner` explicite. Aucun compte propriétaire n’est identifié par le dépôt. |
| Formules et limites | PARTIEL | Lecture/mise à jour API avec écriture dans `admin_audit_log`; édition déjà présente dans l’interface. |
| Utilisateurs et réinitialisation PIN | PARTIEL | Liste limitée aux 100 derniers comptes par défaut; réinitialisation Supabase dépend d’une clé privilégiée serveur et retourne un PIN temporaire unique. Le parcours de changement obligatoire du PIN n’est pas imposé par Flutter. |
| Abonnements et paiements | PARTIEL | Paiements listés; activation manuelle contrôlée par tarif, référence unique et justification. L’enregistrement manuel ne prouve pas à lui seul que le paiement externe a été reçu. |
| Journal d’audit | PARTIEL | Les mutations sensibles existantes écrivent des lignes `AdminAuditLog`; l’interface n’en permettait pas la lecture. |
| Santé des services | NON IMPLÉMENTÉE | L’endpoint `/health` public indiquait seulement que le processus répondait; il ne vérifiait pas la base. |
| Intégrations, sauvegardes, notifications, support | NON IMPLÉMENTÉS dans l’Admin | Pas de route de configuration/test, de fournisseur de notifications/support, ni de fonction de restauration. |

## Fonctions corrigées ou ajoutées

### Backend

- `GET /api/v1/admin/health` vérifie réellement la base par `SELECT 1` et retourne l’état de cette requête, la version et l’horodatage. Le test passe sur la base SQLite isolée des tests; aucune base de production n’a été interrogée.
- `GET /api/v1/admin/integrations` indique uniquement la présence/validité de configuration côté serveur et les services non intégrés. Il ne renvoie aucune valeur de clé ou de secret.
- `POST /api/v1/admin/integrations/supabase/check` appelle le endpoint public JWKS HTTPS et vérifie le statut HTTP et la forme JSON. Cette vérification ne prouve ni l’accès à Postgres, ni l’authentification d’un utilisateur, ni les politiques RLS. Le point JWKS Supabase publie les clés publiques de validation de jetons, selon la [documentation Supabase](https://supabase.com/docs/guides/auth/jwts).
- `POST /api/v1/admin/integrations/yengapay/check` utilise une requête GET de lecture du projet, exige HTTPS et un hôte officiel sandbox/production, masque les corps d’erreur, ne retourne pas la clé et ne crée aucun PaymentIntent. Le chemin correspond à l’API de lecture du projet décrite dans la [documentation YengaPay](https://docs.yengapay.com/en/docs/api-reference/).
- `GET /api/v1/admin/subscriptions` expose les abonnements enregistrés et leurs dates/statuts aux seuls rôles admin serveur.
- `GET /api/v1/admin/audit-log` expose les 100 dernières actions persistées, à accès admin uniquement.

### Interface

- Navigation étendue : Vue générale, Intégrations, Abonnements, Formules, Utilisateurs, Paiements et Journal admin.
- Vue générale avec disponibilité API/base et compteurs du backend.
- Cartes d’intégrations distinguant configuration présente, configuration absente, résultat vérifié et service non implémenté. La date de test de connexion est conservée uniquement dans l’état de la page ouverte; aucun historique de tests n’est prétendu.
- Tests de connexion exécutables à la demande, erreurs explicites et état de chargement.
- Liste d’abonnements avec action de renouvellement manuel; formulaire de confirmation qui rappelle formule, durée, montant minimum et référence.
- Consultation du journal d’administration; confirmation avant réinitialisation PIN et modification de formule.
- Indication de l’expiration du jeton, repli vers reconnexion lors d’un 401, et refus de l’interface si le backend retourne 403.
- Mise en page responsive pour ordinateur/mobile, réutilisant la charte vert profond/vert de CIME. Le symbole officiel existant `gluck_one_app/assets/brand_symbol.png` est repris à l’identique dans `gluck_one_admin/public/brand_symbol.png` (empreinte SHA-256 identique); il n’a pas été redessiné.

## Sécurité et authentification

| Contrôle | Statut | Résultat et limite |
|---|---|---|
| Permissions côté serveur | VALIDÉ sur tests locaux | Chaque nouvelle route est dépendante de `AdminProfile`; les tests vérifient le refus du rôle merchant. Les contrôles sont effectués sur la ligne `profiles`, pas sur `user_metadata`. |
| Auto-attribution de privilège depuis le client | VALIDÉ par conception du code existant | L’Admin n’a pas de route de modification de rôle; les rôles sont lus depuis le profil backend. Pas d’interface pour attribuer un rôle. |
| Propriétaire et hiérarchie d’administration | NON VALIDÉ | Il n’y a pas de rôle propriétaire distinct et `admin`/`super_admin` partagent les mêmes droits. Ne pas attribuer un rôle propriétaire sans décision et bootstrap vérifiable du détenteur. |
| Secrets dans le frontend | VALIDÉ pour les fichiers contrôlés | Les nouvelles réponses backend ne contiennent aucune clé. `.env.example` est présent; aucun fichier `.env` Admin n’était présent au contrôle ciblé. Des marqueurs génériques de la bibliothèque Supabase figurent dans le bundle, sans valeur de secret fournie par le dépôt. |
| Gestion des secrets | PARTIEL | Le backend lit les secrets depuis ses variables d’environnement. Aucun gestionnaire de secrets n’est intégré/configuré par ce dépôt; aucune saisie de secret dans l’Admin n’a été ajoutée. Le déploiement doit injecter les secrets depuis le coffre du fournisseur. |
| Connexion Supabase | PARTIEL | Vérification JWKS publique seulement; URL locale modèle, pas de projet réel testé. |
| Connexion YengaPay | NON VALIDÉ sur un compte réel | Les routes et erreurs sont testées avec réponses HTTP simulées. Aucune clé marchand n’est disponible; aucune requête externe ni aucun paiement n’a eu lieu. |
| Sessions | PARTIEL | Supabase JS gère le renouvellement du jeton; l’interface montre l’échéance et revient à la connexion sur 401. Révocation immédiate, MFA, sessions actives et révocation globale n’ont pas de panneau dans l’Admin et doivent être testées/configurées dans Supabase. |
| Journal d’audit | PARTIEL | Lecture ajoutée. Les mutations qui l’écrivent sont conservées; les lectures de données, tentatives de connexion, vérifications d’intégration et erreurs serveur ne disposent pas d’un journal complet. |
| Sauvegarde/restauration | NON VALIDÉ | Aucun fournisseur, job, politique ou exercice de restauration connecté au backend. L’interface signale cette absence sans proposer une action factice. |

## Intégrations et état réel de configuration

| Intégration | État observé localement | Ce que la page peut vérifier | Action encore nécessaire |
|---|---|---|---|
| Backend CIME | Code local présent; aucun serveur en écoute lors du contrôle préalable | Après démarrage du service, réponse de l’API Admin et requête DB `SELECT 1` | Déployer/configurer l’instance; refaire le test sur l’environnement cible. |
| Base de données | SQLite configurée pour le contexte local; l’API test s’exécute sur SQLite isolée | Requête `SELECT 1` de l’instance qui traite la requête | Configurer PostgreSQL/Supabase préproduction et valider migrations, rôles et isolation. |
| Supabase Auth | **NON CONFIGURÉ localement** : URL modèle; aucune disponibilité distante mesurée | GET JWKS public après configuration d’une URL réelle | Projet Supabase, auth, URL/issuer, politiques de session et tests deux comptes. |
| YengaPay | **NON CONFIGURÉ localement** : URL sandbox par défaut; clé, group ID, project ID et secret webhook absents | GET documenté de lecture du projet, sans paiement, lorsque des identifiants côté serveur existent | Compte sandbox, clés déposées dans un coffre d’hébergement, puis vérification réelle par un administrateur autorisé. |
| Notifications | NON INTÉGRÉ | Aucun test disponible | Choisir puis configurer un fournisseur et ses règles de consentement/fréquence. |
| Support et annonces | NON INTÉGRÉS | Aucun ticket ou canal connecté | Définir le workflow et le service cible avant développement. |
| Sauvegardes | NON CONFIGURÉES | Aucun test disponible | Configurer sauvegardes et tester une restauration réelle côté infrastructure. |

## Tests et preuves

- `gluck_one_backend`: `python -m pytest -q -p no:cacheprovider` — **81 tests réussis, 0 échec, 1 avertissement de dépréciation Starlette/AnyIO**.
- Les tests ajoutés couvrent : refus d’accès utilisateur ordinaire, santé API/SQLite de test, inventaire sans secret, consultation abonnements/journal, réponse JWKS simulée, réponse YengaPay simulée sans création de paiement, erreurs fournisseur masquées et refus d’hôte YengaPay non HTTPS/non officiel.
- `gluck_one_admin`: `tsc --noEmit` puis `vite build` — 71 modules transformés, build Vite terminé. Aucun compte réel n’a permis un essai navigateur authentifié.
- Aucun paiement réel, test sandbox externe, serveur de production, restauration, migration distante, test RLS, audit de session Supabase ou test d’intrusion n’a été exécuté.

## Fonctions encore manquantes ou partielles

- Rôle propriétaire distinct, gestion documentée de la hiérarchie admin et révocation/MFA des sessions.
- Modification sûre des paramètres serveur au travers d’un gestionnaire de secrets — ne pas ajouter de champs de secret au frontend.
- Vérification RLS et PostgreSQL réelles; la santé DB ne fait qu’un `SELECT 1`.
- Historique persistant des vérifications d’intégration et audit exhaustif des consultations/opérations de connexion.
- Collecte de journaux d’erreurs centralisée, alertes, demandes d’assistance et annonces.
- Gestion de sauvegarde, restauration et preuve de restauration.
- Gestion complète des abonnements (suspension/annulation) et rapprochement des paiements. L’activation manuelle est une écriture administrative et requiert une preuve de paiement externe.
- Pagination/recherche avancée, filtres de période, export d’audit et états de chargement/erreur par panneau plus fins.
- Session MFA/révocation et contrôle du changement PIN obligatoire après réinitialisation.

## Interventions humaines nécessaires

1. **Propriétaire du service :** confirmer l’identité du propriétaire légal et désigner les comptes `super_admin` initiaux par une procédure contrôlée. Ne communiquer aucun mot de passe ou secret à l’équipe technique.
2. **Supabase :** créer/configurer l’environnement de préproduction; saisir les clés uniquement dans le gestionnaire de secrets de l’hébergement; vérifier Auth, RLS, révocation/MFA et accès inter-comptes avec deux comptes de test.
3. **YengaPay :** obtenir les identifiants sandbox et autorisation de test; les injecter côté serveur; exécuter le test GET affiché dans l’Admin. Les paiements sandbox doivent ensuite être testés selon la procédure approuvée, sans paiement réel.
4. **Hébergement :** choisir/configurer coffre de secrets, PostgreSQL, domaine HTTPS, CORS, journaux, alertes, sauvegarde et restauration. Aucun hébergeur n’est configuré par cette mission.
5. **Produit :** choisir les prestataires et responsables pour notifications, support et annonces avant de demander leur intégration.

## Sauvegarde des fichiers

Avant modification, les fichiers concernés ont été copiés dans `backups/admin_center_20261102/`; leurs sommes SHA-256 sont dans `MANIFEST_BEFORE_ADMIN_CHANGES.csv`. Aucune base de données utilisateur, configuration existante, clé secrète ni archive de livraison n’a été modifiée.

## Mise à jour — centre Super Administrateur paiements — 3 novembre 2026

Le panneau ajoute une vue PayDunya Sandbox réelle (prestataire sélectionné, activation des nouvelles demandes, présence booléenne des credentials, état non vérifié, méthodes non confirmées) et une action activable uniquement par `super_admin`. Le changement est persisté côté backend, audité et bloque toute nouvelle facture PayDunya lorsqu’il est désactivé. Aucune clé n’est envoyée au frontend; aucun test réseau ou paiement Sandbox n’est simulé.

Validations locales de ce lot : backend complet **147 passés**; Admin `pnpm run build` réussi. La migration est ajoutée localement à Alembic et Supabase, mais n’est pas appliquée au staging. L’application distante a été refusée par l’auto-review, qui demande une confirmation directe pour cette application DDL précise; aucune autre voie n’a été utilisée. Le compte rendu détaillé est dans `CENTRE_SUPER_ADMIN_PAIEMENTS_2026-11-03.md`.

## Publication du thème sombre — 2026-12-30

Le service Render `cime-admin-staging` (branche `codex/cime-commercial-reconcile-seq`) a déployé le commit `6bfedb99968c6cf83e6fa58166e3ba3ecf3d8b47`; le déploiement `dep-dcqhl5g8v5cc7399d2c0` est `live`. La vérification HTTP depuis le terminal n’a pas pu résoudre le domaine; l’état `live` est confirmé par Render, mais le rendu visuel n’a pas été contrôlé ici.
