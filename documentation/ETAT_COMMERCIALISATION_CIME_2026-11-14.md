# État de préparation commerciale de CIME

**Relevé local : 14 novembre 2026**
**Branche :** `feature/cime-commercial-readiness`
**Révision locale observée :** `c8154f5` (modifications locales non commitées)

Ce relevé décrit ce qui a été contrôlé pendant cette session. Les anciens rapports restent des traces historiques et ne prouvent pas que leurs builds ou déploiements correspondent aux fichiers actuels.

### Ajout au prototype local

La démonstration Flutter inclut désormais un catalogue de formules Basique, Standard et Complet, un choix annuel à dix mensualités, un aperçu des plafonds par défaut, ainsi qu’un contrôle local qui ouvre/verrouille chaque fiche par formule. La formule choisie détermine immédiatement les fiches affichées comme accessibles. Ces réglages sont temporaires à l’appareil, ne modifient pas les abonnements backend et ne déclenchent aucun paiement. Le mode Démo initialise aussi, si sa base locale est vide, des produits, ventes, achats et dépenses fictifs pour présenter le stock, les opérations et les rapports. Ces exemples sont stockés uniquement dans la base SQLite `demo`, sans être ajoutés à la file de synchronisation. L’analyse Dart ciblée de `main.dart`, du catalogue et de ses tests ne signale aucune erreur. Les tests widget ajoutés pour ce parcours ne sont pas exécutés dans ce bac à sable.

## État par domaine

| Domaine | État vérifié | Limite actuelle |
|---|---|---|
| Marque CIME | Les interfaces source Flutter, Admin et site statique affichent CIME. L’exécutable Windows Debug présent porte aussi le nom CIME. | L’APK Debug conservé sur disque ne reflète pas le dernier APK CIME Debug construit depuis; cet APK est une démonstration locale et n’est pas signé commercialement. Plusieurs noms de dossiers, de base SQLite et d’identifiants Android restent techniques et historiques. |
| Application Android | L’APK Debug existant annonce minSdk 24 (Android 7), targetSdk 36 et les ABI `arm64-v8a`, `armeabi-v7a` et `x86_64`. Le microphone est facultatif dans le manifeste source. | Un APK CIME Debug a été construit localement avec Gradle hors ligne et signé par la clé debug; `apksigner verify` réussit. Il pèse 212 148 298 octets, affiche CIME, minSdk 24 (Android 7.0), targetSdk 36 et contient les ABI `arm64-v8a`, `armeabi-v7a` et `x86_64`. Il n’a aucune configuration de service compilée et démarre donc en Démo locale. ADB n’a pas pu démarrer son daemon dans cette session; aucun essai d’installation sur appareil/émulateur n’a été fait. L’APK Release historique ne passe pas `apksigner verify` et n’est pas distribuable. |
| Application Windows | L’exécutable Debug `CIME.exe` est présent (version `0.1.0+1`, horodatage UTC du 14 novembre) et affiche le produit CIME. | Aucun exécutable Release signé ni installateur Windows vérifié n’est fourni par ce relevé. |
| Admin web | `pnpm build` réussit : TypeScript et Vite. | Le staging Admin distant n’a pas été mis à jour depuis le checkout local. |
| Site vitrine et téléchargement | 8 tests Python et 4 tests Node passent. Le site reste une vitrine statique; le manifeste refuse d’afficher des binaires tant que signature, empreinte et URL HTTPS externe ne sont pas vérifiées. | Vitrine de préversion publique sur Render, marquée noindex; ce n’est pas encore l’ouverture commerciale officielle. Les textes juridiques sont des brouillons et aucun binaire signé n’est proposé. |
| Backend | Compilation syntaxique Python réussie. 79 tests sans dépendance au client HTTP passent : assistant/VIGIE, configuration, domaines, tarifs, authentification, readiness de schéma et validations de signature. | Les tests nécessitant la boucle asynchrone HTTP se bloquent dans cet environnement avant leur bilan final. `/health` et `/ready` ne sont donc pas validés par cette session. |
| Tarification | L’offre annuelle de 12 mois au prix de 10 mensualités est présente. Le test backend du tarif annuel et l’analyse Dart des fichiers de calcul passent. | Le test Flutter du parcours UI et le paiement annuel Sandbox réel ne sont pas validés ici. |
| Paiements | Les essais unitaires simulés confirment les URL PayDunya, les signatures et les refus de configuration Live incomplète. `PAYDUNYA_MODE=test` et `PAYDUNYA_LIVE_ENABLED=false` sont les valeurs prévues dans le Blueprint staging local. | Aucun appel à un fournisseur, paiement réel, remboursement ou test de compte marchand n’a eu lieu. |
| PostgreSQL / Supabase staging | Le projet `sytvjinzmrjrrmztufsd` (`Cime-Staging`) est `ACTIVE_HEALTHY`; son ledger va jusqu’à `20261112100000_editable_legal_documents`. Aucun advisory de santé n’est signalé. | Le backend Render actuellement Live est attaché à un ancien commit; la connexion HTTP de ce service n’a pas pu être vérifiée par l’outil de lecture de cette session. |
| Sécurité Supabase | Les advisors de sécurité ne remontent que 8 avis INFO « RLS activé sans politique », en refus par défaut. L’application utilise son API backend pour les opérations de données; ces tables ne sont pas consultées par le client Supabase direct dans les sources examinées. | Confirmer ces chemins au cours d’une recette authentifiée de staging. Les 15 index signalés inutilisés ne sont pas supprimés : le staging a peu de charge mesurée. |

