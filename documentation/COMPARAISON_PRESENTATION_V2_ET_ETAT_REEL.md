# Comparaison du projet au document officiel de présentation V2

**Mise à jour : 3 novembre 2026**
**Référence produit :** GLUCK_ONE_Document_de_presentation_V2.docx, fourni par le propriétaire. Son contenu OOXML et son image intégrée ont été examinés lors de l’audit précédent; son rendu visuel complet n’a pas été vérifié faute de LibreOffice/soffice.
**Périmètre de cette mise à jour :** réutilisation des audits antérieurs, compléments locaux au parcours achat et à la synchronisation Flutter/FastAPI, pagination fiable du pull, migrations locales non appliquées, nouveaux tests et builds, puis actualisation des statuts. Aucun service distant ni aucune donnée de production n’ont été modifiés.

## Verdict de comparaison

**PARTIELLEMENT PRÊT pour une démonstration technique locale; NON PRÊT pour un pilote commercial ou un lancement public.**

La présentation décrit une solution de gestion destinée notamment aux petits commerçants du Burkina Faso, avec fonctionnement hors ligne, XOF, ventes, stocks, crédits, dépenses, indicateurs, rapports, assistant et offres par formule. Elle distingue les fonctions proposées de celles effectivement livrées et demande de ne pas présenter une fonction comme disponible sans développement, tests et sécurité suffisants. Le statut ci-dessous reflète donc un parcours commerçant vérifiable, et non la seule présence d’une route API, d’un écran ou d’un test simulé.

### Statuts

- **VALIDÉ** : preuve vérifiable d’un parcours local ou d’un contrôle précis; ne signifie pas que l’intégration de production est validée.
- **PARTIEL** : une partie du parcours fonctionne, mais il manque une étape, une interface, un contrôle ou une preuve d’exploitation.
- **NON VALIDÉ** : absence d’implémentation ou de preuve suffisante.
- **INTERVENTION HUMAINE** : dépend d’un compte, d’une décision métier/légale, d’un appareil ou d’un fournisseur auquel le dépôt ne donne pas accès.

## Grille de comparaison consolidée

