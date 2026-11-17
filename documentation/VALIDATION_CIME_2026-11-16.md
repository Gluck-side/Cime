# Validation du candidat CIME — 16 novembre 2026

**Révision contrôlée :** `a732f46c869853dc7838b796252d3ca6deef0ae2`
**Branche :** `feature/cime-commercial-readiness`
**Périmètre de cette note :** contrôles locaux uniquement. Aucun déploiement, changement Supabase, paiement ou accès à la production.

## Vérifié pendant cette reprise

- `git diff --check` passe sur les changements suivis en cours. Les éléments non suivis préexistants (`CLAUDE_CODE_REPRISE_CIME_2026-11-15.md`, `gcm-diagnose.log`, `output/`) ont été préservés.
- La compilation Windows Release locale a produit `CIME.exe`. Le paquet portable de staging est dans `output/cime-commercial-candidate/windows-staging/`; archive ZIP de 19 227 786 octets, SHA-256 `77AAF8B65C97491CF3D737CB95F67C48F9461DE96C8F2ACAAFC140F531AB7768`.
- Le fichier `LISEZ-MOI.txt` du paquet précise qu’il vise uniquement le staging et les données fictives, qu’il est portable et non signé, et qu’il ne s’agit pas d’une mise en production.
- L’application a démarré sur Windows sous le nom CIME. Le mode Démonstration locale indique qu’aucune donnée n’est synchronisée; l’écran Produits montre des exemples fictifs, et l’écran Ventes s’ouvre avec son formulaire de saisie.
- L’écran VIGIE présente correctement un exemple de vente et le calcul proposé (5 sacs × 25 000 F CFA = 125 000 F CFA). Il est explicitement présenté comme un exemple préparé : l’enregistrement et la dictée ne sont pas opérationnels sur cet écran de démonstration. Le bouton d’enregistrement y est désactivé.
- Le menu de l’application présente l’accès aux 34 fiches métier, au contrôle de démonstration des formules et aux réglages de langue et d’affichage.
- Validation déjà exécutée sur ce candidat lors de la reprise précédente : analyse Flutter ciblée sans problème; tests Flutter (89), backend (219), site (9 Python), tests Node (4), tests de maquette Admin (2) et build Admin TypeScript/Vite réussis. Ces suites n’ont pas été relancées, car aucun code suivi n’a changé.

## Android — résultat de la tentative du 16 novembre

- Une première compilation Android isolée a dépassé le contrôle initial de dossier puis a échoué lors de la configuration du projet Gradle `jni`: son répertoire source de plugin, situé dans la cache Pub de l’utilisateur, n’était pas inscriptible pour la JVM.
- Une seconde tentative a copié le projet et ses plugins Android dans un dossier temporaire inscriptible et a lancé `assembleRelease` avec `--split-per-abi`. Après trois minutes sans étape ni APK observable, le processus a été interrompu. Aucun artefact nouveau n’a été livré par cette tentative.
- L’APK universal de démonstration historique demeure `output/prototype/Android_Demo/CIME_Android_Debug.apk` (212 148 298 octets, signature debug, mode local). Il ne s’agit pas d’un Release commercial et il n’a pas été installé sur un téléphone pendant cette reprise.
- Le chemin temporaire et les fichiers de build expérimentaux ne sont pas des sources à réintégrer. Aucun fichier temporaire de la tentative n’a été copié dans le dépôt.

## Limites et suite nécessaire

- Le paquet Windows n’est pas signé et n’a pas d’installateur. Il convient à une démonstration staging locale, pas à une distribution commerciale.
- La démonstration visible de VIGIE n’est pas un parcours de saisie actif; valider séparément le parseur et la confirmation API avec les tests disponibles, puis réaliser une recette authentifiée de staging.
- L’APK inférieur à 100 Mo n’est pas encore produit. Reprendre le build Android dans un environnement Gradle/JDK inscriptible et stable, en conservant le découpage par architecture, puis vérifier signature, manifeste, tailles et installation sur appareil.
- Auth bout en bout, PostgreSQL/RLS, synchronisation multi-appareils, parcours PayDunya/YengaPay Sandbox, contrôles Admin persistés côté serveur, signatures commerciales, sauvegarde/restauration et recette physique restent à valider avant le verdict commercial.
- Supabase Production, le service Render traité comme production, et PayDunya Live n’ont pas été touchés.

## Console Super Administrateur — travail local du 16 novembre