## Services distants observés

- Supabase staging : `Cime-Staging`, région `eu-central-1`, projet `sytvjinzmrjrrmztufsd`.
- Render backend staging : `cime-staging-j6pr`, région Frankfurt, Free, auto-déploiement désactivé; dernier déploiement listé `live` sur le commit `fc0b1c543f5e1824f9d804ca730dc4aa33a6f13a`.
- Render Admin staging : `cime-admin-staging`, auto-déploiement désactivé.
- Render vitrine : `cime-vitrine-public`, branche dédiée `feature/cime-public-site`, déploiement `live`; aucun backend, aucune base ni secret associés.
- Un service Render `Cime` sur `stabilisation/preproduction` et un projet Supabase `Cime` distincts existent. Ils n’ont pas été modifiés.
- Aucun déploiement du backend/Admin, migration distante, changement de secret ou appel à PayDunya Live n’a été effectué pendant ce relevé. Seule la vitrine statique publique a été déployée.

## Tests terminés pendant le relevé

| Contrôle | Résultat |
|---|---:|
| Backend : assistant/VIGIE, sans client HTTP | 38 réussis |
| Backend : configuration | 8 réussis |
| Backend : règles des domaines métier | 11 réussis |
| Backend : calcul annuel et fenêtre promotionnelle | 2 réussis |
| Backend : authentification, fonctions pures | 4 réussis |
| Backend : présence des tables du schéma de readiness | 1 réussi |
| Backend : validations pures PayDunya | 4 réussis |
| Backend : validations pures YengaPay | 11 réussis |
| Site : tests Python | 8 réussis |
| Site : tests Node de téléchargement | 4 réussis |
| Admin : compilation TypeScript/Vite | réussie |
| Secrets : analyse heuristique des fichiers texte modifiés/non suivis | 138 fichiers parcourus, 0 correspondance pour clés privées PEM, clés AWS/GitHub, secrets fournisseurs ou JWT |

Les 79 tests backend ci-dessus ne couvrent pas les appels HTTP intégrés, l’isolation PostgreSQL réelle, RLS sous utilisateurs Auth, ni les retours des fournisseurs de paiement.
Le balayage de secrets ne lit pas les `.env` ni les journaux, et ne couvre pas l’historique Git; il ne remplace pas un scanner dédié avant partage/publication.

## Étapes nécessaires avant d’annoncer la préproduction prête

1. Refaire un APK Debug CIME et contrôler son libellé, ses ABI, ses permissions et son lancement sur émulateur et téléphones physiques.
2. Résoudre l’accès local du daemon Gradle ou exécuter le build dans un environnement Android/CI approprié; produire ensuite un Release signé avec une clé protégée, sans inclure de secrets applicatifs dans le binaire.
3. Déployer explicitement une révision locale approuvée sur le seul Render staging, puis vérifier `/health`, `/ready`, Auth, multi-espace, synchronisation et workflows avec données fictives.
4. Exécuter les scénarios PayDunya/YengaPay Sandbox avec les comptes de test et vérifier les webhooks, l’idempotence, l’activation d’abonnement et le tarif annuel.
5. Contrôler les rôles Admin/Super Admin, l’isolation par entreprise, les migrations et la restauration PostgreSQL sur staging.
6. Terminer et faire valider les documents juridiques, l’identité/coordonnées éditoriales, la politique de conservation et le domaine avant publication de la vitrine.
7. Préparer un manifeste de téléchargement avec artefacts signés, versions, sommes SHA-256 et liens HTTPS externes; le site ne doit pas héberger l’application complète.

