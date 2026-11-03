# Audit initial GLUCK ONE

**Date : 1 novembre 2026**  
**Périmètre :** copie locale `C:\Gluck_One\GLUCK_ONE`, sources Flutter, FastAPI, React, SQL, documentation et livrables existants.

## Méthode et limites

L'arborescence, configurations, points d'entrée, routes, modèles, schémas, migration SQL, tests, documentation et paquets présents ont été examinés. Les tests présents ont été lus puis exécutés selon les comptes rendus ci-dessous. L'authentification Supabase distante, PostgreSQL distant, les paiements, un appareil Android physique, le trafic de production et les sauvegardes externes ne sont pas configurés et ne sont donc pas validés.

Le dossier ne contient pas de répertoire `.git`; `git status` et `git log` ne peuvent pas décrire l'historique ou les modifications antérieures. Une tentative de lecture de `https://github.com/Gluck-side/GLUCK-ONE` n'a pas obtenu d'identifiants GitHub utilisables. L'existence, la visibilité privée, les branches et les droits du dépôt cible restent inconnus. Aucun push ni PR n'a été réalisé.

## Architecture constatée

| Composant | Emplacement | État observé |
|---|---|---|
| Client mobile et Windows | `gluck_one_app/`, Flutter/Dart, SQLite locale, Supabase Auth et API HTTP configurables par `--dart-define` | Une application déjà développée; logique principalement regroupée dans `lib/main.dart`. |
| Backend | `gluck_one_backend/app/`, FastAPI, SQLAlchemy, PyJWT | API d'activité, abonnements, administration, synchronisation, assistant et YengaPay. |
| Schéma | `database/migrations/0001_initial.sql`, migration Alembic initiale | PostgreSQL avec RLS et politiques pour les lectures personnelles; l'API accède à la base avec un rôle privilégié et doit filtrer par utilisateur. |
| Administration web | `gluck_one_admin/`, React 19, TypeScript, Vite, Supabase JS | Connexion Supabase, dashboard, plans, utilisateurs, paiements, activation manuelle et réinitialisation PIN; actions autorisées de nouveau côté serveur. |
| Livraison | `outputs/` | APK/AAB, dossier Windows portable, bundle admin, base, documentation, ZIP source et archive complète déjà présents. |

## Fonctions classées selon les preuves

| Fonction | Classement | Preuve et limite |
|---|---|---|
| Création locale de produit, vente mono-produit, dépense, résumé quotidien | Fonctionnelle et testée partiellement | Écrans et transactions SQLite présents; tests Flutter portent sur le calcul de total, pas sur des parcours widget complets. |
| Persistance hors ligne | Partiellement fonctionnelle | Base locale et outbox présentes; le redémarrage avec données réelles et les scénarios réseau n'ont pas été exécutés dans cette reprise. |
| Synchronisation | Partiellement fonctionnelle | Client pousse l'outbox; backend expose push et pull. Le client Flutter ne consomme pas le pull et ne présente pas de résolution des conflits. Tests backend d'idempotence et de conflits présents. |
| Produits, stocks, ventes, achats, dépenses et synthèse API | Fonctionnelle et testée | Routes avec filtrage `user_id`; tests couvrent stock, calculs, idempotence et isolation inter-utilisateurs. Pas de test PostgreSQL distant. |
| Ventes à crédit | Partiellement fonctionnelle | Vente avec client, échéance et solde créé; aucune route/UI de règlement ultérieur dans le périmètre actuel. |
| Authentification | Fonctionnelle en test, bloquée en réel | Vérification JWT/JWKS et contrôles locaux testés; URL Supabase et comptes de test absents. Sans variables Flutter, le client ouvre le mode démo local. |
| Abonnements et limites | Fonctionnels côté backend; insuffisamment intégrés au client | Contrôles serveur et routes admin existent; comptes et configuration distante absents. |
| Administration | Fonctionnelle en build; bloquée par configuration humaine | Build TypeScript/Vite testé. La connexion exige un projet Supabase, une session et un profil admin; aucune identité réelle n'a été configurée. |
| Paiement YengaPay | Partiellement fonctionnel | Intentions et webhook signé, montant/devise/référence contrôlés; tests signés/idempotents présents. Aucun compte marchand ou paiement réel testé. |
| Reçu, exports PDF/CSV, règlement de crédit, annulation vente, clients/fournisseurs complets, caisse, restauration intégrée | Non implémentés dans le client actuel | Ne pas les présenter comme disponibles; état détaillé dans `TESTS_ET_LIMITES.md`. |

## Tests et livraisons déjà présents

Le rapport `RAPPORT_TESTS.md` fournit les commandes et résultats précédents : `flutter analyze` propre, 2 tests Flutter, 56 tests backend, build Admin, APK/AAB Android, build Windows et lancement local dans AVD/Windows. Lors de cette reprise, après le verrouillage ciblé du webhook, les 56 tests backend ont été réexécutés : **56 réussis, 0 échec, 1 avertissement de dépréciation Starlette/AnyIO**. Les compilations natives antérieures n'ont pas été répétées, car les sources mobiles/Windows n'ont pas changé.

## Priorités restantes

1. Compléter le parcours de changement obligatoire du PIN temporaire défini par l'admin.
2. Exécuter `pip-audit` et Bandit dans un environnement Python d'audit fonctionnel; l'installation locale de pip-audit a échoué dans l'environnement sandbox.
3. Exécuter les tests de politiques RLS et de concurrence webhook contre un PostgreSQL de test; SQLite ne démontre pas le verrouillage PostgreSQL.
4. Configurer Supabase/PostgreSQL, comptes de test et YengaPay sandbox avant toute validation intégrée. Ne jamais utiliser la production pendant l'inspection.
5. Confirmer l'accès au dépôt privé GitHub avant d'initialiser une histoire locale concurrente, puis publier une branche et ouvrir une PR si l'autorisation existe.
6. Effectuer les parcours manuels décrits dans `GUIDE_PREMIERE_INSPECTION_GLUCk_ONE.md`; les rapports, crédits et synchronisation descendante restent des limites connues.
