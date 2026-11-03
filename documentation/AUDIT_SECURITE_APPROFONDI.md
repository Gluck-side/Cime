# Audit de sécurité approfondi — GLUCK ONE

**Date : 1 novembre 2026**  
**Nature :** revue défensive locale; aucun paiement réel, test de charge, brute force, scan de service tiers ou déploiement n'a été effectué.

## Outils et portée

- Gitleaks **8.30.1**, binaire Windows téléchargé depuis la release officielle et vérifié avec son fichier SHA-256; scan ciblé des sources, configurations, tests, sauvegardes et documentation : **0 détection**. Les caches, builds et archives binaires générées n'ont pas été scannés comme sources.
- `pnpm audit --prod` : **aucune vulnérabilité connue signalée** par la base consultée au moment de l'exécution.
- Tests API existants via pytest/Starlette TestClient; après la correction du verrou de ligne, **56 tests réussis**.
- Flutter analyze/tests et build Admin précédemment réussis, voir `RAPPORT_TESTS.md`.
- `pip-audit` n'a pas pu être installé/exécuté dans l'environnement local après deux essais; Bandit, Semgrep et Trivy n'étaient pas installés. Le workflow CI ajouté les exécutera pour Python quand il sera publié.

Ce résultat n'est pas un audit de conformité ou une preuve d'absence de vulnérabilité. Aucun PostgreSQL/Supabase connecté ni instance de production n'était disponible. OWASP ZAP n'a pas été utilisé, faute d'instance configurée et de besoin de scanner une app locale déjà couverte par les tests API.

## Constats classés

### Moyen — Le changement de PIN temporaire n'est pas imposé par le client

- **Composant/preuve :** `gluck_one_backend/app/admin.py`, route `/admin/users/{user_id}/reset-pin`: le backend change le secret Supabase et met `Profile.must_change_pin=True`; `gluck_one_app/lib/main.dart` ne traite pas ce drapeau ni n'offre de changement de PIN.
- **Impact :** le détenteur d'un PIN temporaire peut continuer à s'authentifier avec ce PIN; remise manuelle sécurisée difficile à garantir.
- **Correction :** non réalisée; le mécanisme d'auth Supabase doit être conçu pour imposer le changement sans bloquer les comptes existants.
- **Retest :** les tests backend couvrent l'autorisation et l'API admin, pas le parcours client de rotation.

### Moyen — L'API utilise un accès SQL privilégié et s'appuie sur ses filtres de tenant

- **Composant/preuve :** commentaire de `database/migrations/0001_initial.sql`; les routes backend filtrent les entités par `profile.id`; `tests/test_api.py::test_profile_data_is_isolated_by_user` passe.
- **Impact :** une nouvelle route qui omet le filtre peut exposer des données inter-commerçants si le rôle SQL contourne RLS. Les politiques SQL ne compensent pas un accès privilégié sans contexte utilisateur.
- **Correction :** filtres et tests existants conservés; aucune preuve d'une connexion PostgreSQL distante ou du rôle exact n'est disponible.
- **Recommandation :** utiliser un rôle runtime non superuser et sans `BYPASSRLS`, ou propager le contexte JWT de façon vérifiée; ajouter des tests RLS réels.

### Moyen — PIN numérique de six chiffres et limitation d'essais non vérifiée

- **Composant/preuve :** `gluck_one_app/lib/main.dart` valide un PIN de six chiffres et l'utilise comme mot de passe Supabase. Aucun throttling applicatif de connexion n'est présent dans le client.
- **Impact :** espace de recherche limité si des contrôles du fournisseur sont absents ou mal configurés.
- **Correction :** non réalisée; les limites, MFA, règles de mot de passe, récupération et verrouillage Supabase doivent être confirmés sur un projet de test.
- **Retest :** aucun test de brute force n'a été réalisé; l'efficacité des protections du fournisseur est inconnue.

### Faible à moyen — Données métier locales sans chiffrement explicite