- La console React/Vite reste un projet distinct de l’application Flutter. L’API applique maintenant 16 droits délégués par action; seul le Super Administrateur peut promouvoir ou rétrograder un compte, attribuer ou révoquer ces droits. Chaque modification exige un motif et est inscrite au journal d’audit. Un administrateur ne peut pas modifier les droits du propriétaire ni contourner un droit manquant par l’interface.
- Le droit `users.auth_support` est séparé de la consultation des utilisateurs. La réinitialisation d’accès exige une justification; l’administrateur ne peut pas se réinitialiser lui-même, toucher au Super Administrateur, ni réinitialiser un autre administrateur. Le PIN temporaire n’est pas écrit dans les journaux ou la base locale; son émission reste une action sensible qui nécessite une transmission privée au client.
- La migration `admin_permission_grants` est présente en local dans Alembic et `supabase/migrations`. `alembic heads` retourne un seul chef (`20261116140000_admin_access`). Aucune migration distante n’a été appliquée et aucun déploiement Render n’a été lancé.
- Validation locale : `compileall` passe; deux tests unitaires directs sur attribution/révocation et refus de droits inconnus ont affiché `2 passed`. Le processus pytest n’a pas fermé proprement après ce résultat. `pnpm build` a réussi pendant les itérations; la dernière construction a produit les assets TypeScript/Vite mais le processus n’a pas retourné son code de sortie avant interruption après 30 secondes.
- Les tests HTTP via Starlette `TestClient` restent bloqués lors du démarrage du portail AnyIO : sous Windows/Python 3.14, `asyncio` attend dans `socket.accept()` pendant la création de sa socketpair. La pile situe le blocage dans l’infrastructure locale du test, avant l’exécution de la route. Aucun accès réseau supplémentaire n’a été demandé ou ouvert.
- Render confirme l’existence du service statique `cime-admin-staging` (`https://gluck-one-admin-staging.onrender.com`), avec une liste d’accès réseau `0.0.0.0/0`. Les routes backend refusent les comptes sans rôle administrateur, mais la page de connexion reste joignable publiquement. L’exigence « uniquement chez le Super Administrateur » n’est donc pas entièrement remplie par l’état hébergé. Aucun changement n’a été fait au service; sa mise hors ligne ou son remplacement par un hébergement local est à traiter séparément.

## Paiements clients VIGIE et retours — ajouts locaux

- Une vente peut calculer le prix total depuis le catalogue, enregistrer une première somme reçue et garder un solde; l’API accepte ensuite des versements idempotents. VIGIE peut préparer un versement ultérieur à partir du texte de l’utilisateur, mais l’enregistrement reste soumis à confirmation explicite.
- Les écrans Vente/Achat permettent maintenant de demander un retour ou une annulation. Le backend applique une fenêtre réglable (10 heures par défaut, 1 à 72 heures), exige un motif, remet en stock les articles retournés après une vente, et retire les articles d’un achat seulement si le stock disponible suffit. Les écritures originales restent conservées.
- Le champ de remboursement ne vaut que déclaration du montant réellement remboursé au client ou effectivement reçu du fournisseur; l’application ne déclenche aucun transfert d’argent. Les sommes dues sur une vente annulée ne deviennent pas des encaissements; les remboursements sont déduits des indicateurs de trésorerie au jour où ils sont consignés. Les totaux de ventes et coûts des ventes ignorent les opérations annulées.
- Le délai est modifiable dans la console Super Administrateur avec justification journalisée, sous le nouveau droit `activity_settings.manage`. La migration `20261116160000_operation_cancellations` ajoute les champs d’annulation, le registre de motif/remboursement et la valeur initiale de 10 h. Elle est locale uniquement; aucun changement n’a été appliqué à Supabase.
- Validations locales récentes : compilation Python réussie; suite ciblée backend `60 passed, 3 deselected`; construction Admin TypeScript/Vite réussie; `dart analyze` indique `No issues found`; génération SQL Alembic en mode hors ligne avec dialecte PostgreSQL réussie; `git diff --check` passe avec seulement des avertissements de fins de ligne Windows. Le lancement des tests Flutter a été interrompu après 45 secondes sans sortie (verrou SDK); le fichier de verrouillage n’a pas été modifié. Les tests HTTP Starlette gardent le blocage Python 3.14 déjà décrit.
- À valider avant usage réel : cohérence de l’évaluation du coût moyen après retour d’achat, affichage/gestion des remboursements différés, vérifications API bout en bout, tests Flutter, migration en staging et essai sur appareil. Les migrations, Render, la production et les paiements live n’ont pas été touchés.
