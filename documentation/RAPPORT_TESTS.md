# Rapport de tests et compilations — Cime

**État vérifié le 12 novembre 2026.** Pour les conclusions et les blocages de mise en marché, consulter [l’état de préparation commerciale](ETAT_COMMERCIALISATION_2026-11-11.md). Les sections datées plus bas conservent les campagnes antérieures.

## Validation locale actuelle

- Backend : **205 tests passés** avec SQLite local. Admin : `pnpm run build` réussi, TypeScript sans erreur.
- Flutter : **82 tests passés avec code de sortie 0**; `flutter analyze --no-pub` — **No issues found**.
- Android : APK Release séparés configurés pour staging (ARM64 25 135 170 octets, ARMv7 23 285 344, x86-64 26 684 799) et AAB (69 497 669 octets), reconstruits depuis le code local courant. `minSdk 24`, `targetSdk 36`, ABI ARMv7/ARM64/x86-64; segments ELF de l’AAB alignés 16 Ko. APK/AAB non signés. AVD Android API 37 x86-64 installé et lancé; écran de connexion contrôlé à 411 dp et 360 dp sans débordement Flutter ni exception fatale. Aucun téléphone physique ni appareil API 24 n’a été testé.
- Windows : build Release courant avec configuration staging réussi. L’EXE et les DLL sont non signés; aucun installateur ni test sur PC physique.
- Sécurité locale : Bandit sans constat moyen/élevé; `pip-audit` prod/dev et `pnpm audit --prod` sans vulnérabilité connue. Gitleaks 8.30.1, binaire officiel vérifié par checksum : **0 finding** dans les 327 fichiers suivis/non ignorés et **0 finding** dans l’historique Git local. Recherche ciblée : aucun usage de clé privilégiée dans le code Flutter/Admin; seuls les modèles `.env.example` sont suivis par Git. Aucun nouveau run CI GitHub ne valide encore le worktree local.
- Supabase : les 16 migrations déjà présentes au staging incluent les quatre migrations précédemment autorisées (association/tontine, marketplace, index FK et livraison). Le dry-run du 12 novembre ne proposait qu’une nouvelle migration, `20261112100000_editable_legal_documents.sql`; après autorisation explicite, elle a été appliquée et vérifiée dans le ledger. RLS/FORCE RLS restent actifs et aucun privilège de lecture n’est accordé à `anon`/`authenticated`. Aucune migration supplémentaire n’a été exécutée lors de cette intervention.
- Render : la reprise a réveillé le service staging Free puis vérifié dans le navigateur local `/ready` → HTTP 200 `{"status":"ready","database":"reachable"}` et `/health` → HTTP 200 `{"status":"ok"}`. Cela valide la version déjà déployée et sa connexion DB, pas le worktree courant. La requête PowerShell directe échoue en résolution DNS dans cet environnement. Le Blueprint local a été durci vers `/ready` et PayDunya Live=false, sans synchronisation Render.
- Auth, paiements et distribution : SMTP/WhatsApp, récupération réelle, checkout/webhooks PayDunya/YengaPay Sandbox, restauration sur base hébergée, synchronisation connectée multi-appareils et essais physiques restent à réaliser. Le code local restaure par synchronisation paginée les produits, ventes, achats, dépenses et conflits sur un appareil neuf, avec rétention selon la formule; les fiches sectorielles sont récupérées en ligne. Aucun paiement Live ni changement de production.
- Localisation partielle : six langues sont disponibles, mais certaines pages juridiques, le contenu PDF, des descriptions backend, courriels et notifications restent en français; la préférence ne suit pas encore le compte sur un nouveau téléphone.

## Vérification staging du 11 novembre

- `GET /health` : HTTP 200, `status: ok`. `GET /ready` : HTTP 200, PostgreSQL joignable.
- Render indique l’API et l’Admin staging `live` sur `fc0b1c543f5e1824f9d804ca730dc4aa33a6f13a`. Les changements locaux du HEAD `ac46740`, notamment l’inscription par e-mail et le callback Auth Windows, ne sont pas encore déployés.
- Les advisories Supabase staging n’ont pas de finding santé. Huit avis INFO « RLS sans policy » correspondent à des tables non exposées aux rôles `anon`/`authenticated`. La connexion en lecture seule par l’URI pooler locale staging a été établie comme `postgres`, `rolsuper=false`, `rolbypassrls=true`; le rôle réellement chargé dans Render reste non visible et `/ready` ne vérifie que la connectivité. Quinze index apparaissent inutilisés sur la base de staging peu sollicitée.
- La lecture des journaux Render a échoué côté Loki (HTTP 503); aucun constat d’absence d’erreur ne peut être tiré des logs.
- Aucun changement de production ni paiement réel.

## Relevé détaillé au 10 novembre 2026 (historique)