| Engagement de la présentation | Statut | Preuves vérifiées dans le projet | Écart restant et condition de clôture |
|---|---|---|---|
| Catalogue et suivi des stocks | PARTIEL | API produits et mouvements; Flutter peut créer/lister des produits et une vente décrémente le stock local; ajustements backend tracés. | Terminer et tester dans l’app l’édition, l’archivage, l’ajustement, les seuils/alertes et leur synchronisation. |
| Ventes comptant et différées | PARTIEL | Parcours Flutter de vente mono-produit; le backend accepte plusieurs lignes et un crédit initial; plafond de crédits ouverts vérifié côté serveur. | Ajouter règlement ultérieur, annulation, retour et remboursement avec règles métier et tests de cohérence comptable. |
| Achats, fournisseurs et dépenses | PARTIEL | L’app Flutter permet maintenant d’enregistrer un achat mono-produit hors ligne, un fournisseur facultatif et un paiement initial; le stock et le coût moyen sont mis à jour localement, puis l’opération est mise en file pour le push backend. L’historique des achats synchronisés est enregistré localement. Tests Flutter et endpoint d’achat/idempotence backend passés. | Le répertoire fournisseur, les achats multi-lignes et les règlements ultérieurs de dettes fournisseur restent absents. L’intégration sur compte Supabase réel n’a pas été testée. |
| Bénéfice, résumés et périodes | PARTIEL | Sommaire quotidien et calculs simples existent; montants XOF entiers; tests antérieurs couvrent certains totaux. | Les bénéfices restent des indicateurs de gestion. Faire approuver remises, retours, paiements partiels, périodes et rapprochements par un comptable; étendre les tests indépendants. |
| Graphiques, classement et indicateurs | PARTIEL | Résumé local/API et cartes de synthèse présents. | Les graphiques, classements et filtres de périodes annoncés ne sont pas tous disponibles dans un parcours marchand testé. |
| Clients, créances, dettes et échéances | PARTIEL | Un nom et un crédit initial peuvent être liés à une vente; quelques totaux sont calculés. | Aucun répertoire complet ni règlement ultérieur/échéancier complet des créances et dettes dans l’app. |
| Factures, reçus et exports PDF/image | NON VALIDÉ | Aucun parcours complet d’émission/téléchargement/impression n’a été prouvé. | Développer un format conforme aux décisions métier, puis vérifier contenu, numérotation, export, partage et rendu sur appareils cibles. |
| Fonctionnement hors ligne | PARTIEL | SQLite locale, données produits/ventes/dépenses et file d’envoi; isolation locale par compte dans l’état examiné. | Tester les redémarrages, changements de compte, perte d’appareil, reprise réseau et réconciliation sur plusieurs appareils. |
| Synchronisation bidirectionnelle | PARTIEL | Le push vide la file par lots; le pull FastAPI/Flutter parcourt maintenant des pages par type dans un instantané serveur commun. Les produits, ventes/lignes, achats/lignes, dépenses et conflits sont appliqués par upsert transactionnel; le curseur n’avance qu’après la dernière page. Le serveur horodate la réception des ventes, achats et dépenses, ce qui permet de récupérer un événement hors ligne tardif dont la date métier précède le curseur. Tests de pagination, de reprise, d’idempotence et de séparation par profil passés en local. | La synchronisation locale et SQLite sont testées, mais pas deux appareils réels, PostgreSQL/Supabase ni le partage multi-entreprises. Les suppressions distantes (tombstones), la résolution de conflits dans l’interface et l’adhésion aux espaces partagés restent à développer/valider. |
| Espaces personnel, familial, commercial et agricole | NON VALIDÉ | Une migration locale de préparation des espaces et adhésions existe; elle n’est pas appliquée. Les données et filtres métier vérifiés restent centrés sur l’utilisateur. | Aucun contrôle d’adhésion/permission par espace complet entre Flutter, API et PostgreSQL. Valider migrations/RLS sur PostgreSQL 17 isolé puis tester deux entreprises et plusieurs membres avant d’activer le partage. |
| Assistant vocal | PARTIEL | Parseur backend déterministe et routes proposition/confirmation; contrôle de formule effectué à la confirmation. | Aucun parcours mobile vocal complet avec consentement, transcription, confirmation humaine et quotas d’usage vérifiés. La simulation backend ne prouve pas une intégration vocale. |
| Plans, limites et souscriptions | PARTIEL | Plans, quotas backend, demandes de paiement, activation manuelle auditée; tests locaux couvrent montant/référence et certaines transitions. | Les parcours/formules ne sont pas tous exposés dans Flutter. Aucun paiement externe ni souscription réelle vérifiée. Les limites vocales et certaines fonctions de plan restent incomplètes. |
| Connexion, rôles et récupération du compte | PARTIEL | Supabase Auth est présent dans le code; le backend relit le rôle du profil et les tests locaux refusent certaines actions admin aux comptes ordinaires. | Le projet Supabase réel, MFA et révocation de sessions ne sont pas validés. Le changement obligatoire du PIN après réinitialisation n’est pas imposé de bout en bout. Aucun rôle propriétaire distinct validé. |
| Administration et supervision | PARTIEL | Interface React/Vite et routes FastAPI locales pour santé API/base, intégrations, abonnements, utilisateurs, paiements et journal d’audit; contrôles d’accès backend testés localement. | Pas de backend de production ni de secrets gérés par coffre dans ce dépôt. Notifications, support, annonces, restauration réelle, révocation globale et journaux d’erreurs restent absents/non vérifiés. |
| Sauvegarde, restauration et continuité | NON VALIDÉ | Procédure documentaire et fichiers locaux existent. | Aucun exercice de sauvegarde/restauration reproductible sur une vraie base et un environnement isolé n’a été réussi et chronométré. |
| Notifications et alertes | NON VALIDÉ | Les rapports backend/Admin les identifient explicitement comme non intégrées; aucun fournisseur opérationnel configuré. | Choisir les canaux et obtenir le consentement; développer préférences/fréquence, tests de désinscription et fonctionnement hors ligne avant de marquer livré. |
| Identité visuelle et Android | PARTIEL | Logo intégré identique au visuel de présentation par SHA-256; APK installé sur AVD API 37; nom et icône vus dans App info; signature APK v2 vérifiée. | L’AVD a signalé un ANR de Pixel Launcher; le tiroir n’a pas été validé. Refaire sur AVD sain et appareil Android physique. Les binaires sont signés debug, pas distribuables publiquement. |
| Windows, iOS et macOS | PARTIEL | Build Windows portable lancé lors du contrôle antérieur; catalogues et métadonnées Apple présents dans les sources. | Windows n’a pas d’installateur signé. Aucun build Apple n’a été effectué; macOS/Xcode et appareils de validation sont nécessaires. |
| Pilote de 5 à 10 commerçants | INTERVENTION HUMAINE | La présentation propose ce pilote; aucun usage réel ni retour utilisateur n’est consigné. | Le propriétaire doit sélectionner les participants et approuver les critères d’acceptation après fermeture des risques P0. |
| Contrôle CI et dépendances Python | NON VALIDÉ | Dernier workflow GitHub observé, run 41598989079 du 3 novembre : Flutter, build Admin et Gitleaks réussis; job Python en échec à l’étape pip-audit. | Les journaux du job 125792974004 renvoient HTTP 403; la dépendance et l’avis éventuel ne sont pas identifiés. Obtenir l’accès Actions actions:read ou fournir les logs, puis corriger uniquement sur preuve. |

## Identité visuelle

