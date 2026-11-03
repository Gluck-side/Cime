# Rapport de tests et compilations — GLUCK ONE

## Reprise et finalisation du 1 novembre 2026

### Environnement

- Flutter 3.47.9; Dart 3.13.7.
- Android SDK 36; Java OpenJDK 25.0.4.
- Visual Studio Community 2026 18.11.3 et Windows SDK 10.0.26100.
- AVD `Medium_Phone_API_37.0` démarré; aucun téléphone Android physique détecté.
- Chrome absent; cela ne bloque ni Android ni Windows natif.

### Résultats vérifiés

| Composant | Commande/contrôle | Résultat |
|---|---|---|
| Flutter dépendances | `flutter pub get --offline` | Réussi; le lockfile a été actualisé et 3 dépendances ont une version plus récente, incompatible avec les contraintes déclarées. |
| Flutter analyse | `flutter analyze --no-pub` | Réussi : aucune remarque ni erreur après correction des remarques Dart et des usages asynchrones de `BuildContext`. |
| Flutter tests | `flutter test --no-pub` | Réussi : 2 tests de calcul de total, code retour 0. |
| Backend | `pytest -q -p no:cacheprovider` dans `gluck_one_backend` | Réussi : 56 tests, un avertissement de dépréciation Starlette. Les tests incluent maintenant la mise à jour de formule, activation avec audit et lecture de l’historique de paiements admin. |
| Admin web | `pnpm run build` | Réussi : TypeScript sans erreur; Vite a compilé 71 modules et généré `gluck_one_admin/dist`. |
| Paquet source | ZIP contrôlé par lecture de son index | Voir l’archive complète du 1 novembre dans `outputs/`; plateformes Android/Windows, bundle Admin, sources backend/tests, scripts/migrations, guides et sauvegardes inclus; caches exclus. |

### Compilations natives

- Android : `flutter build apk --release --no-pub` réussi (55,2 Mo); `apksigner verify --verbose --print-certs` réussit, signature v2 valide par certificat Android Debug. `flutter build appbundle --release --no-pub` réussi (54,5 Mo); `jarsigner -verify -verbose` réussit, 403 entrées, BundleConfig et Dex présents. SHA-256 : APK `B4BD318681F974C0B5FA86734AF5109E5152854405E444987DD39037B2043A66`; AAB `7D7D5A9630ACA78A4490305B7B4CDC4FE6E07E402A38D747D7AF1AD3748CF1AD`.
- Android SDK : NDK 28.2.13676358 (r28c), plateformes 35/36, Build Tools 36.0.0 et CMake 3.22.1 présents; licences acceptées. Les premières tentatives Gradle ont échoué sur DNS de `storage.googleapis.com`; la dernière a réussi après récupération réseau.
- Android exécution : AVD API 37 démarré; installation ADB réussie; activité `com.gluckone.gluck_one_app/.MainActivity` au premier plan, processus observé, aucun `FATAL EXCEPTION`/`E/flutter` dans le contrôle logcat. Mode démo faute de configuration Supabase.
- Windows : `flutter build windows --release --no-pub` réussi (100,3 s). Dossier portable copié dans `outputs/windows/GLUCK_ONE-Windows-Release` : 16 fichiers, 31 024 888 octets; l’EXE a démarré et répondu lors d’un contrôle de 6 s. Aucun installateur n’est produit.

### Limites de validation

- Les comptes Supabase, secrets YengaPay, URL de service et appareils physiques ne sont pas fournis. L’authentification contre le vrai projet, la base distante et les paiements réels ne sont donc pas validés.
- Le bundle web a été construit sans `.env` réel. Il affiche la configuration requise jusqu’à saisie des variables d’environnement; aucune clé privée n’est incluse.
- L’APK/AAB sont des builds release signés par la clé de débogage Android générée; ne pas publier ainsi. Une clé de publication privée et une configuration de signature sont requises.
- Le client Flutter demeure partiel : ventes mono-produit, pas de paiements ultérieurs de crédit, achats/fournisseurs complets, rapports exportables ni synchronisation descendante. Voir `TESTS_ET_LIMITES.md`.

