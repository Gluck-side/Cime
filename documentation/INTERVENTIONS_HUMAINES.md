# MES DERNIÈRES INTERVENTIONS POUR LANCER GLUCK ONE

GLUCK ONE reste en **préproduction**. Ces étapes demandent des comptes, des décisions métier ou un contrôle réglementaire appartenant au propriétaire du service. Ne transmettez aucun mot de passe, code de validation, secret, clé privée ou donnée bancaire dans le dépôt ou cette conversation. Saisissez les secrets uniquement dans les consoles officielles ou le gestionnaire de secrets d’hébergement.

## 1. Hébergement, base et dépôt

### Supabase — authentification et base distante

- **Lien officiel :** [Supabase Dashboard](https://supabase.com/dashboard)
- **État vérifié :** le projet distinct `GLUCK-ONE-STAGING` (`sytvjinzmrjrrmztufsd`) existe en `eu-central-1`, PostgreSQL 17.11, statut `ACTIVE_HEALTHY`; les tables publiques ont RLS activé et il n’y a pas de comptes métier de test. Ne créez pas un second projet.
- **Action :** la réconciliation du registre via le CLI Supabase v3 officiel, le dry-run et l’application des quatre migrations locales à staging ont été autorisés le 9 novembre. Le staging a 12 migrations enregistrées; le checkout comporte 16 fichiers de migration : les 12 migrations historiques et quatre nouvelles (Association/tontine, marketplace, index FK et livraison). Le fichier RLS local a été réaligné sur la version déjà enregistrée `20261107122223`, sans rejouer son SQL. Le propriétaire a confirmé que `DATABASE_URL` du seul service Render vise ce staging, mais ce service est classé Production : aucune migration distante n’a été appliquée. Les quatre nouvelles migrations restent strictement limitées au staging.
- **Informations nécessaires :** règles d’inscription/confirmation, URL de redirection et politique de conservation. Les secrets restent uniquement dans le coffre backend; jamais dans le chat.
- **Étape suivante :** le CLI v3 officiel refuse actuellement le jeton local (`InvalidAccessTokenError`), donc aucun dry-run n’a été produit. Après remplacement du jeton par un PAT valide dans le fichier local déjà configuré, exécuter le dry-run explicitement contre `sytvjinzmrjrrmztufsd`, réaligner les seules versions historiques sans rejouer leur SQL, puis s’arrêter si le plan ne contient pas exactement les quatre nouvelles migrations autorisées. Appliquer ensuite au seul staging et vérifier Auth, RLS, permissions, isolation, concurrence et restauration avec des comptes synthétiques. Ne pas utiliser de données clients réelles.

### Render — hébergement du backend HTTPS

- **Lien officiel :** [Render](https://dashboard.render.com/) · [services gratuits et limites](https://render.com/docs/free).
- **État vérifié :** le seul service `GLUCK-ONE` se trouve dans l’environnement Render **Production**, suit `stabilisation/preproduction` et s’auto-déploie sur les commits. Le propriétaire a confirmé que sa `DATABASE_URL` vise Supabase staging, mais le service reste traité comme production. Il n’existe pas de service Render staging isolé; aucune configuration ni aucun déploiement n’a été modifié.
- **Action :** créer une cible Render staging indépendante (service et variables distincts), reliée uniquement au projet Supabase staging. Une instance web gratuite est disponible pour tester, mais elle s’arrête après 15 minutes sans trafic et peut mettre environ une minute à redémarrer; les limites d’usage et les éventuels dépassements doivent être vérifiés dans le tableau de facturation. Ne pas réutiliser le service Production.
- **Informations nécessaires :** choix du plan, budget/plafond de dépense, URL HTTPS, CORS et gestionnaire de secrets. Aucun plan payant ou dépassement de budget ne doit être accepté sans validation du propriétaire.
- **Étape suivante :** publier le commit validé sur une branche non surveillée par Production, connecter le service staging, vérifier que `DATABASE_URL` cible `sytvjinzmrjrrmztufsd`, puis tester `/health`, `/ready`, Auth, RLS, synchronisation et restauration. Les secrets restent dans le coffre, pas dans le dépôt ou le chat.

### GitHub — dépôt et CI

- **Lien officiel :** [GitHub](https://github.com/)
- **Action :** ouvrir le dépôt privé [Gluck-side/GLUCK-ONE](https://github.com/Gluck-side/GLUCK-ONE) et contrôler les Actions de la branche de préproduction avant toute fusion.
- **Informations nécessaires :** compte organisationnel avec accès au dépôt et aux logs. Ne communiquez pas de jeton GitHub en conversation; ne créez pas de PAT pour ce diagnostic.
- **Résultat attendu :** CI exécutée sur le code final. Le 10 novembre, `git ls-remote` et `git fetch` ont réussi; la branche distante `feature/gluck-one-domain-tools` avait avancé de neuf commits par rapport au checkout local. Les changements locaux ont été sauvegardés sur une branche d’intégration dédiée et fusionnés avec ces commits; les 202 tests backend, l’analyse Flutter, les 68 tests Flutter et le build Admin passent sur cet état. Aucune fusion vers `stabilisation/preproduction` ni aucun déploiement n’a été fait.
- **Étape suivante :** publier la branche d’intégration non surveillée par Render puis ouvrir une PR vers `stabilisation/preproduction` pour exécuter la CI; laisser la PR non fusionnée tant que staging et les contrôles connectés ne sont pas validés.

## 2. Paiements

### YengaPay — sandbox puis activation commerciale

- **Lien officiel :** [Console YengaPay](https://app.yengapay.com) · [documentation API](https://docs.yengapay.com/docs/api-reference/)
- **Action :** créer/configurer un projet marchand de test, confirmer que le contrat PaymentIntent, la devise XOF et le domaine de checkout correspondent à l’intégration, puis configurer l’URL HTTPS du webhook et le secret HMAC.
- **Informations nécessaires :** compte marchand, group ID, project ID, clé API sandbox et secret webhook; garder ces valeurs dans le coffre de secrets serveur, jamais dans le client ou un fichier versionné.
- **Résultat attendu :** paiement de test complet, webhook signé accepté une seule fois, doublon idempotent et rapprochement de montant/devise confirmé. L’API configurée utilise l’URL sandbox par défaut.
- **Étape suivante :** corriger toute différence de contrat observée; demander l’accès production au prestataire et refaire les tests contrôlés avant tout paiement réel. Aucune transaction réelle n’a été effectuée dans cette mission.

## 3. Publication par plateforme

### Android — Google Play

- **Lien officiel :** [Google Play Console](https://play.google.com/console/) · [signature Play](https://support.google.com/googleplay/android-developer/answer/9842756?hl=fr)
- **Action :** créer/valider le compte éditeur, confirmer le nom d’application et son package `com.gluckone.gluck_one_app`, activer Play App Signing et charger l’AAB après production d’une vraie clé upload.
- **Informations nécessaires :** compte éditeur, coordonnées et éléments de fiche, classification d’âge, politique de confidentialité publiée, pays de distribution. Les identifiants de clé restent hors du dépôt.
- **Résultat attendu :** build signé avec clé d’upload dédiée, fiche validée et diffusion fermée de test.
- **Étape suivante :** installer depuis le canal fermé, vérifier l’icône et les parcours sur appareils physiques; ne passer à la production qu’après approbation produit, juridique et métier. Les artefacts Release Android actuels sont non signés : aucune variable `ANDROID_*` de signature n’est configurée et Gradle définit `signingConfig = null`. Une clé d’upload dédiée doit être gardée hors du dépôt et saisie dans l’environnement de build protégé (`ANDROID_KEYSTORE_PATH`, `ANDROID_KEY_ALIAS`, `ANDROID_KEYSTORE_PASSWORD`, `ANDROID_KEY_PASSWORD`).

### Windows — distribution

- **Lien officiel :** [Microsoft Partner Center](https://partner.microsoft.com/dashboard)
- **Action :** décider entre distribution portable signée, MSIX ou installateur, puis ouvrir le compte éditeur correspondant et réserver le nom/identité.
- **Informations nécessaires :** canal de distribution, identité éditeur, certificat de signature ou inscription au programme; tout achat de certificat ou service nécessite votre validation budgétaire.
- **Résultat attendu :** paquet installable ou canal de distribution signé, testé sur poste Windows cible. Le build vérifié est portable et n’est pas un installateur.
- **Étape suivante :** générer/valider le format retenu et tester mise à jour/désinstallation avant distribution publique.

### iOS et macOS — Apple

- **Lien officiel :** [Apple Developer](https://developer.apple.com/account/)
- **Action :** vérifier l’éligibilité au compte développeur, confirmer les identifiants d’application et certificats/profils, puis compiler et signer avec Xcode sur macOS.
- **Informations nécessaires :** compte Apple Developer, équipe, identifiants de bundle, certificats et profils gérés par l’équipe Apple. Un abonnement payant peut être requis; ne le souscrire qu’après décision du propriétaire.
- **Résultat attendu :** builds iOS et macOS signés et installés sur appareils Apple; les catalogues d’icônes sont préparés, mais ces compilations n’ont pas pu être exécutées sur le poste Windows.
- **Étape suivante :** test visuel et fonctionnel sur appareils Apple, puis TestFlight/notarisation selon le canal retenu.

## 4. Gouvernance, droit et validation métier

### Données personnelles et mentions légales — Burkina Faso

- **Liens officiels :** [loi n°037-2026/ALP et textes publiés par la CIL](https://cil.bf/?page_id=1017) · [Assemblée législative du Peuple — adoption du 3 août 2026](https://www.an.bf/index.php/830)
- **État :** deux projets sont consultables depuis GLUCK ONE. Ils identifient Emmanuel Bénaja Yempabou TINDANO comme éditeur individuel, décrivent les fonctions et régions d’hébergement constatées et signalent leurs propres éléments manquants. Ils ne sont pas présentés comme juridiquement validés.
- **Action :** faire relire les textes par un juriste au Burkina Faso et vérifier les formalités applicables, les transferts de données hors du pays, les droits, les durées de conservation, les prestataires et le processus de clôture de compte avant publication.
- **Informations nécessaires :** adresse et e-mail de contact, durées de conservation, règles de suppression/restauration, politique finale de remboursement/résiliation, et avis sur les transferts vers Supabase en Allemagne et Render aux États-Unis.
- **Résultat attendu :** avis documenté et formalités validées. Ce rapport technique ne déclare pas GLUCK ONE conforme, certifié ou autorisé.
- **Étape suivante :** compléter les coordonnées et traiter les observations avant d’inscrire de vrais commerçants.

### Comptabilité et exploitation commerciale

- **Action :** faire valider par un comptable les règles de vente, arrondi entier XOF, annulations, remboursements, dettes, caisse et stock; décider ce qui constitue un rapport de gestion et ce qui relève d’une comptabilité réglementaire.
- **Informations nécessaires :** règles métier signées, exemples de rapprochement, traitement des périodes/fuseaux et politique de correction des opérations.
- **Résultat attendu :** jeux d’essai indépendants et rapprochement des résultats avec l’équipe métier. GLUCK ONE fournit des indicateurs de gestion; aucune certification de comptabilité réglementaire n’est revendiquée.
- **Étape suivante :** créer les tests métier manquants et ne présenter le produit qu’avec des formulations validées.

### Support, incidents et décision de lancement

- **Action :** désigner support/astreinte, responsable de sécurité, contacts de prestataires, délais de réponse et pouvoirs de révocation; approuver les procédures de panne, restauration, rotation de secrets et retour à la version stable.
- **Informations nécessaires :** responsables nommés, canaux support, seuils de disponibilité, sauvegardes et critères d’acceptation de pilote.
- **Résultat attendu :** procédure testée de restauration et de révocation de sessions, registre d’incident et décision de lancement documentée.
- **Étape suivante :** pilote limité; une montée en charge exige des mesures de performance avant d’augmenter le nombre d’utilisateurs.

## État des validations automatiques

Le dépôt contient déjà les binaires de test Android/Windows et un build web d’administration. Aucun compte externe, paiement réel, publication de store, déploiement cloud, validation juridique ni installation iOS/macOS n’est confirmé. Voir `RAPPORT_TESTS.md`, `AUDIT_FINAL_INDEPENDANT.md` et `ETAT_AVANCEMENT_MISSION.md`.

## Compléments confirmés lors de l’audit indépendant du 2 novembre

### Android physique — contrôle du lanceur

- **Lien officiel :** aucun; action sur un téléphone Android compatible et autorisé.
- **Action :** installer le build depuis un canal de test signé lorsque la clé d’upload sera créée; contrôler l’icône dans l’écran d’accueil, le tiroir et la fiche d’application. Le contrôle AVD a confirmé la fiche App info, mais le Pixel Launcher a signalé un blocage; le tiroir n’est pas validé.
- **Informations nécessaires :** téléphone Android physique, version Android, accès au canal de test; ne pas installer l’APK debug comme paquet destiné à la publication.
- **Résultat attendu :** application stable, icône officielle visible dans les trois emplacements et aucun blocage du lanceur.
- **Étape suivante :** consigner modèle/version et capture, puis ouvrir la diffusion fermée Play après signatures et fiche de confidentialité.

### Logo maître vectoriel et droits des ressources

- **Lien officiel :** contacter le détenteur des droits du logo GLUCK SIDE/GLUCK ONE via le canal de l’entreprise.
- **Action :** obtenir ou faire valider le fichier maître vectoriel et les autorisations de redistribution des polices/ressources; approuver les déclinaisons print et monochrome.
- **Informations nécessaires :** titulaire des droits, règles d’usage et fichiers sources autorisés.
- **Résultat attendu :** source vectorielle approuvée, licences et attributions archivées. La comparaison confirme que le PNG de l’app est identique au PNG principal inclus dans la présentation, pas que les droits commerciaux tiers sont purgés.
- **Étape suivante :** joindre les sources/licences au dossier de marque et regénérer les assets uniquement si l’ayant droit approuve une version nouvelle.

### Pilote, règles métier et avis indépendants

- **Action :** sélectionner les 5 à 10 commerçants pilotes proposés dans la présentation; faire approuver les règles de crédits, annulations, remboursements, arrondis XOF, bénéfices et périodes par un comptable; faire vérifier données personnelles, contrats et mentions par un juriste local.
- **Informations nécessaires :** consentement et critères de pilote, exemples comptables indépendants, entité responsable, finalités et région d’hébergement.
- **Résultat attendu :** procès-verbal pilote et validations écrites; rapports explicitement qualifiés de gestion. Aucun statut réglementaire ou certification ne doit être annoncé sans preuve.
- **Étape suivante :** corriger les écarts révélés, répéter les tests d’acceptation, puis décision formelle de préproduction/production.

La checklist reste à réaliser par plateforme : infrastructure/Supabase, hébergement, dépôt/CI, YengaPay, Android, Windows, Apple, droit/comptabilité et opérations. Les secrets ne doivent être saisis que dans les consoles et coffres officiels, jamais envoyés dans cette conversation ou commités.

## Décisions de clôture encore requises — 3 novembre 2026

### Propriétaire GLUCK SIDE — politique d’invitations et sièges

- **Décision reçue :** Basic 2 membres, Standard 5, Complet 10; propriétaire inclus. Les valeurs sont stockées dans le catalogue des formules et modifiables uniquement par Super Administrateur, avec journal avant/après. Une baisse ne retire aucun membre et empêche les nouvelles invitations tant que la capacité est dépassée.
- **Intervention restante :** accéder à l’interface Super Administrateur pour contrôler les valeurs initiales, puis vérifier invitations concurrentes sur PostgreSQL 17 staging. Aucune décision supplémentaire sur les limites n’est requise.

### Partage d’invitations

- **Décision déjà reçue :** partage manuel. Flutter produit un code à usage unique dans un message copiable; il n’est pas envoyé automatiquement et ce n’est pas une URL cliquable. L’invité doit utiliser le téléphone ciblé, se connecter, puis saisir le code dans l’app.
- **Intervention restante :** fournir/valider un domaine public et des liens profonds applicatifs seulement si un lien partageable cliquable est une exigence. Aucune URL n’est inventée.

### Supabase — environnement de préproduction

- **Action :** créer un projet distinct de production, confirmer PostgreSQL 17, activer Auth pour les tests et fournir un accès local sécurisé aux opérateurs/outils de déploiement.
- **Informations nécessaires :** région, règles d’inscription, domaine, politique de sauvegarde. Les clés restent dans un coffre/variables locales protégées et ne doivent pas être communiquées dans le chat.
- **Résultat attendu :** staging isolé; les migrations locales seront appliquées après sauvegarde vérifiée, puis les tests RLS, utilisateurs multi-workspaces, révocations, concurrence et restauration seront exécutés.
- **Étape suivante :** communiquer uniquement l’identifiant public du projet et confirmer que l’accès CLI sécurisé est prêt; aucune opération ne doit viser la production.

### GitHub — validation distante

- **Action :** consulter ou rendre accessibles via l’app GitHub les logs du dernier workflow `pip-audit`; résoudre la session GCM locale qui échoue avant l’authentification. Ne pas transmettre de secret.
- **Résultat attendu :** diagnostic exact du job et preuve d’un run CI sur le commit final après autorisation séparée du propriétaire pour committer/pousser ces changements.

YengaPay reste reporté comme convenu jusqu’à la transmission ultérieure des éléments marchands Sandbox. Aucun paiement réel n’est nécessaire pour les tâches ci-dessus.

### Assistance WhatsApp — contact du Super Administrateur

- **Action :** saisir le numéro WhatsApp Business GLUCK SIDE au format international (`+...`) dans GLUCK ONE ADMIN > Paramètres plateforme > Contact WhatsApp.
- **Résultat attendu :** le numéro est stocké côté serveur, modifiable seulement par Super Admin et historisé. Il devient visible aux utilisateurs dans l’assistance; aucun numéro par défaut n’est fourni.
- **Étape suivante :** tester l’ouverture WhatsApp sur un téléphone Android et un navigateur/ordinateur Windows après configuration. L’utilisateur vérifie et envoie le message lui-même.

### Choix de passerelle et compte marchand

- **Décision provisoire du rapport :** conserver le code YengaPay, mais maintenir les renouvellements/paiements manuels tant qu’aucun sandbox marchand n’est vérifié. PayDunya est le candidat alternatif le mieux documenté pour Orange Money + Moov BF; aucune bascule n’est autorisée.
- **Intervention du représentant légal :** demander des offres/confirmations écrites sur éligibilité Burkina Faso, opérateurs activés, frais, règlement, remboursements, KYC/KYB et délais pour YengaPay et PayDunya. Flutterwave couvre publiquement Orange/Mobicash BF; les rails Burkina 221 Pay sont contradictoires entre leurs propres docs.
- **Étape suivante :** créer un compte marchand et transmettre les identifiants Sandbox uniquement dans le coffre de secrets de l’hébergeur après validation commerciale; ne pas communiquer de clé dans le chat. L’intégration réelle attendra cette validation.

## Interventions nécessaires après validation locale — 3 novembre 2026

1. **Android / tests appareil :** connecter un appareil de test ou démarrer un émulateur configuré, puis valider installation, connexion, invitations, synchronisation hors ligne et WhatsApp. L'APK Debug local existe; aucun appareil n'était détecté (`adb devices -l` vide).
2. **Supabase staging :** fournir un projet staging distinct de production, avec accès opérateur via CLI/coffre local. Après sauvegarde vérifiée, les migrations pourront être appliquées à staging puis les tests PostgreSQL 17, Auth, RLS, isolation inter-workspaces, concurrence et restauration exécutés. Ne pas transmettre les secrets dans le chat.
3. **GitHub :** La lecture distante Git fonctionne : `origin/main` est au même hash que la base locale. L'accès aux journaux Actions réels reste à rendre disponible (aucun workflow n'a été vérifié sur ce lot). Le lot n'a pas été commité ni poussé; la branche locale `stabilisation/preproduction` est prête à être relue. Une autorisation explicite de commit/push reste requise.
4. **YengaPay :** le représentant légal doit obtenir les accès Sandbox officiels et confirmer le contrat marchand; les secrets seront configurés uniquement dans le coffre serveur. Aucun paiement réel n'a été tenté.
5. **WhatsApp assistance :** le Super Administrateur doit configurer le numéro Business officiel dans GLUCK ONE ADMIN avant un test d'ouverture réel.
6. **Release mobile :** préparer une clé de signature protégée et une procédure de publication seulement après validation des contrôles, sans envoyer la clé privée.

## Reprise PayDunya et accès de préproduction — 3 novembre 2026

1. **PayDunya Sandbox :** dans le coffre de secrets du backend de test, configurer `PAYDUNYA_MASTER_KEY`, `PAYDUNYA_PRIVATE_KEY`, `PAYDUNYA_TOKEN` et `PAYDUNYA_CURRENCY=XOF`. Confirmer dans le tableau de bord que l'application sélectionnée est en mode TEST et que le compte accepte XOF. Ne transmettre aucune clé dans le chat, Git ou un rapport. Le backend de cette branche refuse tout mode autre que `test`.
2. **IPN PayDunya :** après déploiement du backend sur une URL publique HTTPS de staging, renseigner cette URL dans `PAYDUNYA_CALLBACK_URL` et l'enregistrer dans l'application Sandbox PayDunya. Réaliser alors les scénarios client fictif : réussi, refusé, attente, annulation, répétition et montant incorrect. Aujourd'hui aucune URL IPN publique n'existe dans l'environnement et aucun paiement Sandbox n'a été testé.
3. **Supabase :** créer ou désigner un projet distinct de production, confirmer son Project Ref dans le dashboard, sa région, PostgreSQL 17 et ses capacités de sauvegarde. Placer l'accès en coffre local puis communiquer uniquement l'existence du staging; aucune migration distante n'a été appliquée.
4. **GitHub :** après publication autorisée de `stabilisation/preproduction`, consulter le run `quality` dans GitHub Actions et partager son URL ou rattacher la PR pour lecture de diagnostics. Si l'authentification Git Credential Manager échoue, refaire le flux d'authentification navigateur Windows; ne pas envoyer de token ni de mot de passe.
5. **Android :** connecter un appareil Android de test ou démarrer un émulateur puis installer le nouvel APK Debug. Il faut encore valider les parcours réels de connexion, invitation, synchronisation hors ligne et ouverture WhatsApp.

## Mise à jour — actions restantes après CI GitHub — 3 novembre 2026

GitHub est maintenant vérifié pour le commit `6ab7fd27e0af233ce27039f46c3f1bdeee0d94f4` : les runs [#8](https://github.com/Gluck-side/GLUCK-ONE/actions/runs/41690402085) et [#9](https://github.com/Gluck-side/GLUCK-ONE/actions/runs/41690410678) sont intégralement réussis; la [PR #1](https://github.com/Gluck-side/GLUCK-ONE/pull/1) reste ouverte et non fusionnée. Les anciennes lignes de ce document qui indiquent que le push, l'accès aux runs ou l'autorisation de publication restent à obtenir sont historiques et ne décrivent plus l'état courant.

Actions humaines restantes, sans fournir de secret dans le chat :

1. **GitHub — revue :** examiner la PR #1; toute fusion dans `main` exige une autorisation séparée.
2. **Supabase — staging :** créer/désigner un projet distinct de production, rendre disponible son accès via le coffre/CLI local, puis autoriser séparément l'application des migrations sur staging après sauvegarde vérifiée.
3. **PayDunya — Sandbox :** configurer les clés Sandbox dans le coffre du backend de staging, confirmer l'acceptation de XOF, puis déclarer une URL IPN HTTPS lorsque le backend staging sera disponible. Aucun test de paiement n'a encore eu lieu.
4. **Android — E2E :** connecter un appareil de test ou démarrer un émulateur pour valider les parcours réels.

## Interventions restantes — préproduction — 3 novembre 2026

1. Confirmer si le projet Supabase `GLUCK-ONE`, ref `ajdjswrdgcorthyedljo`, est staging; sinon désigner un projet distinct et confirmer son ref.
2. Après confirmation et autorisation distincte, vérifier backup/restauration, appliquer les migrations staging et tester Auth, RLS, rôles et isolation.
3. Configurer `DATABASE_URL`, les paramètres Supabase/Auth et clés PayDunya Sandbox dans le coffre serveur; confirmer XOF.
4. Après publication du backend staging HTTPS, déclarer et tester l’IPN Sandbox.
5. Un AVD API 37 est disponible et le smoke test Android est réussi. Après préparation du staging, exécuter les parcours E2E connexion, workspace, abonnement, paiement Sandbox et reconnexion.
6. Examiner PR #1; aucune fusion dans `main` n’est incluse.
Ne transmettre aucun secret dans le chat.

## Intervention ciblée — application des migrations staging — 3 novembre 2026

La mission jointe désigne explicitement `GLUCK-ONE` (`ajdjswrdgcorthyedljo`) comme staging, et les contrôles en lecture seule ont confirmé 0 table publique, 0 migration, 0 utilisateur Auth et 0 bucket/objet Storage. Cependant, l’auto-review a bloqué l’application DDL car une confirmation directe de cette opération précise n’était pas établie. Je n’ai pas essayé de contourner ce blocage.

Action à confirmer dans la conversation : autoriser l’application sur ce seul projet staging de la séquence de migrations locales GLUCK ONE, notamment le schéma initial, la révocation EXECUTE de `public.rls_auto_enable()` et la nouvelle table `payment_provider_settings`. Cela modifiera le schéma distant. Après cette confirmation, l’étape suivante est exécuter les migrations dans l’ordre et vérifier la liste de migrations, RLS/advisories, Auth et tests d’isolation. Aucun secret n’est requis dans le chat; aucune base de production n’est concernée.

## Intervention groupée actuelle — 4 novembre 2026

Les anciennes demandes de création du staging et d’autorisation des migrations sont historiques : le staging désigné et son schéma existent maintenant. La liste unique des interventions encore utiles est également dans [RAPPORT_FINAL_PREPARATION_GLUCk_ONE.md](../RAPPORT_FINAL_PREPARATION_GLUCk_ONE.md).

1. **Supabase CLI / poste Windows :** exécuter `npx --yes supabase@3.0.0 login` dans un terminal Windows local et entrer le PAT uniquement à l’invite locale. Rendre ensuite disponible à la CLI locale le mot de passe DB du seul projet `ajdjswrdgcorthyedljo`, via le prompt sécurisé de `supabase link`. Ne jamais transmettre les valeurs dans le chat, un rapport, une commande enregistrée ou Git. Codex reprendra la comparaison, `migration repair`, puis la vérification du ledger; pas de `db push` tant que les versions ne concordent pas.
2. **Supabase staging / test Auth :** préparer des utilisateurs et workspaces de test contrôlés, sans compte de client réel. Après connexion du backend staging, Codex exécutera les tests complets de refus admin, RLS, isolation, rôles, invitations/quotas concurrentes.
3. **Supabase / sauvegarde :** confirmer la politique de sauvegarde incluse au projet et convenir d’un exercice de restauration sur une copie isolée de staging.
4. **Backend staging / PayDunya :** déposer les identifiants Sandbox uniquement dans le coffre serveur, confirmer XOF et configurer une URL HTTPS publique pour IPN. Aucun secret ne doit être partagé avec Codex.
5. **Commerce :** décider le quota DISCOVERY et si le propriétaire compte dans cette limite. Les quotas BASIC 2, STANDARD 5 et COMPLET 10 sont déjà définis.
6. **Support :** configurer le vrai numéro WhatsApp Business depuis la console Super Administrateur.
7. **Plateformes :** prévoir un appareil Android/émulateur et un poste Windows pour les tests connectés après disponibilité du backend staging.
8. **GitHub :** examiner la PR #1 et sa CI mise à jour; fusion, production et ouverture commerciale nécessitent une décision distincte.

Ne communiquer aucun mot de passe, PAT, clé privée ou donnée bancaire dans le chat.

## Liste unique actualisée avant préproduction commerciale — 4 novembre 2026

Cette liste remplace les étapes PayDunya devenues historiques ci-dessus; les interventions GitHub, Supabase et plateforme encore ouvertes sont regroupées ici. Les clés et mots de passe restent dans les consoles locales/sécurisées, jamais dans le chat.

1. **PayDunya Business — formalités marchandes :** le représentant habilité termine ou confirme l’activation du compte et les exigences commerciales/KYC, les conditions de règlement, la devise XOF et les méthodes effectivement activées. Résultat attendu : accès marchand Sandbox confirmé et liste des méthodes disponible dans le compte.
2. **Hébergement backend de staging — secrets Sandbox et URL IPN :** après confirmation du marchand, saisir les identifiants Sandbox dans le coffre de l’hébergement, configurer l’URL IPN HTTPS publique et les URLs de retour/annulation de staging. Ne pas transmettre les secrets à Codex. Ensuite Codex reprend la vérification de configuration, les essais réseau et le rapprochement des notifications.
3. **PayDunya Sandbox — essai contrôlé :** avec un compte client fictif, réaliser un scénario réussi et un échec/annulation. Examiner la référence, les statuts, les notifications et l’abonnement dans la Salle de Supercontrôle. Aucun paiement Live.
4. **Supabase CLI sur le poste Windows :** authentifier `npx --yes supabase@3.0.0 login` à l’invite interactive locale, puis rendre le mot de passe DB staging accessible uniquement au prompt sécurisé de la CLI. Codex peut alors aligner officiellement le ledger déjà identifié, vérifier le staging et exécuter les tests Auth/RLS; ne pas copier le mot de passe ici.
5. **Supabase staging — validation opérationnelle :** créer des comptes/workspaces de test distincts et confirmer la politique de sauvegarde. Après la vérification de l’alignement, Codex exécutera tests d’isolation, rôles, invitations/quotas concurrentes et exercice de restauration sur une copie staging isolée.
6. **GitHub — PR #1 :** examiner la PR vers `main` après le run CI sur le commit final. La fusion et la publication commerciale restent une décision du propriétaire.
7. **Décisions et plateformes :** définir le quota DISCOVERY encore non spécifié; configurer le numéro WhatsApp Business officiel si l’assistance doit être ouverte; prévoir appareil Android et poste Windows pour les parcours connectés finaux.
8. **Activation Live conditionnelle — autorisation reçue le 9 novembre :** l’utilisateur autorise l’activation après atteinte des critères de mise en marché. Le mode Live reste désactivé jusqu’à la validation staging, au contrôle marchand Sandbox, à la signature des artefacts et à la décision de publication. Aucune clé Live n’est préparée ni enregistrée ici.

Il n’est pas possible de garantir que toutes les futures interventions seront limitées à la Salle de Supercontrôle : la validation du compte marchand, le coffre de secrets de l’hébergement, l’authentification locale de la CLI et la décision de fusion relèvent de consoles ou d’actions humaines externes.


## Mise à jour après vérification CI — 4 novembre 2026

Le contrôle CI ne nécessite plus d'action humaine : le run `quality` [#23](https://github.com/Gluck-side/GLUCK-ONE/actions/runs/41793803676) a réussi sur le HEAD `d1847ecefeb0aa064d0f236e6f0c9a0824666e4d`; les quatre jobs Python, Admin, Flutter et Gitleaks sont verts. La PR #1 reste à examiner par le propriétaire et n'a pas été fusionnée. Les actions Supabase, marchand PayDunya, appareils et quota DISCOVERY listées ci-dessus restent ouvertes; elles ne peuvent pas toutes être remplacées par une action dans la Salle de Supercontrôle.


## État CI final — 4 novembre 2026

Aucune action humaine ne reste requise pour la CI du code/test candidat : le run [quality #27](https://github.com/Gluck-side/GLUCK-ONE/actions/runs/41799122249) est vert sur `ffb5cf0a051a4511735b01ad10e06417ad2c766e`. La revue et la fusion éventuelle de la PR #1 restent une décision du propriétaire. Les accès Supabase staging, les formalités et l’essai Sandbox PayDunya, les tests sur appareils et les validations commerciales exigent toujours des actions hors de la Salle de Supercontrôle.
# Actions propriétaire requises avant publication — 7 novembre 2026

1. **Isoler le backend Render de staging.** Le connecteur Render confirme un unique service `GLUCK-ONE` sur `stabilisation/preproduction`, avec auto-déploiement, dans l’environnement Production. Le propriétaire a confirmé que `DATABASE_URL` vise le projet staging `sytvjinzmrjrrmztufsd`; cette liaison expose donc le schéma staging au service classé Production. Créer et vérifier un service Render staging indépendant; ne pas modifier le service existant.
2. **Créer un vrai service Render staging séparé.** Lier le service staging uniquement au projet Supabase `GLUCK-ONE-STAGING`; un nom de branche ou un environnement Production Render ne constitue pas une isolation.
3. **Signer les versions de distribution.** Fournir/configurer le keystore Android de publication dans le coffre CI local/protégé (`ANDROID_KEYSTORE_PATH`, alias et mots de passe), reconstruire et vérifier APK/AAB signés. Les artefacts compilés dans cette reprise sont non signés. Définir aussi la méthode de distribution ou l’installateur Windows signé.
4. **Valider les appareils réels.** Le smoke test AVD API 37 à 360 dp et 411 dp est passé; il reste à tester la version signée sur des téléphones Android 7+ ARM 32 bits et 64 bits, avec saisie, impression/partage PDF, mode hors ligne, permissions et mise à jour. Tester le dossier/installeur Windows sur un poste propre.
5. **Terminer les essais Sandbox marchands.** Confirmer l’accès marchand PayDunya Sandbox, exécuter paiements réussis/refusés/annulés et rapprochement IPN; vérifier les configurations et clés uniquement dans les coffres des services staging. Garder PayDunya Live désactivé.
6. **Réconcilier le ledger, puis tester staging.** Les 12 migrations déjà enregistrées correspondent aux SQL historiques locaux, mais leurs versions diffèrent; quatre nouvelles migrations — association/tontine, marketplace, index FK et livraison — sont en attente. L’autorisation du propriétaire couvre la réconciliation officielle par CLI v3, le dry-run et leur application au projet `GLUCK-ONE-STAGING` seulement. Le jeton local est actuellement refusé par la CLI; après correction et isolation du backend Render, réaligner uniquement le ledger, puis lancer `db push --dry-run --include-all --remote=sytvjinzmrjrrmztufsd`. Arrêter si le plan n’annonce pas exactement ces quatre migrations. Tester ensuite Auth, RLS et isolation entre workspaces, cotisations, les deux modes de tontine, partage des bénéfices, synchronisation, renouvellement mensuel/annuel, webhook Sandbox, PDF, Admin et sauvegarde/restauration. Le service Render `GLUCK-ONE` est traité comme Production : aucun déploiement ni test d’écriture ne doit y être fait.
7. **Décision de publication.** Après les validations ci-dessus et un CI vert sur le commit final, examiner/fusionner la PR et préparer fiches Play Store/Windows, politique de confidentialité et conditions commerciales. L’autorisation conditionnelle Live a été donnée le 9 novembre; les paiements réels restent désactivés jusque-là.

Le checkout local et la CI épinglent maintenant Python 3.14.10, y compris dans la racine configurée du backend Render. Aucun déploiement n’a été lancé; la validation de cette épingle sur Render doit attendre un service staging séparé.

## Mise à jour staging Render — 8 novembre 2026

Un Blueprint dédié est préparé dans `render.staging.yaml`. Pour l’utiliser, créer un nouveau Blueprint/service en sélectionnant explicitement ce fichier, puis saisir uniquement les valeurs de `GLUCK-ONE-STAGING` et l’origine CORS staging. La configuration n’est pas déployée, ne contient aucun secret et ne lance pas les migrations. Le service `GLUCK-ONE` classé Production n’a pas été modifié. Après création, vérifier l’URL du projet Supabase configuré, `/health`, puis `/ready` seulement après réconciliation/application autorisée des migrations.

## Revalidation technique — 9 novembre 2026

Le connecteur Render a été utilisé en lecture seule : il renvoie un unique service `GLUCK-ONE`, branche `stabilisation/preproduction`, auto-déploiement actif; dernier déploiement déclaré réussi le 7 novembre. Il n’expose pas la `DATABASE_URL` ni sa cible. Les GET `/health` et `/ready` ont expiré après 20 secondes et aucun log de requête correspondant n’apparaît; on ne sait pas si les demandes sont arrivées à l’application. Le propriétaire doit confirmer dans le tableau de bord si la base pointe vers le ref `sytvjinzmrjrrmztufsd`; aucun secret ne doit être envoyé dans le chat. D’ici là, considérer le service comme Production et ne pas appliquer les migrations staging autorisées.

Flutter `analyze` est propre, les deux tests responsive ciblés passent, et le smoke AVD API 37 à 360/411 dp a validé l’ouverture du tableau de bord et de l’abonnement. L’APK/AAB Release reconstruits et le dossier Windows Release restent non signés. Le mode Live reste désactivé malgré l’autorisation conditionnelle reçue le 9 novembre.


## État consolidé — 10 novembre 2026

- La planification Render a proposé un nouveau service staging sur le plan Free, isolé et sans auto-déploiement; le plan est visible à https://dashboard.render.com/blueprint/exs-dbpmchcipgvc7385psvg/sync/exe-dbpmchkipgvc7385ptg0. L’action prévue est uniquement `CreateService`; cinq valeurs staging doivent être saisies dans le coffre Render. Le Blueprint n’a pas été approuvé : aucun service n’a été créé, et `GLUCK-ONE` n’a pas été modifié. Free implique un arrêt après 15 minutes d’inactivité et un redémarrage pouvant prendre environ une minute; Render réserve cette offre aux essais/staging, pas à la production commerciale ([limites Free](https://render.com/docs/free)).
- Pour l’approuver dans Render, il faut d’abord revoir ce plan. Ensuite, appliquer uniquement si le service proposé reste séparé, en région Frankfurt, en plan Free, sans auto-déploiement, avec variables de staging seulement; ne fournir aucun secret à Codex si le propriétaire préfère les saisir directement dans le Dashboard.
- La tentative de dry-run Supabase 3.1.0 ciblait explicitement `sytvjinzmrjrrmztufsd` et s’est arrêtée avant toute connexion distante : le PAT local est rejeté pour son format. Le propriétaire doit remplacer sa valeur locale par le jeton complet et valide, limité au projet `GLUCK-ONE-STAGING`; ne pas transmettre le jeton ni mot de passe dans le chat. Après reprise, réparer le ledger uniquement via la CLI officielle, lancer `db push --dry-run --include-all --remote=sytvjinzmrjrrmztufsd`, puis s’arrêter si la liste diffère des quatre migrations attendues. Aucune réparation ou migration n’a été faite.
- La CI `quality` #57 sur `d30faedcece87184d42315b40c8349ce0eec7c20` est verte pour Flutter, backend Python, administration web, Gitleaks et les compilations Android APK/AAB et Windows. Les artefacts Android restent non signés. La PR #3 reste ouverte et non fusionnée.
- Production et paiements réels n’ont pas été modifiés ni activés.


## État réel après approbation Render — 10 novembre 2026

Le propriétaire a approuvé le plan exact de création du service de staging isolé. Render a créé `gluck-one-staging-j6pr` dans Frankfurt, plan Free, branche `feature/gluck-one-domain-tools`, auto-déploiement désactivé, URL https://gluck-one-staging-j6pr.onrender.com. Le service Render existant `GLUCK-ONE` est inchangé.

- `/health` répond `{"status":"ok"}`. `/ready` répond `{"detail":{"status":"not_ready","database":"schema_incomplete"}}`; le service démarre, mais le schéma métier n’est pas encore prêt.
- Il reste à configurer ou valider uniquement dans Render les cinq variables staging : `DATABASE_URL`, `SUPABASE_URL`, `SUPABASE_JWT_ISSUER`, `SUPABASE_SERVICE_ROLE_KEY`, `CORS_ORIGINS`. Les valeurs secrètes restent dans le Dashboard, jamais dans le chat.
- Le dry-run Supabase n’a toujours pas atteint le projet : la CLI 3.1.0 rejette le format du PAT présent dans `C:\\Gluck_One\\GLUCK_ONE\\supabase\\.env.local`. Aucun ledger repair ni migration distante n’a été exécuté. Remplacer localement le PAT par un jeton scoped au seul projet `sytvjinzmrjrrmztufsd`, avec la permission Database Read-write requise pour le login temporaire de la CLI; saisir le jeton complet sur la machine uniquement et ne jamais le coller dans le chat. Supabase indique que les tokens scoped créés dans le Dashboard commencent par `sbp_fc` ([guide PAT](https://supabase.com/docs/guides/platform/personal-access-tokens); [permission de login CLI](https://supabase.com/docs/reference/api/v1-create-login-role)).
- Après réception du « prêt » du propriétaire, vérifier silencieusement la variable, reprendre le dry-run sur la référence staging explicite, examiner son plan, et arrêter si autre chose que les quatre migrations prévues apparaît. L’autorisation existante couvre l’application staging uniquement après ce contrôle.
- La production, le service Render historique et les paiements Live restent intacts.