La production et les paiements réels demeurent hors de la phase actuelle et nécessiteront une décision humaine distincte.

## Dossier Word pour la présentation du prototype

- `output/prototype/CIME_Dossier_Presentation_Prototype_2026-11-14.docx` rassemble le but de CIME, des captures de l’interface, les 34 fiches métier avec leur niveau, les formules, la salle de contrôle, VIGIE et l’état des validations.
- Le document est inclus dans `output/prototype/CIME_Prototype_Kit.zip`. Sa structure est vérifiée avec 7 tableaux, 34 fiches et 3 images.
- Le rendu visuel n’a pas pu être produit dans cet environnement : LibreOffice est absent et l’ouverture automatisée de Word a été bloquée par Windows. La mise en page doit encore être ouverte une fois dans Word pour une vérification visuelle.
## Mise à jour du prototype Windows

- Le mode Démo amorce maintenant, uniquement si sa base locale dédiée est vide, un échantillon fictif de produits, ventes, achats et dépenses. Il ne crée aucune ligne dans la file de synchronisation.
- `dart analyze` ne signale aucune erreur dans `main.dart`, le catalogue des fiches métier et les tests Dart ciblés. Les tests widget ne sont pas exécutés dans cet environnement.
- La compilation Windows Debug s’est terminée avec le message Flutter `Built build/windows/x64/runner/Debug/CIME.exe`. Le snapshot Flutter récent est présent dans les archives : `kernel_blob.bin` de 87 977 560 octets.
- Les archives `output/prototype/CIME_Windows_Demo.zip` et `output/prototype/CIME_Prototype_Kit.zip` ont été rafraîchies avec ce build. Leur exécutable a le SHA-256 `34BC8D529EBD7D5AB1F92711CAF3555FFCF6FA18C4BAA502B2E65D64F466B1AA`; leur `kernel_blob.bin` correspond au build local (SHA-256 `9C2001549553600F1BACC56297F64CA35DC14A77EFE4A601C35F5EDBAD9673E8`).
- Une fenêtre CIME déjà ouverte avant la compilation affichait encore la base vide de l’ancienne instance. Une tentative de démarrage depuis le dossier archivé n’a pas fait apparaître de nouvelle fenêtre dans l’inventaire Windows; le parcours visuel complet de l’archive reste donc à vérifier en lançant une instance distincte.
- Cette livraison Windows est une compilation Debug destinée à la démonstration locale. Elle n’est pas une version commerciale distribuable. L’APK Android existant est un artefact distinct; cette mise à jour Windows ne l’a pas reconstruit. Aucun essai sur téléphone n’est attesté.
- La maquette de salle de contrôle incluse dans le kit permet aussi de simuler l’activation ou le verrouillage de fonctions et des 34 fiches par formule; le catalogue reflète ces réglages en mémoire. Les fonctions non livrées sont marquées comme telles. Le test Node reproductible (2 scénarios), `node --check`, le contrôle comportemental des interrupteurs/catégories et `pnpm build` (TypeScript/Vite) réussissent. L’ouverture locale dans le navigateur intégré a été refusée par sa politique d’URL; le rendu visuel de cette page n’est donc pas validé.
- Les quotas fictifs de minutes VIGIE ont été retirés de la maquette Admin : le code ne mesure ni n’applique ces minutes. L’option de saisie vocale reste présentée comme fonctionnalité, sans compteur inventé.

## Livrable Android de démonstration