### Consolidation du 1 novembre 2026

- Correction ciblée du webhook YengaPay : lecture de la ligne `SubscriptionPayment` avec `SELECT ... FOR UPDATE` (`with_for_update`) avant traitement, afin de sérialiser les callbacks répétés sur PostgreSQL. Copie antérieure : `backups/payment_routes.before-webhook-row-lock.py`.
- Vérification après cette modification : `pytest -q -p no:cacheprovider` — **56 passés, 0 échec**, un avertissement Starlette/AnyIO. Le test webhook couvre le doublon séquentiel; aucun serveur PostgreSQL n'étant configuré, le comportement réellement concurrent n'a pas été exercé.
- `pnpm audit --prod` — aucune vulnérabilité connue signalée dans les dépendances Admin de production.
- Gitleaks 8.30.1, scan ciblé des sources/configurations/tests/backups/documentation — 0 détection. Les artefacts binaires et caches générés ont été exclus.
- `pip-audit` n'a pas pu être installé/exécuté localement malgré deux tentatives; Bandit/Semgrep/Trivy et OWASP ZAP n'ont pas été exécutés. Le workflow CI ajouté prévoit Bandit, pip-audit et Gitleaks; il n'a pas été lancé sur GitHub.
- À cette date, les builds natifs n'avaient pas été relancés, car aucun code d'interface n'avait changé. Ils ont depuis été reconstruits le 2 novembre à la suite de l'intégration des icônes officielles; voir ci-dessous.
- Scripts d'inspection : analyse syntaxique PowerShell sans erreur; démarrage réel de l'Admin sur `127.0.0.1:5173` et réponse HTTP 200; un seul processus Admin a été enregistré puis arrêté par le script de stop. Le backend a été ignoré car aucun environnement virtuel/dépendances Python n'est installé dans cette copie. Le port 5173 n'était plus en écoute après l'arrêt.
- Workflow GitHub Actions : `actionlint 1.7.12` valide `.github/workflows/ci.yml` sans diagnostic. Les jobs CI n'ont pas été exécutés sur GitHub puisque le dépôt local/authentification GitHub manque.

### Identité visuelle et nouveaux builds — 2 novembre 2026

- Référence : le logo intégré `gluck_one_app/assets/logo.png` est identique pixel à pixel à `word/media/image1.png` du document de présentation V2 (SHA-256 `9ea97fe7f67c1625cbb1671da41e6b0538e6685a6efc79e0f61d6d4b50699dc2`). Le symbole carré source est `GLUCK_ONE_symbole_fond_blanc.png`. Son fond blanc a été supprimé pour l’emblème d’icône; la forme, les couleurs et le symbole n’ont pas été redessinés.
- `flutter analyze --no-pub` : réussi, « No issues found ». `flutter test --no-pub` : 2 tests passés, code retour 0.
- `flutter build apk --release --no-pub` : réussi, 55,5 Mo. `flutter build appbundle --release --no-pub` : réussi, 54,8 Mo. `flutter build windows --release --no-pub` : réussi. Les trois compilations ont été exécutées après le changement des ressources de plateforme.
- APK : `aapt dump badging` rapporte `com.gluckone.gluck_one_app`, version `0.1.0`, libellé « GLUCK ONE », SDK cible 36. `apksigner verify --verbose` réussit avec une signature v2 et un signataire (clé debug). `adb install -r` renvoie `Success` sur AVD `Medium_Phone_API_37.0`; l’application s’ouvre en mode démo. Dans la fiche Android App info, une capture montre l’emblème officiel et le nom « GLUCK ONE ».
- Limite du contrôle visuel Android : au retour vers le lanceur, l’AVD a présenté « Pixel Launcher isn’t responding ». La fiche App info confirme icône et libellé installés, mais le tiroir d’applications n’est pas déclaré validé. À refaire sur un AVD stable ou un appareil physique.
- Android : manifeste avec icône normale/ronde et adaptive icon foreground/background/monochrome; écran natif de démarrage référence `launch_logo.png`. Windows : `.ico` multi-résolution référencé par le runner et inclus dans l’EXE reconstruit. iOS/macOS : assets catalog remplis et métadonnées d’affichage renseignées, mais pas de Xcode sur cet hôte Windows, donc aucun build ni contrôle sur appareil Apple.
- Artefacts copiés dans `outputs/android/` et `outputs/windows/`; le ZIP portable Windows a été renouvelé. L’archive complète `GLUCK_ONE_full_delivery_2026-11-01.zip` demeure inchangée et protégée; la reprise est livrée dans une archive distincte.
- SHA-256 : APK `ACB66A3E5C54FCA6000AC09D0DA5C1A69A24272F7DDE11B4C8394B97EF42B8FF`; AAB `3E265F1D00252055CD542957A0C156E02928032319083C1A2DA8DACFE5DA5C72`; ZIP Windows `7F230F65DE97D02C7528AA1372E3FEE43501703CBE295111406319689F7F99D6`. Les sommes des livrables consolidés figurent aussi dans `outputs/MANIFEST_SHA256.txt`.
- Backend/Admin : lors de la reprise, le service backend préexistant répond à `/health` avec `{"status":"ok"}` et le serveur Admin répond HTTP 200. `START_GLUCk_ONE_INSPECTION.ps1` a refusé à juste titre de lancer un backend doublon car son état enregistre un backend actif (PID 15656); aucun service existant n'a été arrêté. Aucun nouveau build Admin n'était nécessaire.
- Outils téléchargés temporairement depuis les distributions officielles : Gitleaks 8.30.1 et actionlint 1.7.12; leurs sommes ont été vérifiées avant usage. Les versions et sorties sont consignées dans ce rapport et `RAPPORT_SECURITE.md`; les exécutables et installateurs temporaires ont ensuite été retirés, les petits rapports Gitleaks et fichiers de checksums étant conservés localement hors livraison.

