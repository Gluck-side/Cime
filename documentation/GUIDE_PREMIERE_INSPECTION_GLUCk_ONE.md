# Première inspection humaine de Cime

Ce guide décrit une inspection locale, sans transaction ni déploiement de production. Les limites fonctionnelles connues sont indiquées avant chaque parcours.

## 1. Démarrer et arrêter les services locaux

Depuis PowerShell à la racine `C:\Gluck_One\GLUCK_ONE` :

```powershell
powershell -ExecutionPolicy Bypass -File .\START_GLUCk_ONE_INSPECTION.ps1
```

Le script lie les serveurs à `127.0.0.1`, utilise une base SQLite distincte sous `.runtime-temp\inspection`, neutralise les secrets d'environnement et n'appelle pas de fournisseur de paiement. Le backend est démarré seulement si ses dépendances Python sont disponibles; l'admin peut afficher un écran « configurer » sans compte Supabase. L'URL admin est `http://127.0.0.1:5173`; l'API locale, si démarrée, est `http://127.0.0.1:8000/health`.

Arrêter seulement les processus lancés et enregistrés par ce script :

```powershell
powershell -ExecutionPolicy Bypass -File .\STOP_GLUCk_ONE_INSPECTION.ps1
```

Pour préparer le backend s'il est signalé comme ignoré :

```powershell
Push-Location .\gluck_one_backend
python -m venv .venv
.\.venv\Scripts\python.exe -m pip install --require-hashes -r ..\requirements-dev.lock
Pop-Location
```

Relancer ensuite le script. Les comptes Supabase ne sont pas créés par le script.

## 2. Android et Windows

- Windows portable : lancer `outputs\windows\GLUCK_ONE-Windows-Release\gluck_one_app.exe`. Le dossier complet doit rester à côté de l'exécutable. Cette version est déjà connue pour démarrer localement; elle utilise le mode démonstration sans paramètres de compilation Supabase.
- Android : installer `outputs\android\GLUCK_ONE-android-release.apk` avec `adb install -r <chemin-apk>` sur un appareil de test ou un émulateur. L'AVD API 37 a déjà installé et lancé ce paquet. L'APK est signé debug et ne doit pas être publié.
- Pour tester une connexion à un projet Supabase de test, compiler avec les `--dart-define` documentés dans `GUIDE_CONFIGURATION.md`. Dans l'émulateur Android, l'API sur l'hôte Windows est généralement accessible via `http://10.0.2.2:8000`; sur appareil réel, utiliser une adresse de test accessible et sûre. N'utiliser aucun compte ou paiement de production.

## 3. Parcours d'inspection, dans l'ordre

| # | Essai | État attendu / limite connue |
|---:|---|---|
| 1 | Premier lancement sans variables Supabase | Mode démo local; bannière explicite; aucune synchronisation. |
| 2 | Création de compte | À faire uniquement dans un projet Supabase de test configuré; pas possible dans le build actuel sans paramètres. |
| 3 | Connexion | Projet et règles Supabase nécessaires; PIN de 6 chiffres utilisé comme mot de passe. |
| 4 | Déconnexion | Vérifier le retour à l'écran de connexion avec un compte de test. |
| 5 | Créer un produit | Présent dans le client; vérifier nom, coût, prix et quantité initiale. |
| 6 | Entrée de stock | Pas de parcours mobile d'achat/fournisseur complet; ajustement stock dédié uniquement côté API. |
| 7 | Vente | Vente mobile actuelle mono-produit; vérifier diminution du stock et totaux. Les tests API couvrent stock et métriques. |
| 8 | Vente à crédit | Le client/échéance et solde initial existent; aucun écran de règlement ultérieur n'est livré. |
| 9 | Règlement du crédit | Non implémenté; ne pas simuler sa disponibilité. |
| 10 | Dépense | Saisie locale et calcul quotidien présents. |
| 11 | Tableau de bord | Synthèse locale simple; vérifier que CA, reçu, créances et bénéfice estimé restent distingués. |
| 12 | Reçu | Génération de reçu non implémentée. |
| 13 | Export rapport | PDF/CSV/Excel non implémentés dans le client actuel. |
| 14 | Mode hors ligne | Ajouter des données en mode démo; fermer/réouvrir et vérifier leur persistance sur le même profil local. Ce scénario manuel doit encore être exécuté par l'inspecteur. |
| 15 | Synchronisation | Le client pousse l'outbox si API et Supabase sont configurés; il ne récupère pas les changements distants. Tests backend push/idempotence présents, parcours réseau client non validé. |
| 16 | Abonnements | Routes et quotas backend; projet, profil et offre de test nécessaires. Aucun paiement réel. |
| 17 | Administration | Connexion Supabase requise et profil doit avoir un rôle admin côté base. Pas de compte administrateur démo ni de vue journal d'audit dans l'UI. |
| 18 | Windows | Lancer l'EXE du dossier portable; l'installation et le démarrage ont été vérifiés, pas un installateur. |
| 19 | Android | Installer le APK sur appareil/émulateur; l'AVD API 37 est déjà vérifié, pas un appareil physique. |
| 20 | Erreurs/permissions | Tester une API arrêtée, une configuration absente et un utilisateur non-admin. Les données réelles restent hors de cet essai. |

## 4. Arrêt de l'inspection

Utiliser `STOP_GLUCk_ONE_INSPECTION.ps1`. Les données SQLite de test ne sont pas supprimées; si elles ne sont plus utiles, les conserver ou les archiver manuellement après vérification. Ne jamais réutiliser une base métier réelle pour l'inspection.