- **Composant/preuve :** SQLite dans `getApplicationSupportDirectory()`; schéma local non chiffré; le manifeste Android n'explicite pas `allowBackup` ni une politique de sauvegarde des données.
- **Impact :** exposition possible si un appareil est compromis, sauvegardé ou partagé hors des garanties système habituelles.
- **Correction :** non réalisée, car choix de chiffrement et de sauvegarde affectent la compatibilité et la récupération des données.
- **Recommandation :** définir la politique de sauvegarde et de protection au repos pour les versions Android/Windows avant d'utiliser des données réelles.

### Faible — Pas de limitation générale des requêtes API

- **Composant/preuve :** routes FastAPI sans middleware de rate limiting observé; les limites de taille de lot sont présentes pour la synchronisation.
- **Impact :** abus de ressources ou sollicitation excessive; les protections réseau du futur hébergeur ne sont pas connues.
- **Correction :** non réalisée; choisir un mécanisme adapté au déploiement et aux utilisateurs derrière proxy.
- **Retest :** aucune charge ou brute force exécuté.

### Faible — Course possible sur les notifications YengaPay répétées (correction locale)

- **Composant/preuve :** la route webhook lisait le paiement « pending » puis créait un abonnement avant de marquer le paiement vérifié, sans verrouillage de ligne.
- **Impact :** deux callbacks concurrents pouvaient créer des enregistrements d'abonnement dupliqués, même si le callback séquentiel était idempotent.
- **Correction effectuée :** `SELECT ... FOR UPDATE` (`with_for_update()`) sur la ligne du paiement avant son traitement; sauvegarde antérieure dans `backups/payment_routes.before-webhook-row-lock.py`.
- **Retest :** le test YengaPay existant et la suite backend complète passent (56/56). Le verrou PostgreSQL concurrent n'a pas été testé sans PostgreSQL; SQLite l'ignore.

### Informationnel — Configuration CORS, Supabase et secrets de publication

- **Preuve :** CORS par défaut limité à `localhost:5173` et `127.0.0.1:5173`; `.env.example` contient des valeurs de remplacement; les clés privées ne sont pas intégrées à Flutter ni au bundle Admin analysé.
- **Impact :** l'API ne sera pas joignable depuis le domaine admin réel avant configuration; un mauvais élargissement CORS ou une clé de service côté client serait dangereux.
- **Correction :** aucune clé de service n'a été ajoutée; définir des origines exactes et garder les secrets exclusivement côté serveur.
- **Retest :** un test CORS local existe; le domaine de production n'est pas configuré.

## Contrôles observés comme présents

- JWT : validation de signature avec liste d'algorithmes dérivée de la clé JWKS, vérification `sub`, `exp`, `iss`, `aud`; rôle lu dans la base, pas depuis `user_metadata`. Test existant contre une tentative de rôle admin injecté.
- Autorisation : routes admin protégées côté serveur; test marchand reçoit 403.
- Isolation API : requêtes filtrées par `user_id`; test local inter-utilisateurs réussi.
- Validation : schémas Pydantic bornent tailles, montants, quantités, mois et types d'opérations; SQLAlchemy utilise des paramètres.
- Paiement : secret HMAC, comparaison constante, identifiant fournisseur, référence, montant et devise vérifiés; tests de signature et callback répété.
- Base : RLS activée et forcée, politiques d'accès propres par utilisateur et droits directs restreints dans le script SQL. Non appliqué ni vérifié sur Supabase réel.
- Admin web : session Supabase, requêtes Bearer vers l'API, actions critiques revalidées côté serveur; aucun `dangerouslySetInnerHTML` ou rendu HTML brut observé dans le composant examiné.

## Actions recommandées avant les données réelles

1. Imposer le changement du PIN temporaire et revoir la politique PIN/MFA/rate limit Supabase.
2. Exécuter les contrôles CI (Bandit, pip-audit, Gitleaks, pnpm audit) sur le dépôt publié et corriger les alertes réelles.
3. Tester les politiques RLS avec deux comptes et le rôle SQL de production; exécuter une répétition concurrente du même webhook sur PostgreSQL de test.
4. Décider du chiffrement local, de l'exclusion/inclusion des sauvegardes Android et de la protection des données Windows.
5. Configurer TLS, CORS exact, limitation API, observabilité et sauvegardes restaurables sur l'hébergeur.