### Audit indépendant et corrections backend — 2 novembre 2026

- Sauvegarde avant modification : `backups/final_audit_20261102/`. Le manifeste contient les SHA-256 des fichiers sauvegardés; les originaux ont été comparés aux sauvegardes avant édition. Aucun archive de livraison préexistante n’a été écrasée.
- `gluck_one_backend`: `pytest -q` — **73 tests réussis, 0 échec, 1 avertissement de dépréciation Starlette/AnyIO, 3,11 s**. Le lancement initial en environnement restreint n’a pas terminé parce que les tests ouvrent un serveur HTTP loopback; le même passage a terminé lorsque l’accès local requis a été autorisé. Tests uniquement locaux/SQLite, aucun service marchand ou Supabase réel.
- Nouveaux cas couverts : quotas de crédits ouverts; accès de confirmation de l’assistant soumis à la formule; association d’un paiement manuel avec l’abonnement, le plan et le nombre de mois; rejet d’un montant YengaPay fractionnaire/invalide; état de paiement conservé en attente lorsque le résultat réseau du fournisseur est inconnu; refus d’une configuration de production qui garderait SQLite et les URL Supabase modèles.
- Flutter : aucune source Flutter n’a changé durant cette phase backend. Analyse, 2 tests Flutter, APK/AAB Android et build Windows release restent ceux exécutés le 2 novembre et détaillés ci-dessus; ils n’ont pas été relancés inutilement.
- Administration web : source frontale inchangée pendant cette phase; build TypeScript/Vite antérieur et réponse HTTP locale 200 consignés ci-dessus. Pas de nouveau service démarré.
- Recontrôle des services à la fin de l’audit : les ports locaux 8000 (`/health`) et 5173 (Admin) ne répondaient plus. Aucun service n’a été démarré; les anciennes réponses HTTP 200 sont des observations du contrôle antérieur, pas l’état courant.
- Comparaison de contenu : voir `COMPARAISON_PRESENTATION_V2_ET_ETAT_REEL.md`. Le DOCX n’a pas été rendu visuellement, faute de LibreOffice/`soffice`; son contenu OOXML et l’image du logo ont été examinés.
- Limites : aucun accès PostgreSQL/Supabase de test, comptes marchands YengaPay sandbox, test réel de restauration, test d’intrusion ou essai de paiement externe. Aucun paiement n’a été exécuté.