Le logo principal intégré à la présentation et gluck_one_app/assets/logo.png ont la même empreinte SHA-256 (9EA97FE7F67C1625CBB1671DA41E6B0538E6685A6EFC79E0F61D6D4B50699DC2). C’est une identité binaire vérifiée. Les icônes Android/Windows et les catalogues Apple reprennent le symbole officiel. Le contrôle de l’icône Android dans App info est concluant; l’état du tiroir reste incertain en raison du blocage du Pixel Launcher. Aucun master vectoriel/print n’a été retrouvé dans les éléments examinés.

## État des tests et fraîcheur des preuves

- **Backend local :** 98 tests passés le 3 novembre (un avertissement Starlette/AnyIO). Les tests utilisent SQLite; aucun PostgreSQL/Supabase réel.
- **Flutter :** analyse statique réussie sans diagnostic; 8 tests passés le 3 novembre, dont migration locale v1, upsert, achat, push→pull, pagination multi-page simulée et conservation du curseur tant que la réponse est incomplète.
- **Admin :** build TypeScript/Vite réussi dans la consolidation antérieure; le CI le plus récent réussit aussi.
- **Dernier CI consultable (commit antérieur df0d3ba) :** Flutter, Admin et Gitleaks réussis; job Python échoue à pip-audit. Le motif exact reste inconnu faute d’accès aux journaux (HTTP 403). Les modifications de cette mise à jour sont locales et n’ont pas encore leur propre exécution CI.
- **YengaPay :** tests locaux avec transports/réponses simulés, dont signature, idempotence séquentielle et erreur réseau; aucun compte marchand ni test Sandbox réel.
- **Supabase/PostgreSQL :** aucune migration métier appliquée; aucune preuve de RLS réelle, d’isolation inter-entreprises ou de restauration.
- **Builds Flutter après les changements :** APK Android debug recompilé avec succès (164 922 682 octets; 20,7 s); EXE Windows debug recompilé avec succès (15,0 s). Ces builds prouvent la compilation, pas l’installation sur un appareil ni la préparation à la distribution.
- Aucun paiement réel ni changement de service distant n’a été effectué. Aucune migration Supabase n’a été appliquée.

Les tests de cette mise à jour ont été exécutés après les changements de code. Le commit de développement `4b92f7c` et le commit documentaire de comparaison `fdf9d8a` ont été poussés normalement sur `main`; `origin/main` a été relu et correspondait à `fdf9d8a7cd58d1dea52a10a1cca36705c0f634e8`. GitHub CLI n’est pas installé dans cet environnement, donc aucun état CI postérieur à ces commits n’a pu être vérifié.

## Écarts qui bloquent une promesse commerciale

Ne pas annoncer comme pleinement disponibles : règlements de dettes/créances, remboursements et annulations, achats multi-lignes et règlement fournisseur, factures/reçus PDF, exports, alertes, assistant vocal mobile, espaces partagés sécurisés, sauvegarde/restauration intégrée, administration de production, paiement YengaPay testé en Sandbox, iOS/macOS. La synchronisation descendante et sa pagination fonctionnent dans les tests locaux; elles restent à valider sur PostgreSQL/Supabase et sur plusieurs appareils. Les bénéfices affichés sont des rapports de gestion, pas une comptabilité réglementaire ni une certification.

## Conditions de clôture prioritaires

1. Accéder aux logs GitHub pip-audit et traiter tout avis confirmé avec les tests correspondants.
2. Disposer d’un environnement PostgreSQL 17/Supabase de test isolé; valider migrations, rls_auto_enable, politiques, adhésions et isolation inter-organisations sans toucher à la production.
3. Exécuter les migrations de synchronisation uniquement sur un PostgreSQL/Supabase de test isolé; valider deux appareils intermittents, les tombstones et l’interface de résolution des conflits. La pagination par instantané et les horodatages serveur sont implémentés localement, mais non encore éprouvés sur PostgreSQL.
4. Compléter les parcours métier prioritaires — achats, règlement de crédit, retours/remboursements et exports — avec règles validées et tests de cohérence.
5. Effectuer un exercice indépendant de sauvegarde/restauration et un test de révocation de session.
6. Obtenir un compte marchand YengaPay vérifié et exécuter seulement les cas Sandbox; aucun paiement réel avant validation séparée.
7. Obtenir les signatures de distribution, vérifications sur appareils physiques/Apple, revue comptable/juridique et accord du propriétaire pour le pilote.

La liste regroupée des tâches dépendant du propriétaire est documentation/INTERVENTIONS_HUMAINES.md. Les fonctions de feuille de route ne sont pas ajoutées artificiellement au périmètre MVP.

## Décision

**État : PARTIELLEMENT PRÊT pour une démonstration technique locale; NON PRÊT pour un pilote commercial/public.** Les P0 de base réelle/RLS, paiement Sandbox, distribution signée, validation métier et conformité restent ouverts.