- APK Debug universal : `output/prototype/Android_Demo/CIME_Android_Debug.apk` (212 148 298 octets), SHA-256 `5542B03A3E8988DF5666B64AF9D7AF811A4F6D29176B821CD748E7CBB1505934`.
- L’APK est vérifié avec `apksigner`; il est signé par la clé Debug Android. Il inclut `arm64-v8a`, `armeabi-v7a` et `x86_64`, et annonce Android 7/API 24 comme version minimale.
- `aapt dump badging` confirme l’identifiant technique existant, le libellé CIME, le SDK minimum et le SDK cible 36. Le manifeste compile le microphone comme capacité facultative.
- `CIME_Android_Demo.zip` est l’archive compacte avec APK, notice et SHA-256. Le kit principal contient aussi le dossier `Application_Android`.
- L’APK utilise uniquement le mode Démo local sans URL/clé de service fournie à la compilation. L’installation et le lancement sur un vrai téléphone restent à effectuer par Emmanuel; `adb devices` n’a pas pu démarrer le daemon local dans cet environnement.
- Cette compilation Debug est destinée à la recette de prototype, non à Play Store ou à une diffusion commerciale. Une clé de signature commerciale protégée demeure nécessaire pour publier des mises à jour.

## Reprise de l’audit — 14 novembre 2026

- Supabase a confirmé en lecture seule que le projet `sytvjinzmrjrrmztufsd` est `Cime-Staging`, `ACTIVE_HEALTHY`, en `eu-central-1`. Les 17 versions du ledger distant correspondent aux 17 fichiers locaux, jusqu’à `20261112100000_editable_legal_documents`. Aucune migration n’a été appliquée pendant cette reprise.
- L’audit Supabase renvoie 8 avis de sécurité de niveau INFO « RLS activé sans politique » sur des tables réservées au backend dans les migrations locales. Une requête SQL strictement `SELECT` sur les catalogues PostgreSQL confirme que `anon` et `authenticated` n’ont aucun privilège SELECT/INSERT/UPDATE/DELETE sur ces 8 tables; `service_role` dispose des droits serveur. Cela confirme la barrière Data API pour ces tables, mais ne remplace pas les scénarios Auth/RLS sur des comptes de staging ni le contrôle de la sécurité des routes backend. L’audit de performance signale 15 index inutilisés; aucun n’a été supprimé, car le staging ne fournit pas de charge représentative. Aucun avis de santé n’est remonté.
- Render confirme que le backend `cime-staging` (`srv-dbpp3hoae00c73c6pi10`) sert `https://gluck-one-staging-j6pr.onrender.com`, branche `feature/gluck-one-domain-tools`, déploiement Live du commit `fc0b1c543f5e1824f9d804ca730dc4aa33a6f13a`, avec le build `pip install -r requirements.txt` et le contrôle `/health`. Le fichier local `render.staging.yaml` demande `requirements.lock`, `/ready` et auto-déploiement désactivé. Le service n’exécute donc pas encore la configuration de déploiement du checkout candidat.
- L’API Render de journaux a répondu 503 (« log retrieval is currently unavailable »); l’outil Web n’a pas pu ouvrir les URL `/health` et `/ready`. L’état Live de Render ne suffit donc pas à prouver ces deux contrôles HTTP.
- Nouvelle vérification locale : 9 tests backend isolés passent (`test_config.py` et le calcul du tarif annuel); 2 tests de la maquette Super Admin passent; le TypeScript Admin et son build Vite réussissent. Le tarif annuel reste fixé à 10 prix mensuels pour 12 mois.
- L’analyse ciblée Dart a affiché `No issues found!`, mais le processus n’a jamais rendu son code de sortie et a été arrêté; elle ne constitue pas une validation terminale complète. La commande Flutter Analyze a également été interrompue faute de sortie exploitable. Aucun build Android n’a été relancé pendant cette reprise. L’APK Debug archivé conserve le SHA-256 indiqué plus haut, mais n’a toujours pas été installé sur un appareil physique.
- La carte « Historique des migrations staging » dans le code Admin a été corrigée pour ne plus annoncer faussement que la migration juridique manque. Elle reste « NON VÉRIFIÉ » tant que la console ne lit pas directement le ledger; le build TypeScript/Vite et les 2 tests de la maquette réussissent après cette correction. Cette modification est locale et n’a pas été déployée sur Render.
- Aucun changement n’a été fait à la production, aucun paiement Live n’a été tenté et aucune valeur de secret n’a été affichée. La vitrine Render demeure une préversion `noindex`, non une publication commerciale.