| Composant | Résultat actuel |
|---|---|
| Flutter | Flutter 3.47.9 / Dart 3.13.7; le lockfile résolu avec `flutter pub upgrade` et vérifié par `flutter pub get --enforce-lockfile`; **17 dépendances mises à jour dans les contraintes existantes**, sans modification des contraintes du `pubspec.yaml`. `flutter analyze` : **aucun problème**; dernière suite `flutter test --no-pub` : **68 tests passés**, incluant OTP WhatsApp, nouveau mot de passe, cache/synchronisation, affichage, marché, PDF, saisie vocale confirmée et Livraison Basique. |
| Affichage | Réglage disponible depuis la connexion et le menu principal : Système, Clair ou Sombre. Le choix est enregistré dans le dossier d’assistance de l’application; tests couvrant rechargement, valeur invalide, écran de réglage et changement effectif du thème à la racine. |
| Rapport PDF détaillé | Tests de rapport/stockage réussis; aperçu PDF rendu en A4 puis inspecté visuellement : accents, totaux, tableaux et pagination lisibles sans chevauchement ni coupe. Le rapport couvre synthèse, lignes de vente et dépenses par période. |
| Backend | Python local **3.14.10**; suite complète : **205 tests passés** sur les sources courantes, incluant limites de formules, permissions, création Livraison Basique, contrôle de schéma `/ready`, récupération paginée et configuration PayDunya Live simulée. Les confirmations PayDunya avec un champ `mode` absent en Live ou différent de l’environnement configuré sont rejetées. Un ancien réglage Sandbox audité ne permet plus l’activation Live : un événement Super Admin d’activation en environnement Live est requis. `pip check` : aucun conflit. Bandit **1.9.4** `-q -ll -r app` : **0 constat**. Les fichiers `requirements.lock` (**42 paquets**) et `requirements-dev.lock` (**73 paquets**) sont épinglés avec empreintes SHA-256, résolus universellement pour Python 3.14; installation hachée en environnement isolé et `pip-audit` des deux verrous : aucune vulnérabilité connue. Après reset administrateur, `CurrentProfile` bloque toutes les routes privées jusqu’au changement du mot de passe. Le travail reste local et aucun run CI ne couvre le HEAD courant. Pas d’essai marchand ni PostgreSQL hébergé. |
| Marché et saisie vocale | API et écran Flutter de marché ajoutés; annuaire sur consentement et conversations internes. Les écritures de conversation revérifient l’adhésion et les permissions sous verrou juste avant contact/envoi; un test simule la révocation après le chargement du contexte et confirme le refus. Contraintes des modèles, Alembic et SQL Supabase alignées; index ajoutés pour toutes les clés étrangères marketplace. Les 4 tests ciblés marketplace et les **202 tests backend** passent. La dictée avec confirmation et le statut d’abonnement `voice_input` sont couverts; les minutes historiques ne sont pas mesurées ni présentées comme quota. Migration Alembic exécutée en isolation sur SQLite de test (4 tables et 12 index); aucun PostgreSQL local n’est disponible pour valider le SQL Supabase. Aucune migration marketplace appliquée à distance. |
| Outils sectoriels Flutter/API | L’écran schema-driven propose les catalogues et CRUD de fiches par espace; les tests couvrent filtre/création, résumé des cotisations par source, modes de tontine, formules égales/pondérées/personnalisées, arrondis et restrictions Basic. La livraison est désormais un type d’espace Basique avec client, téléphone, adresses, frais et suivi manuel du statut. Ces fiches restent en ligne, hors SQLite/outbox. |
| Admin web | `pnpm run build` : **réussi après mise à jour de l’écran PayDunya**, `tsc --noEmit`, Vite 7.3.7, 71 modules. `pnpm audit --prod` relancé le 10 novembre : **aucune vulnérabilité connue**. L’éditeur Super Admin n’expose plus les minutes vocales comme plafond; le droit de dictée reste modifiable. Aucun compte connecté réel testé. |
| Android | `minSdk 24` (Android 7.0), `targetSdk 36`; le dernier APK Release (**68 448 341 octets**) et l’AAB (**66 240 820 octets**) contiennent `armeabi-v7a`, `arm64-v8a` et `x86_64`. L’alignement 16 Ko de l’APK, les bibliothèques ELF et la configuration de l’AAB ont été contrôlés. APK/AAB non signés et compilés sans configuration de service staging; aucun téléphone physique ni AVD API 24 testé, aucun parcours connecté. |
| Windows | `flutter build windows --release --no-pub` **réussi** dans une copie de validation assemblée depuis les sources courantes; le bundle portable complet (EXE, runtime Flutter, DLL des plugins dont PDFium et SQLite, données Flutter) a été copié dans le dossier `build` ignoré du checkout. Correction CMake : programme, DLL et données s’installent à côté de l’EXE plutôt que sous `Program Files`, donc sans droits administrateur. L’EXE fait 121 856 octets et `Get-AuthenticodeSignature` indique `NotSigned`; aucun installateur, signature de distribution ou essai sur appareil Windows physique. |
| Paiements | Forfait annuel à 10 mois vérifié dans Flutter/backend. Le code local prend en charge les endpoints PayDunya Sandbox et Live; Live reste désactivé par défaut et exige production, `PAYDUNYA_LIVE_ENABLED=true`, trois clés, devise XOF, IPN HTTPS et un événement d’audit Super Admin fait en mode Live. Un ancien réglage Sandbox n’est pas réutilisé. Les endpoints Live et la grille annuelle sont testés avec des réponses simulées; aucun compte fournisseur, paiement Sandbox réel ou paiement réel n’a été testé. Aucun secret ou réglage Render n’a été modifié. |
| Saisie vocale et plans | Dictée locale + parseur déterministe disponibles; catalogue d’abonnement corrigé pour annoncer cette fonction comme disponible. La V2 propose 10/60/160/300 minutes vocales mensuelles, mais la grille de formules du 6 novembre n’en reprend pas; `voice_minutes` n’est ni mesuré ni appliqué et reste masqué aux abonnés. Les références doivent être arbitrées avant de vendre ce quota. |
| Supabase staging | Relevé en lecture seule du 10 novembre via MCP : `GLUCK-ONE-STAGING` (`sytvjinzmrjrrmztufsd`) `ACTIVE_HEALTHY`, PostgreSQL 17.11, 12 migrations; production (`ajdjswrdgcorthyedljo`) est distincte. RLS forcé et SELECT refusé à `anon`/`authenticated` sur quatre tables serveur; 35 avis d’index FK sont couverts par 31 index dans la migration locale. Le fichier `.env.local` fourni a été trouvé et sa variable détectée sans afficher la valeur. La CLI officielle 3.1.0 a explicitement ciblé le staging en `db push --dry-run`, puis rejeté le format du jeton avant de produire le plan. Aucun dry-run complet, alignement du ledger, réparation, DDL ou migration distante n’a eu lieu. Le seul service Render est classé Production; aucune modification ni déploiement n’a été fait. |
| Association / tontine | Implémentée et vérifiée localement; migration `20261107120000` non appliquée. Le domaine exige Basique ou supérieur, utilise le CRUD sécurisé par workspace et n’effectue aucun transfert d’argent. Réconcilier le ledger staging avant d’appliquer le nouveau type d’espace et la contrainte de domaine. |
| Render | Un seul service `GLUCK-ONE`, environnement Production, Free en Oregon, branche `stabilisation/preproduction`, auto-déploiement activé et health check absent. L’utilisateur confirme que `DATABASE_URL` vise Supabase staging; par consigne, le service reste traité comme production et n’a pas été modifié. Le dernier déploiement observé est le commit `d21bc679d22a6139816c8ad5bdee56c77158377e`; le journal de build montre des roues `cp314`. Python 3.14.10 est maintenant aligné dans le dépôt/CI mais pas déployé. |
| Production/staging | Aucun changement Render, migration distante ou test d’écriture Production n’a été fait pendant cette revalidation. Ne pas pousser vers la branche surveillée avant d’avoir une cible Render staging indépendante et confirmé l’URL de base. |
| Blueprint Render staging | `render.staging.yaml` prépare un nouveau service Frankfurt, plan Free, auto-déploiement désactivé, secrets demandés hors du dépôt et aucun script de migration. Aucun service n’a été créé ni déployé. La validation officielle `render blueprints validate` n’a pas été exécutée : Render CLI et accès API Render absents de cette session; le fichier est donc préparé, mais pas encore validé par Render. Référence : [specification Blueprint](https://render.com/docs/blueprint-spec). |
| CI et scan de secrets | La CI écoute les PR vers `stabilisation/**` et compile Android/Windows. Le backend installe maintenant `requirements-dev.lock` avec vérification des hashes et audite les deux verrous; les jobs Flutter, Android et Windows utilisent `flutter pub get --enforce-lockfile`; les paquets restent non signés et stockés 14 jours. Gitleaks **8.30.1** : l’archive Windows officielle a été vérifiée par SHA-256; scan Git de l’historique accessible au checkout et scan des sources/fichiers de travail (1,91 Mo) : **0 détection**. Bandit, `pip-audit` des deux verrous et `pnpm audit --prod` sont propres. Aucun run CI GitHub ne couvre encore les changements locaux/non poussés. |
| Récupération de compte | Réinitialisation e-mail, OTP WhatsApp via Supabase Auth sur numéro déjà vérifié, changement/vérification du numéro et mise à jour du mot de passe sont présents dans Flutter. Le code OTP conduit à un formulaire obligatoire de nouveau mot de passe. L’envoi réel dépend du SMTP, de la redirection Auth et d’un fournisseur Twilio/Twilio Verify avec expéditeur WhatsApp activé; aucun parcours fournisseur n’a été exercé. Le code et l’écran sont couverts localement; staging et second téléphone restent à valider. |
| PIN temporaire Admin | Le champ `must_change_pin` du profil déclenche maintenant une obligation de changement à la connexion; l’API refuse les routes métier tant que le nouveau mot de passe n’a pas été défini par l’endpoint sécurisé Supabase Admin. Le client se déconnecte ensuite pour une reconnexion avec le nouveau mot de passe. Tests locaux Flutter/backend; staging non déployé. |

Les validations ci-dessus portent sur le checkout local. Elles ne constituent pas un run CI sur le HEAD local, une installation sur téléphone physique, un test de bout en bout connecté, ni une autorisation de publier. Le checkout comporte de nombreux changements locaux préexistants; ils n’ont pas été isolés dans un commit publiable. Le seul service Render observé est en environnement Production avec auto-déploiement activé, donc aucun push n’a été fait.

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
- APK : `aapt dump badging` rapporte `com.gluckone.gluck_one_app`, version `0.1.0`, libellé « Cime », SDK cible 36. `apksigner verify --verbose` réussit avec une signature v2 et un signataire (clé debug). `adb install -r` renvoie `Success` sur AVD `Medium_Phone_API_37.0`; l’application s’ouvre en mode démo. Dans la fiche Android App info, une capture montre l’emblème officiel et le nom « Cime ».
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


### Premier jalon de synchronisation et achats — 3 novembre 2026 (état avant pagination)

- FastAPI /api/v1/sync/pull renvoie maintenant les champs produits complets, l’état archivé, les données d’en-tête et les lignes des ventes et achats, ainsi que catégorie/note pour les dépenses. Les requêtes restent strictement filtrées sur le profil authentifié. Un chevauchement d’une seconde évite de rater une mise à jour produit à précision SQLite; les consommateurs doivent appliquer les résultats par ID pour rendre les répétitions idempotentes.
- Flutter appelle maintenant push jusqu’à vider les lots de 100 opérations, puis pull; le curseur est stocké dans la SQLite propre à chaque compte. Produits, ventes/lignes, achats/lignes, dépenses et conflits sont appliqués dans une transaction et par upsert. Les opérations ayant le même horodatage sont poussées dans leur ordre d’insertion.
- Migration SQLite v1 vers v2 additive : champs SKU/catégorie/archivage, tables d’achats, lignes d’achat, état de synchronisation et conflits. Aucun fichier de base existant n’a été effacé. Un test crée une base v1 et vérifie que le produit et son stock sont conservés après ouverture v2.
- Nouveau parcours Flutter d’achat mono-produit : fournisseur facultatif, quantité fractionnée, coût unitaire, paiement initial, réception de stock, moyenne pondérée du coût, historique local et événement outbox. Les paiements invalides annulent la transaction locale. L’achat est envoyé via le type purchase.create déjà accepté par l’API.
- Backend : pytest complet — **96 réussis, 0 échec, 1 avertissement de dépréciation Starlette/AnyIO, 2,32 s**. Les tests ciblés du pull couvrent les champs complets, l’idempotence des achats, l’égalité de curseur et la séparation entre deux profils.
- Flutter : flutter analyze --no-pub — **No issues found**; flutter test --no-pub — **7 tests réussis**.
- Android : flutter build apk --debug --no-pub — **réussi**, APK 164 922 682 octets, environ 278,9 s.
- Windows : flutter build windows --debug --no-pub — **réussi**, EXE Debug produit, 15,0 s lors du dernier build final.
- Limites non levées : le pull est limité à 500 lignes par type sans pagination/troncature déclarée; pas de tombstones ni d’interface de conflits; pas de séquence serveur pour opérations créées hors ligne puis reçues tardivement; aucun test PostgreSQL/Supabase ni RLS inter-entreprises; le parcours d’achat reste mono-produit et sans paiement ultérieur fournisseur. Aucun déploiement/migration distante, paiement réel, push Git ou test sur appareil physique n’a été fait pendant cette phase.

### Pagination descendante et opérations hors ligne tardives — 3 novembre 2026

- Backend FastAPI : `pytest -q` — **98 tests passés, 0 échec, 1 avertissement Starlette/AnyIO**. Le test de pull vérifie la pagination sur une deuxième page sous le même instantané; un autre confirme la réception d’une vente dont la date métier précède le curseur mais dont l’horodatage serveur est récent.
- Flutter : `flutter test --no-pub` — **8 tests passés**; `flutter analyze --no-pub` — **No issues found**. Le test de transport simule deux pages et vérifie que Flutter conserve le même instantané et ne valide le curseur qu’après la dernière page.
- Migrations : ajout local d’une migration Alembic et d’une migration Supabase pour `created_at` serveur sur ventes, achats et dépenses, ainsi que les index de pagination. Aucune migration n’a été appliquée.
- Contrôle Alembic `upgrade head --sql` en dialecte PostgreSQL : **réussi**, SQL généré (11 769 octets) avec URL factice et sans ouvrir de connexion. La migration initiale appelle maintenant `op.execute`, ce qui permet aussi le mode offline. Aucune migration n’a été appliquée; la connexion et l’application sur PostgreSQL réel restent non vérifiées.
- Android : `flutter build apk --debug --no-pub` — réussi en **36,4 s**, APK **164 922 682 octets**. Windows : `flutter build windows --debug --no-pub` — réussi en **19,9 s**, EXE **1 306 624 octets**. Ces builds ne constituent pas une validation de distribution signée ni un test sur appareil.
- Aucun accès Supabase distant, migration distante, paiement ou test multi-appareils n’a été réalisé. Le commit code `4b92f7c` et le commit documentation `fdf9d8a` ont été publiés; la relecture `git ls-remote` a confirmé que `origin/main` était égal au HEAD local. GitHub CLI est absent, aucun résultat CI de ces commits n’est donc vérifié.

### Catalogue dynamique et tarifs d’abonnement — 3 novembre 2026

- Backend FastAPI : `pytest -q` — **101 passés, 0 échec**, un avertissement de dépréciation Starlette/AnyIO. Les nouveaux tests couvrent création d’offre personnalisée, visibilité publique, archivage conservant les droits actifs, devis gelé malgré une hausse ultérieure du prix, formule annuelle, promotion, quotas illimités et refus des routes de création/modification par un utilisateur ordinaire.
- Flutter : `flutter analyze` — **No issues found**; `flutter test` — **12 passés**, comprenant les tests de calcul existants, 4 cas tarifaires et les tests de synchronisation/achats.
- Admin : `pnpm build` — **réussi**, TypeScript sans erreur et Vite 71 modules.
- Android : `flutter build apk --debug --no-pub` — **réussi**, APK de validation créé sous `gluck_one_app/build/app/outputs/flutter-apk/app-debug.apk` (164 922 682 octets).
- Windows : `flutter build windows --debug --no-pub` — **réussi**, `gluck_one_app/build/windows/x64/runner/Debug/gluck_one_app.exe` (1 306 624 octets). Ces builds sont Debug; ils ne sont ni signés pour distribution ni testés sur appareil physique.
- Alembic : une tête de migration; `upgrade head --sql` a généré le SQL de 13 572 octets sur dialecte PostgreSQL avec URL factice en mode offline. Le premier essai utilisant le dialecte SQLite configuré a échoué sur `NotImplementedError` des contraintes CHECK; aucun schéma ni fichier de base n’a été modifié. L’essai PostgreSQL de génération statique a réussi sans connexion.
- Migration Supabase locale : `20261103092901_dynamic_subscription_catalog.sql`; elle reste non appliquée. Aucun serveur PostgreSQL/Supabase n’a été contacté.
- Intégrité : aucune donnée de production, configuration secrète ou ressource distante n’a été modifiée; aucun paiement, push Git ou déploiement n’a été effectué durant ce lot.

### Validation approfondie du lot d’abonnements — 3 novembre 2026

- Backend : `python -m pytest -q` — **107 passés, 0 échec**, un avertissement existant de dépréciation Starlette/AnyIO (8,97 s). Les tests ciblés abonnements/admin/YengaPay/assistant/API — **89 passés, 0 échec**.
- Traçabilité des échecs pendant cette validation : le premier rejeu Alembic sur PGlite a révélé successivement un littéral JSON mal compilé puis un identifiant de révision trop long; ces deux défauts ont été corrigés et le rejeu complet final a réussi. Le premier lancement du nouveau test d'archivage échouait parce que son scénario ne créait pas de ligne persistée pour le plan par défaut; le scénario a été corrigé et la suite ciblée a ensuite passé 89/89. Aucun échec n'a été supprimé ou masqué.
- Ajouts de couverture : contrat actif conservant ses droits après édition et archivage; devis en attente conservant son ancien montant/droit; quota 0 illimité et quota fini bloquant après la limite; début de promotion inclus et fin exclue; état archivé incohérent refusé; payload client falsifiant un droit sans effet; blocage du changement de formule active via YengaPay sans appel au fournisseur.
- Défauts corrigés pendant la validation : échappement des booléens JSON dans la migration Alembic initiale (le `:` était lu comme marqueur de paramètre SQL); ID de migration dynamique ramené sous la limite de 32 caractères; refus des offres incohérentes archivées/actives; verrouillage des profils/formules/devis et refus du contournement d'achat YengaPay pendant un abonnement actif.
- Alembic : génération `upgrade head --sql` en dialecte PostgreSQL puis rejeu intégral sur PGlite 0.5.14, PostgreSQL 18.6 WASM en mémoire; head `20261103_sub_catalog`, insertion de données fictives, vérification des defaults rétrocompatibles et rejet des contraintes de période annuelle/prix promotionnel. Pas de vraie instance PostgreSQL 17, serveur multi-connexion ou exécution online.
- Supabase : rejeu des migrations locales sur la même base WASM isolée, avec lignes fictives; anciennes valeurs rétrocompatibles et CHECK invalides vérifiés. Aucune base distante n'a été contactée.
- Flutter : `flutter test` — **12 réussis**; test tarifaire ciblé — **4 réussis**; analyse Dart ciblée — aucun problème. `flutter analyze` global a dépassé l'attente et a été interrompu sans résultat exploitable; aucune réussite globale n'est revendiquée.
- Admin : `pnpm build` — réussi (`tsc --noEmit` et Vite, 71 modules).
- Concurrence : le code applique des verrous PostgreSQL `FOR UPDATE` avec ordre cohérent Profil → Formule → devis. SQLite ne les exerce pas comme PostgreSQL et PGlite n'offre qu'une connexion; le test multi-connexion simultané reste à faire sur PostgreSQL de préproduction.
- Aucun paiement réel/sandbox, accès distant, migration distante, push, commit ou publication n'a été réalisé.

### Contrôles préproduction complémentaires — 3 novembre 2026

- GitHub Actions : dernière exécution consignée dans le rapport antérieur `41598989079` (`df0d3ba`), échec au pas `pip-audit`. Le journal du job `125792974004` n'a pas été lisible (HTTP 403). Le 403 concernait l'accès au log; il ne permet pas d'inférer la cause de l'échec audit. Pas de nouvelle lecture des Actions possible dans cette session (`gh` absent, GCM sans identifiant utilisable, aucun outil Actions du connecteur accessible). Aucune version de dépendance n'a été modifiée à l'aveugle.
- Permissions CI relues dans `.github/workflows/ci.yml` : permission globale `contents: read`, pas de secret déclaré; actions référencées par tags majeurs. Le scan Gitleaks antérieur n'a pas été relancé.
- RLS multi-entreprises : harness jetable sous `C:\Users\emman\Documents\Codex\tmp\gluck_one_rls_validation\rls-isolation.mjs`; PGlite 0.5.14/PostgreSQL 18.6 WASM, rejeu des 5 migrations et **8 assertions réussies**. Couvre absence de grants anon/authenticated, isolation de deux workspaces personnels, membre viewer autorisé en lecture d'un workspace partagé, refus d'écriture et d'insertion inter-workspace, et permission limitée cashier. Shim `auth.uid()` local; ce résultat n'est pas un test du service Supabase hébergé/PostgreSQL 17.
- YengaPay : après ajout des formats conformes à la documentation webhook, `pytest tests/test_yengapay.py -q -p no:cacheprovider` — **23 réussis, 0 échec**, 1 avertissement Starlette/AnyIO. Les nouveaux cas vérifient HMAC basé sur `JSON.stringify` avec body whitespace, `paymentStatus=DONE`, `paymentIntentId`, montant net distinct du brut, répétition idempotente, brut incorrect, mauvaise référence, mauvais intent et mauvaise devise. Tous les appels sont synthétiques; aucun réseau fournisseur/paiement n'a été utilisé.
- ADB : commande absente de cette session et chemins usuels absents; aucun test Android interactif nouveau. Les tests/builds Android antérieurs ne sont pas répétés.
- Sauvegarde avant correction YengaPay (hors dépôt) : `C:\Users\emman\Documents\Codex\tmp\gluck_one_yengapay_preprod_backup_20261103\manifest.json`, avec SHA-256 des trois fichiers source sauvegardés.

### Multi-entreprises, permissions et préproduction locale — 3 novembre 2026

- Backend ciblé — `pytest -q tests/test_workspaces.py tests/test_api.py tests/test_sync.py tests/test_assistant.py tests/test_admin.py tests/test_subscriptions.py` : **89 passés, 0 échec, 1 avertissement Starlette/AnyIO**. Vérifications nouvelles : création/énumération workspace, données partagées par adhérent actif, refus non-membre/suspendu/retiré, séparation entre deux workspaces du même propriétaire, accès vendeur aux ventes, pull sans prix de revient, catégories de pull limitées par rôle, sync workspace, demande/approbation manuelle d’abonnement rattachée au workspace, refus de modification par viewer. Les fichiers YengaPay et ses 23 tests n’ont pas été repris.
- Flutter — `flutter analyze --no-pub` : **No issues found** après les changements d’écran; `flutter test --no-pub test/sync_store_test.dart` : **6 passés**. Un premier analyseur a signalé une erreur de parenthèse puis un callback manquant; les deux ont été corrigés avant le résultat final.
- Alembic — `alembic upgrade head --sql` avec URL factice PostgreSQL : **génération offline réussie jusqu’à `20261103_workspaces`**, aucune connexion ni modification de base. L’essai précédent avec URL SQLite a échoué sur les contraintes CHECK ALTER d’une révision existante; il n’est pas compté comme validation PostgreSQL.
- Alembic/PGlite — rejeu en mémoire isolée jusqu’à la nouvelle révision, insertion fictive d’un profil et produit avant celle-ci, puis vérification du workspace personnel, de l’adhésion owner `admin`, des paramètres XOF et de la tête `20261103_workspaces` : **réussi** (PGlite/PostgreSQL 18.6 WASM, pas PostgreSQL 17 hébergé).
- Migration Supabase idempotence — essai PGlite delta isolé : cinq index dont l’unicité personnelle; doublon d’opération dans le même workspace refusé, UUID identique permis dans un workspace distinct : **réussi**.
- Rôles spécialisés — essai PGlite delta : anciens rôles préservés, `seller`/`stock_manager` autorisés et permissions minimales insérées : **réussi**. Pas de vérification RLS hébergée.
- GitHub : aucun nouveau run CI; la cause historique `pip-audit` reste inconnue, les logs distants ayant renvoyé HTTP 403. `gh` n’est pas présent. Essai temporaire avec `pip-audit` 2.10.1 hors dépôt : la commande normale sur `requirements.txt` à plages de versions n’a pas rendu de résultat après attente prolongée et a été interrompue; le mode `--disable-pip --no-deps` refuse ces exigences non épinglées (ce n’est pas la commande CI). Aucun scan complet n’est revendiqué, aucun avis de vulnérabilité n’a été confirmé, aucune dépendance n’a été changée. Les répertoires temporaires créés ont été supprimés. Le workflow conserve `contents: read`; aucun secret ni nouveau droit n’a été ajouté.
- Supabase : aucune migration, permission, variable ou donnée distante modifiée. Le projet de préproduction, les vérifications de sauvegarde/restauration et le test multi-connexion PostgreSQL 17 restent à réaliser.
- Sauvegarde ciblée avant retouche des fichiers backend et Flutter : `C:\Users\emman\Documents\Codex\GLUCK_ONE_pre_workspace_20261103\` (copies et manifeste SHA-256). Aucun commit/push n’a été effectué.

### Validation finale des invitations, sièges et builds — 3 novembre 2026

Ces résultats remplacent les totaux antérieurs lorsqu’ils sont différents.

- Backend complet : `.venv\Scripts\python.exe -m compileall -q app alembic\versions tests` — **réussi**; `.venv\Scripts\python.exe -m pytest -q` — **129 passed, 0 failed**, 1 avertissement de dépréciation Starlette/AnyIO.
- Flutter : `flutter analyze --no-pub` — **No issues found**; `flutter test --no-pub` — **12 tests passed**, couvrant calcul financier, prix d’abonnement et synchronisation locale.
- Flutter analyse : l’essai initial a révélé un contrôle nullable incorrect dans la confirmation « quitter l’entreprise » ainsi que des remarques de style; correction effectuée dans `gluck_one_app/lib/main.dart`, puis l’analyse complète est passée sans issue.
- Android : `flutter build apk --debug --no-pub` — **réussi**. APK `gluck_one_app/build/app/outputs/flutter-apk/app-debug.apk`, **185 592 368 octets** (environ 177 MiB), SHA-256 `F90FAD4A5B24E857636C2961B0573D2C97AAFBACD4C23D5CA34C8859E6A18FEC`.
- Windows : `flutter build windows --debug --no-pub` — **réussi**. `gluck_one_app/build/windows/x64/runner/Debug/gluck_one_app.exe`, **1 306 624 octets** (environ 1,25 MiB), SHA-256 `70DC7EA50033FA7921261B18416C78246CBD9B673814D0A86C1851EA64F8A0F3`.
- Administration : `pnpm run build` — **réussi** (`tsc --noEmit`, Vite 71 modules; JavaScript bundle 476,27 kB / gzip 136,81 kB). `pnpm audit --prod` antérieur : aucun avis connu signalé.
- Invitations et quotas : tests backend dans `tests/test_workspaces.py` sont inclus dans les 129 succès. Couverture de création/code, règles de rôle, acceptation/refus et quotas configurés/non configurés; quota absent bloque en sécurité. Le propriétaire n’a fixé ni le nombre de sièges par formule ni l’inclusion du propriétaire, donc aucun quota métier n’est activable.
- Concurrence : endpoints sérialisent les mutations via verrou workspace `SELECT ... FOR UPDATE` et l’index unique empêche les invitations en attente en double. Les tests SQLite ne démontrent pas de course concurrente PostgreSQL; test à deux sessions sur PostgreSQL 17 staging reste obligatoire.
- Migrations : génération offline Alembic PostgreSQL réussie et les migrations locales ont été rejouées sur PGlite/PostgreSQL 18.6 WASM en mémoire avec données fictives. La migration SQL d’invitations/quota a passé ses assertions de colonnes, backfill `target_key`, statut et unicité des invitations en attente. **Aucun PostgreSQL 17/Supabase staging réel, aucune connexion multi-client, sauvegarde/restauration ni migration distante n’a été testé.**
- GitHub : pas d’exécution CI sur le code actuel. `git ls-remote` échoue à démarrer Git Credential Manager dans cet environnement (erreur d’accès au shell `NtCreateDirectoryObject`); l’ancien log pip-audit reste inaccessible (HTTP 403), sa cause n’est pas confirmée. Aucun commit ni push réalisé.
- Limites de livraison : builds Debug uniquement, non signés pour distribution. Pas de test interactif sur téléphone Android réel. Le code d’invitation est un message contenant un code copiable; aucun SMS/e-mail ou lien profond n’est créé.
- Limite UI Admin : le tableau web supervise les workspaces/sièges, mais les opérations d’invitation, de modification/révocation des membres sont disponibles seulement dans Flutter/API.
- Taille Debug : APK 185 592 368 octets (~177 MiB), trop volumineux pour distribution; EXE 1 306 624 octets. Une mesure Release avec AOT, split par ABI, options de réduction et inventaire des assets est requise après les validations de staging; aucune option n’a été appliquée dans cette mission.
- Arbre Git : branche `main`, `origin/main` était alignée au début de cette mission; plusieurs fichiers préexistants sont toujours modifiés/non suivis. `git diff --check` n’a relevé aucune erreur de whitespace. Aucun commit/push de ces changements.

## Résultats complémentaires — assistance, quotas et paiements — 3 novembre 2026

- Backend, suite complète via `gluck_one_backend/.venv`: **133 passed, 0 failed**, 1 avertissement existant Starlette/AnyIO (22,71 s). Comprend les tests assistance, rôle Super Admin, audit des quotas, plafonds 2/5/10 et blocage d’invitation après baisse de quota.
- Administration React/Vite : `pnpm build` — **succès**, TypeScript (`tsc --noEmit`) sans erreur; bundle dans `gluck_one_admin/dist`.
- Flutter : `flutter test --no-pub` — **15 tests passés** (arithmétique financière, tarification, message WhatsApp, synchronisation/SQLite). Le premier essai n’a pas pu utiliser le dossier temporaire Windows sandbox; le second a utilisé `gluck_one_app/codex_test_tmp` et a réussi. Aucun paramètre global Flutter n’a été modifié.
- Flutter analyze : la commande a retourné un statut non nul avec des informations de style dans `lib/main.dart` et un import relatif de test; l’import a ensuite été corrigé vers `package:`. Les informations restantes observées concernent des `if` sans accolades dans le gros fichier principal; elles n’ont pas été réécrites en masse. Une nouvelle analyse après ce correctif n’a pas rendu de résultat dans le temps disponible et a été interrompue; l’analyse finale n’est donc pas validée.
- Supabase migrations : **9 migrations** rejouées sur PGlite PostgreSQL 18.6 WASM; assertions RLS antérieures **8/8 PASS**. Rejeu complémentaire : Basic=2, Standard=5, Complet=10, propriétaire inclus, et `platform_settings` inaccessible à `anon`/`authenticated` mais lisible par `service_role` — **PASS**. Ce n’est pas un projet Supabase hébergé ni PostgreSQL 17.
- Alembic : génération PostgreSQL offline a d’abord révélé un rendu JSON statique impossible dans la migration quotas. Migration corrigée en SQL constant typé `::json`; `DATABASE_URL=postgresql+psycopg://offline:offline@localhost/gluck_one_staging python -m alembic upgrade head --sql` a généré le SQL complet jusqu’à `20261105_platform_support`. Mode `--sql` uniquement, sans connexion.
- Passerelles : audit code et recherche officielle consignés dans `documentation/ANALYSE_PASSERELLES_PAIEMENT_GLUCK_ONE_2026-11-03.md`. Aucun appel API fournisseur, test sandbox, paiement, remboursement ou webhook externe.
- Windows : build Debug de cette version avec assistance — **réussi**. EXE `gluck_one_app/build/windows/x64/runner/Debug/gluck_one_app.exe`, 1 306 624 octets, SHA-256 `70DC7EA50033FA7921261B18416C78246CBD9B673814D0A86C1851EA64F8A0F3`.
- Android : **non validé pour le code courant**. Java Android Studio a été utilisé après l’absence de `JAVA_HOME`; Gradle a échoué dans l’exécution sandboxée à résoudre `dev.flutter.flutter-plugin-loader` car le chemin SDK Flutter déclaré a été considéré non accessible en écriture. Une tentative avec accès élevé n’a pas produit de résultat avant interruption. L’APK actuellement présent n’est pas attribuable à ce build.
- Aucun push, workflow GitHub, migration Supabase distante ou changement de production n’a été effectué.
- L’accès Git au worktree a échoué au contrôle final (`git ...` a répondu « not a work tree »/refus d’accès); `git ls-remote --heads origin` échoue au lancement de Git Credential Manager (`NtCreateDirectoryObject`, code Windows `0xC0000022`). `gh` et Supabase CLI sont absents. Les états distants GitHub/Supabase restent non vérifiés.

## Stabilisation locale et publication contrôlée — 3 novembre 2026

### État Git vérifié

- Branche locale : `stabilisation/preproduction` (créée pour isoler le lot).
- HEAD : `e114ee8cf241ab4c16c44ee3d8d20c6528055e74`; aucun commit n'a été créé.
- Remote configuré : `origin` vers le dépôt privé `Gluck-side/GLUCK-ONE`. `git ls-remote --heads origin refs/heads/main` a confirmé le hash distant `e114ee8cf241ab4c16c44ee3d8d20c6528055e74`, identique au HEAD local.
- Les modifications existantes restent non commitées. Aucun fichier n'a été supprimé; `gluck_one_app/codex_test_tmp` reste présent et exclu de toute publication proposée.

### Résultats de validation de cette reprise

- Backend : `python -m compileall` puis `pytest -q` — **133 réussis, 0 échec**, 1 avertissement Starlette/AnyIO.
- Flutter : `flutter test --no-pub` — **15 réussis, 0 échec**.
- Flutter analyse complète : terminée en 88,4 s mais avec code de sortie 1 et **33 diagnostics de niveau info**, tous `curly_braces_in_flow_control_structures` dans `lib/main.dart`; aucun diagnostic error/warning affiché. Donc l'analyse n'est pas propre et n'est pas déclarée validée.
- Android : `flutter build apk --debug` — **réussi** après 263,6 s. APK : `gluck_one_app/build/app/outputs/flutter-apk/app-debug.apk`, 185 539 621 octets, horodatage UTC 2026-11-03 14:59:45, SHA-256 `7330C7231D8A3C5678349FB73EF51FB1F3DDFEC8832E16F77EA7380BD9F29A3A`. `aapt dump badging` confirme `com.gluckone.gluck_one_app`, version `0.1.0`, libellé `Cime`, target SDK 36. C'est un build Debug, pas une preuve de publication/signature Release.
- Appareil Android : `adb devices -l` ne détecte aucun appareil ni émulateur; installation et parcours sur appareil non exécutés.
- Admin web : `pnpm build` — compilation TypeScript et build Vite réussis, 71 modules.
- Windows Debug : l'exécutable généré lors de la validation précédente reste identifié par SHA-256 `70DC7EA50033FA7921261B18416C78246CBD9B673814D0A86C1851EA64F8A0F3`; aucun nouveau build Windows n'a été nécessaire dans cette reprise.
- Migrations : seuls les rejeux locaux isolés déjà documentés (PGlite/WASM et génération Alembic PostgreSQL offline) sont attestés. Aucune migration distante ni test réel PostgreSQL 17/RLS n'a été effectué.
- Sécurité : le scan local conservateur des fichiers modifiés/nouveaux n'a pas trouvé de motif de secret; Gitleaks est absent et ce scan n'est pas un remplacement d'un scan d'historique. Le fichier `.env` est ignoré par Git et n'a pas été lu ni imprimé.
- Paiements : aucun paiement réel ou Sandbox n'a été effectué. Les risques déjà documentés restent ouverts : l'intention YengaPay actuelle n'est pas rattachée au workspace et le webhook n'effectue pas de rapprochement serveur indépendant auprès du fournisseur avant activation.

### Utilité de `codex_test_tmp`

Ce répertoire contient principalement un cache/distribution Gradle 9.3.1 et des artefacts temporaires d'essais Alembic (environ 2,21 Gio, près de 18 889 fichiers au dernier inventaire). Il n'est pas nécessaire au code source ni à l'APK livré et ne doit pas être publié. Il est conservé : aucune suppression n'a été faite ni autorisée dans cette mission.

### Décision de préproduction

**NON PRÊT.** Le build Android Debug et les tests locaux réussissent, mais l'analyse Flutter rend 33 informations et sort avec le code 1; aucun appareil, staging Supabase/PostgreSQL 17, contrôle réel RLS, test GitHub Actions sur le commit final ni parcours E2E de paiement ne sont disponibles. Les parcours d'authentification réelle, multi-appareils/synchronisation et WhatsApp nécessitent encore une validation d'intégration.

## Résultats de la reprise PayDunya — 3 novembre 2026

- Backend sur les versions après correction des dépendances : `python -m pytest -q -p no:cacheprovider` — **145 réussis, 0 échec**. Aucun avertissement de compatibilité TestClient après installation de `httpx2`.
- Dépendances : `pip check` — **aucune dépendance cassée**. `pip-audit --local --progress-spinner off` — **aucune vulnérabilité connue** après passage à Starlette 1.10.0 et pytest 9.2.0. Avertissement non bloquant : le cache global pip-audit de Windows est inaccessible, le scan s'est achevé. La commande exacte CI `pip-audit -r ../requirements.txt` est restée sans résultat pendant plus d'une minute et a été interrompue; le manifeste n'est donc pas déclaré validé par ce contrôle local.
- Bandit : `bandit -q -ll -r app` exécuté; aucun finding affiché (l'état de sortie doit être confirmé dans le compte rendu final après collecte de la commande).
- Flutter : `flutter analyze --no-pub` — **aucun problème détecté**; `flutter test --no-pub` — **15 réussis**.
- Android : build Debug local réussi; APK fraîchement généré, taille 185 545 220 octets, SHA-256 `D897DB51E2C6BEB31CAB62820BDE44EF9B6CD7A6E1822EE95092B4B0A8E0E056`. Package `com.gluckone.gluck_one_app`, version `0.1.0`, target SDK 36. Aucun appareil/émulateur connecté; installation manuelle non vérifiée.
- Windows : build Debug local réussi; SHA-256 de l'exécutable `70DC7EA50033FA7921261B18416C78246CBD9B673814D0A86C1851EA64F8A0F3`. Le binaire est un build de validation, pas un installateur signé.
- Administration : `pnpm run build` réussi (TypeScript/Vite, 71 modules); `pnpm audit --prod` ne signale aucune vulnérabilité connue.
- PayDunya : tests HTTP et webhook sont synthétiques. Aucun appel externe au Sandbox ni paiement Sandbox n'a été fait, les credentials serveur ne sont pas configurés ici. Aucun paiement réel.
- Supabase : tests de migrations locales antérieurement documentés; aucune migration sur un projet distant. PostgreSQL 17, Auth, RLS, concurrence et restauration sur staging restent non testés.
- GitHub Actions : workflow modifié pour inclure `stabilisation/**`; aucun run réel sur le commit final n'est attesté avant publication.

### Triage du contrôle Gitleaks distant — 3 novembre 2026

- Le run Actions sur `d0074b2` a échoué sur le job Gitleaks; les jobs Python, Flutter et Admin ont réussi. Le journal a signalé un finding mais ne donnait pas son chemin.
- Reproduction avec le binaire officiel Gitleaks 8.30.1 dont le SHA-256 correspond au digest de l'asset GitHub : l'archive source propre a relevé deux faux positifs sur les noms de variables vides des fichiers `.env.example` et un token de fixture dans `test_paydunya.py`. Les valeurs n'ont pas été affichées. Les exemples utilisent maintenant des placeholders `replace_with_...` et la fixture utilise un sentinelle court.
- Après ces changements, même scanner sur la même archive source : **aucune fuite détectée**, code de sortie 0. Le workflow CI a été amélioré pour n'afficher que chemin, ligne, règle et commit; `--redact=100` garde les valeurs masquées. Les nouvelles corrections attendent une exécution GitHub Actions sur leur commit.

## Mise à jour des preuves CI — 3 novembre 2026

Sur le commit distant `6ab7fd27e0af233ce27039f46c3f1bdeee0d94f4`, les runs GitHub Actions [#8](https://github.com/Gluck-side/GLUCK-ONE/actions/runs/41690402085) et [#9](https://github.com/Gluck-side/GLUCK-ONE/actions/runs/41690410678) sont terminés avec succès. Jobs confirmés : tests/audit Python, analyse et tests Flutter, scan Gitleaks, build et audit des dépendances Admin. Les passages antérieurs indiquant que ces contrôles distants étaient en attente sont remplacés par cette preuve pour ce commit.

Aucun test Supabase staging, aucun paiement PayDunya Sandbox et aucun test E2E sur appareil ne sont inclus dans ces runs. Ces validations restent ouvertes.


## Reprise de validation préproduction — 3 novembre 2026

Checkout `43052703247c5f1717d8e9423e50789860a3ec8e` : backend **145 passed**; Flutter analyse **No issues found**, tests **15 passed**; Admin build réussi; Android Debug compilé (185 545 220 octets, SHA-256 `D897DB51E2C6BEB31CAB62820BDE44EF9B6CD7A6E1822EE95092B4B0A8E0E056`); Windows Debug code 0, EXE inchangé. Actions #13 sur le HEAD : quatre jobs verts.

Aucun test Auth/RLS/isolation réel, backup/restore Supabase, appel PayDunya Sandbox ni E2E appareil. Après ajout du modèle d'environnement, `tests/test_paydunya.py` : **10 passed**. Les tests PayDunya restent simulés, sans requête au fournisseur.

## Smoke test Android — 3 novembre 2026

ADB a détecté un AVD API 37. Installation de l’APK Debug réussie; processus Cime actif, activité au premier plan et aucun FATAL EXCEPTION dans AndroidRuntime. L’émulateur a été arrêté en conservant ses données. Aucun parcours E2E Auth/workspace/abonnement/paiement n’est validé sans backend staging.

## Tests du centre Super Administrateur paiements — 3 novembre 2026

- Backend complet sur le checkout courant : `gluck_one_backend\.venv\Scripts\python.exe -m pytest -q` — **147 passés, 0 échec**.
- Tests ciblés `test_admin.py` et `test_paydunya.py` — **24 passés**. Cas ajoutés : fuite de secrets interdite, refus de modification par `admin`, persistance/audit par `super_admin`, désactivation qui bloque avant création d’une facture.
- Admin : `pnpm run build` — réussi (`tsc --noEmit`; Vite 71 modules).
- Alembic : une tête `20261106_payment_provider`; génération SQL offline avec URL PostgreSQL factice réussie. La première tentative avec URL par défaut SQLite a échoué sur une contrainte CHECK non supportée par le dialecte SQLite; la génération PostgreSQL corrigée a réussi. Aucune base n’a été modifiée par cette commande offline.
- Supabase réel : migration non exécutée. L’auto-review a refusé l’opération distante DDL et demandé une confirmation directe de cette application précise. Aucun paiement Sandbox/Live ni réseau PayDunya utilisé.

## Actualisation des vérifications — 4 novembre 2026

### Exécutions de cette mission

- Admin web après ajout de l’onglet de préparation : `pnpm run build` — **réussi**, `tsc --noEmit`, Vite 7.3.7, 71 modules; bundle JavaScript 491,10 kB (140,89 kB gzip).
- `git diff --check` — **réussi**; aucun problème d’espace/diff. Git signale uniquement la conversion de fin de ligne CRLF pour le CSS.
- Supabase staging, uniquement en lecture : confirmé projet actif/PostgreSQL 17.11, 21 tables publiques toutes RLS activé + forcé, 49 politiques, 54 clés étrangères, 59 index, zéro compte Auth/profil/workspace.
- Quatre tables sans policy ont été vérifiées sans privilèges effectifs pour `anon` ou `authenticated`. `rls_auto_enable()` n’est exécutable par aucun des trois rôles API vérifiés; le trigger DDL reste actif.
- Le run GitHub Actions #18 sur `ff71f93` avait ses quatre jobs verts avant les modifications de cette mission. La CI doit être vérifiée à nouveau sur le commit résultant.

### Vérifications non exécutées

- Aucune réparation de migration distante : la CLI 3.0.0 et sa syntaxe ont été vérifiées, mais la session CLI et le mot de passe DB ne sont pas disponibles localement.
- Aucun test réel Supabase Auth/PostgreSQL avec un utilisateur, aucune isolation transaction/payment/invitation complète, aucun test de sauvegarde/restauration et aucun paiement PayDunya Sandbox.
- Backend et Flutter non relancés localement : aucun fichier de ces domaines n’a été modifié; la prochaine CI sur le commit final relancera leurs contrôles.
- Aucun build Android/Windows Release n’a été créé; les artefacts antérieurs ne sont pas attribués au commit final.

Une requête de diagnostic initiale a utilisé par erreur le nom de colonne `archived` au lieu de `archived_at`; elle a été corrigée en lecture seule. Aucun changement distant n’a eu lieu.

## Préparation PayDunya Live et console — 4 novembre 2026

### Tests exécutés après les changements

- Backend complet : `gluck_one_backend\.venv\Scripts\python.exe -m pytest -q -p no:cacheprovider` — **149 passés, 0 échec**, 24,84 s. La suite inclut les contrôles de filtres/détail admin, la non-divulgation de secrets, le rejet des IPN invalides, l’audit des IPN signés et l’idempotence des notifications répétées.
- Admin : `pnpm run build -- --configLoader runner --outDir <répertoire-temporaire>` — **réussi**, `tsc --noEmit`, Vite 7.3.7, 71 modules. Sorties : JavaScript 506,16 kB (144,40 kB gzip), CSS 8,23 kB (2,43 kB gzip). Vite signale que le chunk JavaScript dépasse sa limite indicative de 500 kB.
- Le build Vite par défaut n’a pas pu écrire son fichier temporaire de configuration dans `node_modules/.vite-temp` (EPERM). Le même build a réussi avec le chargeur `runner` documenté par l’aide CLI; l’output a été écrit dans un dossier temporaire hors du dépôt.
- Aucun paiement fournisseur, mode Live, migration distante, build de distribution ou déploiement n’a été exécuté.

### À ne pas confondre avec une preuve externe

- Les tests PayDunya sont automatisés et simulés : ils valident le contrat et les cas négatifs, mais ne prouvent pas qu’un compte marchand Sandbox et son IPN public fonctionnent.
- Les indicateurs de configuration affichés en admin ne sont pas un test réseau neutre PayDunya. L’endpoint n’est pas appelé automatiquement.
- L’historique d’événements IPN commence au déploiement de la nouvelle journalisation; il n’est pas rétroactif. L’API montre les seuls statuts existants (`pending`, `verified`, `rejected`); un statut de remboursement n’est pas implémenté.
- La CI GitHub post-push doit être inspectée sur le SHA final; aucun résultat de workflow n’est inféré du build local.


## Résultat CI post-push — 4 novembre 2026

Le workflow GitHub Actions `quality` **#23** a terminé avec succès sur `d1847ecefeb0aa064d0f236e6f0c9a0824666e4d` : [run 41793803676](https://github.com/Gluck-side/GLUCK-ONE/actions/runs/41793803676). Preuves des quatre jobs :

- `Python tests and security checks` — succès.
- `Admin build and dependency audit` — succès.
- `Flutter static analysis and unit tests` — succès.
- `Gitleaks source scan` — succès, aucune détection bloquante.

En local sur ce même contenu, la suite backend compte 149 succès; le build Admin `tsc --noEmit`/Vite réussit avec le chargeur runner. Vite signale un bundle JS de 506,16 kB (144,40 kB gzip), légèrement supérieur au seuil indicatif de 500 kB. Le build Vite par défaut a échoué sur un EPERM d'écriture du fichier temporaire; le build runner a réussi dans un dossier temporaire hors dépôt.

Ces jobs ne testent ni le projet Supabase distant, ni Auth/RLS, ni sauvegarde/restauration, ni un paiement marchand PayDunya Sandbox, ni l'installation E2E Android/Windows. Aucun paiement réel ou déploiement n'a été fait.


## Couverture XOF PayDunya — 4 novembre 2026

Un cas négatif automatisé rejette maintenant une réponse de confirmation portant explicitement `currency=USD`. La documentation HTTP/JSON PayDunya ne garantit pas un champ devise obligatoire dans l’exemple de confirmation. Pour les réponses qui l’omettent, seul le paramètre serveur XOF est contrôlé; l’unité réellement rattachée au compte marchand doit être confirmée dans PayDunya avant tout essai commercial. Ce point reste non validé par un test fournisseur.


## Vérification finale du test de devise et CI — 4 novembre 2026

Le test `test_confirm_invoice_rejects_explicit_non_xof_currency` est inclus dans le commit `ffb5cf0a051a4511735b01ad10e06417ad2c766e`. GitHub Actions [quality #27](https://github.com/Gluck-side/GLUCK-ONE/actions/runs/41799122249) a terminé avec succès sur ce commit : tests/audit Python, audit/build Admin, analyse/tests Flutter et Gitleaks sont verts. L’exécution locale ciblée a affiché `13 passed`, mais le processus PowerShell ne s’est pas fermé normalement; elle n’est pas retenue comme validation propre. Le run CI complet est la preuve retenue. Il ne réalise aucun paiement Sandbox et ne confirme pas la devise du compte marchand.


## Revalidation Flutter, Android et Windows — 9 novembre 2026

- Flutter : `flutter analyze --no-pub` — **No issues found** (162,6 s). `flutter test --no-pub test/dashboard_responsive_test.dart` — **2 tests passés**.
- Android Debug : `flutter run --debug --no-pub -d emulator-5554` a construit et installé l’application sur l’AVD `Medium_Phone_API_37.0` (Android 17, x86-64). À 411 dp puis 360 dp, le tableau de bord reste dans l’écran, le bandeau démo ne se coupe plus et les onglets compacts `Dép.`, `Rap.` et `Abonn.` restent accessibles; le tap sur `Abonn.` ouvre la page complète « Abonnement ». La résolution de l’AVD a été rétablie et l’émulateur arrêté après le test.
- Un premier démarrage debug a affiché une alerte transitoire « System UI isn’t responding » pendant une forte charge de l’émulateur; `dumpsys activity lastanr` indiquait qu’aucun ANR n’avait été enregistré. Après fermeture de l’alerte, l’application est restée active. Les démarrages debug ont émis des avertissements Choreographer de frames sautées; aucune mesure de performance en Release ou sur téléphone physique n’a encore été faite.
- Android Release : `flutter build apk --release --no-pub` — **réussi**, 68 415 505 octets; `flutter build appbundle --release --no-pub` — **réussi**, 66 175 863 octets. APK et AAB contiennent `arm64-v8a`, `armeabi-v7a` et `x86_64`. `apksigner verify` échoue parce que l’APK n’a pas de signature; `android/app/build.gradle.kts` fixe `signingConfig = null`. L’AAB ne contient pas d’entrée de signature. Ces artefacts ne sont pas publiables tels quels.
- Windows Release : première compilation échouée sur le fichier MSBuild généré `.lastbuildstate` manquant du plugin vocal; après suppression contrôlée du seul cache `build/windows/x64`, `flutter build windows --release --no-pub` a réussi en 94,2 s. Le nouvel EXE masqué est resté actif six secondes avant l’arrêt du processus de smoke test.
- Render/Supabase : l’inspection Render en lecture seule retrouve un unique service `GLUCK-ONE`, plan Free en Oregon, branche `stabilisation/preproduction`, auto-déploiement activé; le dernier déploiement est indiqué réussi le 7 novembre. L’API Render ne montre pas `DATABASE_URL`; le propriétaire a confirmé qu’elle vise le projet Supabase staging. Le service reste traité comme Production selon la consigne, car il est classé dans l’environnement Render Production et aucun service staging isolé n’existe. Les GET `/health` et `/ready` ont expiré après 20 s et les logs ne contiennent pas d’entrée correspondante; on ne sait pas si les requêtes ont atteint l’application. Aucun changement de service, push, déploiement, migration distante ou paiement n’a eu lieu; les migrations restent suspendues jusqu’à l’isolation du backend staging.
- Les paiements PayDunya restent en Sandbox. L’autorisation conditionnelle d’activer Live a été donnée le 9 novembre : elle ne s’applique qu’après satisfaction des critères de mise en marché et validation des étapes marchandes restantes.

## Revalidation après les changements — 9 novembre 2026

- Backend (revalidation de cette reprise) : `.venv\Scripts\python.exe -m pytest -q -p no:cacheprovider` — **189 tests passés**, 0 échec, 12,12 s. La suite a été exécutée avec l’accès loopback requis par Starlette `TestClient`; fixtures SQLite mémoire, aucune base distante ciblée.
- Contrôle statique backend : `python -m bandit -q -ll -r app` — **réussi, aucune alerte moyenne/haute**. `pip-audit -r requirements.txt` et `pip-audit -r requirements-dev.txt` — **aucune vulnérabilité connue**; `pip check` propre. L’audit pip a nécessité l’accès réseau au dépôt PyPI. La CI GitHub n’a pas été relancée sur le worktree actuel.
- Flutter après ajout des tests d’interface du marché et de la saisie rapide : `flutter test --no-pub --reporter expanded --timeout 60s` — **56 tests passés**, dont les vues légales, les PDF, les formules annuelles, le mode sombre, la livraison, le marché, la saisie métier, les limites d’écran et la synchronisation. `flutter analyze --no-pub` — **No issues found**, 85,8 s; l’accès loopback était requis par l’analyseur Flutter dans cet environnement Windows.
- Administration : `pnpm run build` — **réussi**, `tsc --noEmit`, Vite 7.3.7, 71 modules; bundles générés (JS principal 62,64 kB; vendeur Supabase 217,75 kB; vendeur partagé 219,11 kB). `pnpm audit --prod` — **aucune vulnérabilité connue**. L’audit a nécessité l’accès réseau au registre npm.
- Android Release après les changements UI : APK (**68 415 505 octets**) et AAB (**66 175 863 octets**) compilés. L’APK cible `minSdk 24`, `targetSdk 36` et inclut `arm64-v8a`, `armeabi-v7a` et `x86_64`. `apksigner verify` confirme qu’il est non signé; l’AAB n’a aucune entrée de signature. `android/app/build.gradle.kts` laisse `signingConfig = null` tant que les variables protégées ne sont pas fournies. Les deux paquets ont été compilés sans `--dart-define` de service : l’application affiche donc l’état « non configuré » et ces fichiers ne sont pas distribuables à des clients.
- Windows Release : le `.lastbuildstate` généré de `speech_to_text_windows` manquait encore. Après contrôle du chemin et suppression du seul cache `build/windows/x64/plugins/speech_to_text_windows`, `flutter build windows --release --no-pub` réussit en **20,1 s**. L’EXE portable (121 856 octets) n’est ni signé ni empaqueté dans un installateur.
- Saisie rapide : le test du parcours a révélé que le contrôleur du champ de paiement était détruit avant la fin de fermeture du dialogue; remplacé par une valeur de texte locale, puis parcours validé avec un paiement partiel de 50 000 FCFA sur une vente de 125 000 FCFA. La prévisualisation ne déclenche pas l’enregistrement avant la confirmation explicite.
- La récupération e-mail et WhatsApp OTP est intégrée au client; les tests de service refusent les codes incorrects et le test widget vérifie la demande puis le passage à l’étape d’authentification après un code accepté. La livraison réelle dépend du SMTP et du fournisseur Twilio/Twilio Verify configurés dans Supabase. Le changement de téléphone, la récupération réelle et la restauration restent à vérifier sur deux appareils avec de vraies sessions de staging.
- Mentions légales : les conditions et la politique sont maintenant consultables depuis l’écran de connexion et le menu. Elles identifient l’éditeur individuel et décrivent les flux observés, mais restent des projets; adresse/e-mail de contact, conservation, effacement, remboursements, formalités et transferts hors du Burkina Faso sont à faire valider. Le droit de référence a été mis à jour vers la loi n°037-2026/ALP publiée par la CIL.
- Supabase : comparaison read-only des deux projets de la même organisation. Le projet de production contient **1 compte Auth** et aucun profil/vente/achat/espace actif dans les tables publiques contrôlées; le staging contient **0 compte Auth** et aucun enregistrement métier. Promouvoir le staging comme projet unique exigerait tout de même de décider du sort de ce compte Auth avant de retirer l’ancien projet.
- Render/Supabase : inspection MCP en lecture seule : organisation Supabase toujours **Free**, deux projets actifs dans la même organisation; le projet `GLUCK-ONE` a un compte Auth, `GLUCK-ONE-STAGING` n’en a aucun. Render ne présente qu’un service, plan **Free**, région Oregon, environnement **Production**, branche `stabilisation/preproduction`, auto-déploiement activé, `healthCheckPath` vide. Le propriétaire avait confirmé que son `DATABASE_URL` pointe vers `GLUCK-ONE-STAGING`; toute migration du staging affecterait donc le backend Render classé Production. La CLI Supabase v3.0.0 échoue sur la connexion directe IPv6 et demande l’URL pooler IPv4; aucune réparation du ledger, dry-run ou migration n’a été exécuté. Isoler un service Render staging est nécessaire avant toute écriture de schéma.
- Aucun déploiement Render, changement de service, modification de projet Supabase, paiement réel ou passage PayDunya Live n’a été effectué. Les paiements restent en Sandbox.

## Contrôle du checkout courant — 9 novembre 2026

- Le droit `workspace_delivery` est maintenant une fonctionnalité distincte du droit multi-espaces, disponible par défaut dès Basique et modifiable par formule dans la salle Super Administrateur. L’API refuse la création d’un espace Livraison si ce droit est désactivé. Les tests couvrent le catalogue, l’accès Basique et le refus après désactivation.
- Backend : **189 tests passés** après l’ajout du contrôle serveur; tests ciblés Espaces **24 passés** et test catalogue des droits **1 passé**. Les bases sont SQLite mémoire; aucune connexion à Supabase n’est utilisée.
- Alembic : `upgrade head --sql` avec une URL PostgreSQL factice en mode hors ligne réussit et génère 45 744 octets de SQL, incluant les migrations association/tontine, marketplace et livraison. Le SQL généré n’a pas été exécuté sur PostgreSQL et ne valide ni les verrous réels ni la compatibilité avec le ledger Supabase distant.
- Limites de forfait : les plafonds de produits/opérations/crédits et les droits modifiables côté Super Administrateur sont couverts localement. Les documents du 6 novembre divergent sur les minutes vocales (la V2 les propose; la grille de formules les omet); aucune consommation vocale n’est mesurée ni limitée. Ce point reste à arbitrer avant de promettre un quota.
- Flutter : **56 tests passés** et `flutter analyze --no-pub` — **No issues found** (63,5 s). Admin : `pnpm run build` — **réussi**, 71 modules. Sécurité : Bandit, `pip-audit` (prod/dev) et `pnpm audit --prod` — **aucune alerte/vulnérabilité connue**. Gitleaks n’est pas installé dans ce processus; aucun nouveau run CI GitHub ne valide le worktree non commité.
- Android Release : APK **68 415 505 octets**, AAB **66 175 863 octets**; minSdk 24, targetSdk 36, ABI `arm64-v8a`, `armeabi-v7a`, `x86_64`. L’APK est non signé; les builds ne contiennent pas de configuration staging et ne sont pas distribuables.
- Windows Release : `flutter build windows --release` réussit après régénération contrôlée des deux seuls répertoires Windows générés et ignorés par Git, via un chemin court pour contourner MAX_PATH. L’EXE est non signé et aucun installateur n’est produit.
- Les validations Flutter/backend/Admin et compilations n’incluent pas encore Auth, RLS, synchronisation, restauration ou paiement Sandbox de bout en bout sur un backend staging Render distinct. Aucun changement distant ou paiement réel n’a été effectué.
- Écart avec le bilan Word du 6 novembre : celui-ci rapporte 211 tests backend collectés au commit `9336f1cec939`. Une archive de ce commit, collectée avec l’environnement courant, donne 150 cas; le checkout actuel en collecte 189 et les 189 passent. Le chiffre 211 n’est donc pas reproduit à partir du commit seul et peut correspondre au worktree non commité ou à un autre environnement; cet écart ne prouve pas une perte de tests.

## Vérifications complémentaires — 10 novembre 2026

- Backend : suite complète `.venv\Scripts\python.exe -m pytest -q -p no:cacheprovider` — **202 tests passés**. `/ready` exige les 26 tables SQLAlchemy; les tests refusent une table de paiement manquante. Les tests PayDunya vérifient les URLs et appels simulés Sandbox/Live, les garde-fous Live, le rejet d’une ancienne activation Sandbox, le blocage sans activation Super Admin faite en Live, le tarif annuel en mode Live et le rejet d’une confirmation dont le champ `mode` est incohérent. Tests locaux SQLite; aucune connexion à Supabase ou Render.
- Flutter : `flutter test --no-pub` — **68 tests passés**, dont le parcours OTP WhatsApp et le formulaire de nouveau mot de passe; `flutter analyze --no-pub` — **No issues found** (38,9 s). Les appels Supabase et l’envoi réel restent simulés/non exercés.
- Administration web : `pnpm.cmd run build` — **réussi**, TypeScript sans erreur, 71 modules Vite.
- Sécurité après mise à jour paiement : Bandit `-q -ll -r app` sans constat; `pip check` sans conflit; `pip-audit -r requirements.txt` et `pnpm audit --prod` : **aucune vulnérabilité connue**. La tentative de relance séparée de `requirements-dev.txt` n’a pas abouti dans le délai disponible; aucun résultat n’est revendiqué pour ce manifeste.
- Migrations : `alembic upgrade head --sql` rendu avec une URL PostgreSQL fictive et `localhost` — **réussi**, 40 926 caractères SQL; le rendu inclut les quatre tables marketplace et les espaces `association`/`delivery`. Le mode reste hors ligne : aucune connexion, modification de ledger ou exécution PostgreSQL n’a eu lieu.
- Android : APK Release courant (**68 448 341 octets**) et AAB (**66 240 820 octets**) reconstruits depuis les sources actuelles; tous deux contiennent ARM 32 bits, ARM64 et x86-64. `zipalign -c -P 16 -v 4` valide l’APK; les 15 bibliothèques ELF de l’AAB ont `PT_LOAD` alignés sur au moins 16 Ko et `BundleConfig.pb` indique `uncompress_native_libraries=true`/`PAGE_ALIGNMENT_16K`. Le build utilise AGP 9.1.0 et NDK 28.2.13676358; `minSdk 24`, `targetSdk 36`. APK et AAB restent non signés. Sans `SUPABASE_URL`, `SUPABASE_ANON_KEY` et `API_BASE_URL` injectés au build, le mode Release affiche une page de configuration bloquante; les artefacts ne sont donc pas distribuables tels quels.
- Windows : `flutter build windows --release --no-pub` **réussi** depuis une copie de validation assemblée à partir des sources courantes; le bundle portable complet (EXE, runtime Flutter, DLL des plugins dont PDFium et SQLite, et données Flutter) a été copié dans le dossier `build` ignoré du checkout. La configuration CMake a été corrigée pour installer l’EXE, les DLL et les données à côté du binaire plutôt que sous `Program Files`, ce qui évite une installation nécessitant des droits administrateur. EXE **121 856 octets**, Authenticode `NotSigned`; aucun installateur ni signature de distribution. Le nouveau bundle n’a pas été testé sur un appareil Windows physique.
- Le contrôle 16 Ko porte sur les bibliothèques et la configuration du bundle; aucun essai d’exécution sur un système dont la taille de page a été lue n’a été réalisé dans cette vérification. Le daemon ADB n’a pas démarré dans l’environnement sandboxé. Référence Android : https://developer.android.com/guide/practices/page-sizes.
- Les minutes vocales de la présentation V2 ne sont pas reprises dans la grille de formules du 6 novembre. Elles ne sont donc pas annoncées comme quota commercial ni mesurées par le backend; les limites Basic, Standard et Complet effectivement présentées restent testées côté catalogue et administration.

## Révalidation locale Auth — 11 novembre 2026

- Flutter : suite complète — **73 tests réussis**; `flutter analyze --no-pub` — **No issues found** (48,1 s). Les cinq nouveaux tests couvrent l’adresse e-mail réelle à l’inscription, l’alias téléphonique historique, le refus d’inscription sans e-mail, le blocage du domaine technique et la validation d’une adresse mal formée.
- Backend : suite complète `python -m pytest -q -p no:cacheprovider --tb=short` — **202 tests affichés réussis** en 20,90 s.
- L’inscription Flutter utilisait auparavant toujours un alias synthétique, même quand un vrai e-mail était saisi, et présentait la confirmation e-mail activée comme une erreur. Le correctif local utilise le vrai e-mail, passe l’URI de retour à Supabase et affiche l’état « compte créé, confirmer l’adresse ». Il n’est pas encore poussé ni couvert par les six jobs CI antérieurs.
- Supabase : la redirection exacte `com.gluckone.gluckone://auth-callback` a été ajoutée et vérifiée dans le tableau de bord du projet `GLUCK-ONE-STAGING` uniquement. `Site URL` et les fournisseurs n’ont pas été changés. Custom SMTP et fournisseur téléphone/WhatsApp demeurent désactivés; aucun e-mail de confirmation/récupération ni OTP réel n’a été envoyé.
- Android Release local : `flutter build apk --release --split-per-abi` — **réussi**. `aapt dump badging` vérifie trois sorties : `app-armeabi-v7a-release.apk` (**21 941 824 octets**, ABI `armeabi-v7a`), `app-arm64-v8a-release.apk` (**23 955 490 octets**, ABI `arm64-v8a`) et `app-x86_64-release.apk` (**25 505 119 octets**, ABI `x86_64`). Tous annoncent `minSdk 24`, `targetSdk 36`, package `com.gluckone.gluck_one_app`. Pas de signature de distribution ni de `SUPABASE_URL`, `SUPABASE_ANON_KEY`, `API_BASE_URL` intégrés; l’application Release reste bloquée à l’écran de configuration jusqu’à un build configuré.
- Windows Release local : `flutter build windows --release --no-pub` — **réussi en 184,8 s** après suppression du seul cache généré `.dart_tool/hooks_runner` qui conservait l’ancien chemin `G:\gluck_one_app`. Ce build compile l’enregistrement du schéma Auth par utilisateur et le transfert d’un lien au processus actif. Aucun test manuel du protocole ni lancement sur PC physique; EXE non signé et sans installateur.

## Revalidation locale complémentaire — 12 novembre 2026

- Backend : `.venv\\Scripts\\python.exe -m pytest -q -p no:cacheprovider --tb=short` — **204 tests réussis en 21,77 s**. L’accès loopback a été accordé uniquement à ce processus de test; les tests utilisent leurs fixtures SQLite et n’ont pas ciblé de service distant.
- Administration web : `pnpm.cmd run build` — **réussi**, TypeScript sans erreur, 71 modules Vite.
- `git diff --check` — **aucune erreur**. Les changements restent locaux; aucun push, déploiement, changement Supabase/Render ou paiement réel.
- Le plugin GitHub n’est pas requis pour ces validations locales, mais aucun run CI distant n’a vérifié ce worktree. Les quatre migrations métier précédemment autorisées étaient déjà inscrites dans le ledger staging; le dry-run a proposé la nouvelle migration juridique seule, qui a ensuite été autorisée et appliquée.
- Le test ciblé `sync_store_test.dart` restaure maintenant produits, ventes, achats, dépenses et conflits dans une base locale neuve à partir d’un seul pull paginé; les dix tests de ce fichier passent. Les parcours Supabase/Render réels et la synchronisation entre deux appareils physiques restent à valider.

## Revalidation après tests Android et migration juridique — 12 novembre 2026

- Backend : **205 tests passés** avec SQLite local; Admin : pnpm run build réussi. Flutter : **82 tests passés avec code de sortie 0** et flutter analyze --no-pub — **No issues found**. Bandit ne signale aucun problème moyen/élevé; pip-audit (dépendances prod/dev) et pnpm audit --prod ne trouvent aucune vulnérabilité connue.
- Android Release : trois APK configurés pour le staging et reconstruits depuis les sources actuelles : ARM64 **25 135 170 octets**, ARMv7 **23 285 344**, x86-64 **26 684 799**. L’AAB courant fait **69 497 669 octets**. minSdk 24, targetSdk 36; les trois ABI sont incluses. La vérification de l’AAB confirme l’alignement 16 Ko des segments ELF. APK et AAB ne sont pas signés et ne sont pas distribuables tels quels.
- Android émulateur : le build Debug configuré staging s’installe et démarre sur un AVD x86-64 Android API 37. Les écrans de connexion ont été contrôlés à 411 dp et 360 dp; zéro erreur Flutter RenderFlex overflow et aucune exception fatale de l’application. Cela ne remplace pas un test sur téléphone physique, notamment près du minimum API 24.
- Windows Release : compilation avec configuration staging réussie; les paramètres intégrés désignent le projet/API de staging. Le bundle n’est pas signé, aucun installateur n’est produit et aucun test sur PC physique n’a été réalisé.
- Supabase : les 16 migrations préexistantes (dont association/tontine, marketplace, indexes FK et livraison) étaient déjà inscrites au staging. Le dry-run du 12 novembre proposait uniquement `20261112100000_editable_legal_documents.sql`; après autorisation, elle a été appliquée et vérifiée dans le ledger (17 migrations au total). La colonne juridique est text; RLS et FORCE RLS restent actifs, aucune policy n’est créée, anon/authenticated n’ont pas de lecture et service_role la conserve. La table est vide. L’advisor a retourné 23 avis INFO (8 tables de service sans policy, 15 index inutilisés sur le staging peu fréquenté), sans avertissement/erreur. Aucune migration additionnelle n’a été exécutée lors de cette intervention.
- Les sondes GET /health et /ready du service Render staging ont répondu HTTP 200 (ok et ready). Cela prouve la disponibilité de la version déjà déployée et sa connexion DB, pas le déploiement du worktree courant. Aucun push, merge, déploiement, changement de production ou paiement réel n’a eu lieu.
- Gitleaks 8.30.1 a été relancé localement après vérification du checksum officiel : le scan source courant (327 fichiers non ignorés) et le scan complet de l’historique Git local retournent zéro finding. Cela ne remplace pas un run CI sur un commit publié.
- Toujours à éprouver avant le pilote : envoi et réception réels de confirmation/récupération e-mail et WhatsApp, rôle Super Admin, parcours commerciaux synchronisés multi-appareils, paiements PayDunya/YengaPay Sandbox avec secrets marchands et webhooks, restauration/sauvegardes, charge et réseau instable. SMTP/Twilio, comptes Sandbox, certificats de signature Android/Windows et essais physiques sont des dépendances restantes. Live reste désactivé.

## Audit de reproductibilité du service backend — 12 novembre 2026

- Le Blueprint de staging et les fichiers de version racine/backend, ainsi que le workflow CI, indiquent Python 3.14.10. La racine Render, le manifeste d’installation et la commande Uvicorn concordent avec l’emplacement réel du backend. Aucun Dockerfile n’existe; aucune version Docker n’est donc à harmoniser.
- Le Blueprint local utilise maintenant /ready pour le health check Render; cette route vérifie la connexion PostgreSQL et les 26 tables requises. PAYDUNYA_MODE=test et PAYDUNYA_LIVE_ENABLED=false sont explicitement inscrits dans ce Blueprint. Le YAML et ces invariants ont été validés avec PyYAML et des assertions locales. Le Blueprint n’a pas été synchronisé; le service distant conserve sa configuration antérieure jusqu’à une autorisation séparée de déploiement/synchronisation.
- `requirements.lock` (**42 paquets**) et `requirements-dev.lock` (**73 paquets**) ont été générés avec uv 0.13.8, résolution universelle Python 3.14 et empreintes SHA-256. Les deux verrous passent l’installation en mode haché dans l’environnement isolé, `pip check`, la suite backend (**205 tests**) et `pip-audit` (aucune vulnérabilité connue). La CI et le Blueprint staging utilisent désormais ces fichiers. La CI distante et un build Render avec ces changements restent à exécuter après synchronisation autorisée.
- Les sondes Render ont été vérifiées dans le navigateur après le réveil du service Free : /ready renvoie HTTP 200 avec la base `reachable`, et /health HTTP 200. La requête PowerShell directe reste bloquée par la résolution DNS de cet environnement. Ces réponses portent sur le déploiement distant antérieur, pas sur le worktree local.
