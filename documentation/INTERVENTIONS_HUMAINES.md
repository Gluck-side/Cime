# MES DERNIÈRES INTERVENTIONS POUR LANCER GLUCK ONE

GLUCK ONE reste en **préproduction**. Ces étapes demandent des comptes, des décisions métier ou un contrôle réglementaire appartenant au propriétaire du service. Ne transmettez aucun mot de passe, code de validation, secret, clé privée ou donnée bancaire dans le dépôt ou cette conversation. Saisissez les secrets uniquement dans les consoles officielles ou le gestionnaire de secrets d’hébergement.

## 1. Hébergement, base et dépôt

### Supabase — authentification et base distante

- **Lien officiel :** [Supabase Dashboard](https://supabase.com/dashboard)
- **Action :** créer un projet de préproduction, appliquer `gluck_one_backend/database/migrations/0001_initial.sql`, configurer Auth/JWT et vérifier les politiques RLS avec deux comptes de test isolés.
- **Informations nécessaires :** choix du propriétaire du projet, région autorisée pour les données, domaine d’application, règles d’inscription/confirmation et politique de conservation.
- **Résultat attendu :** URL du projet et clé publishable côté client; clé service-role conservée uniquement dans le gestionnaire de secrets backend; test d’accès inter-comptes négatif et restauration d’une sauvegarde testée.
- **Étape suivante :** fournir à l’équipe technique les valeurs non secrètes et configurer les secrets côté hébergeur; effectuer tests API/RLS et parcours de l’application. Ne pas utiliser de données clients réelles à ce stade.

### Hébergement du backend HTTPS

- **Lien officiel :** portail du prestataire choisi (à décider par le propriétaire); aucun fournisseur ni déploiement n’est configuré dans ce dépôt.
- **Action :** choisir l’hébergement, déployer FastAPI derrière HTTPS, relier PostgreSQL/Supabase, configurer CORS, domaines, alertes, sauvegardes, restauration et rotation des secrets.
- **Informations nécessaires :** fournisseur, région, budget/plafond de dépense, domaine DNS, politique de conservation, personnes d’astreinte. Aucun plan payant ne doit être activé avant validation du budget.
- **Résultat attendu :** URL HTTPS de test, health check, logs non sensibles, sauvegardes restaurables et clés séparées entre test et production.
- **Étape suivante :** tests d’intégration et de restauration; ensuite seulement, revue de sécurité et décision de production.

### GitHub — dépôt et CI

- **Lien officiel :** [GitHub](https://github.com/)
- **Action :** ouvrir le dépôt privé prévu [Gluck-side/GLUCK-ONE](https://github.com/Gluck-side/GLUCK-ONE), vérifier les droits, importer/relier les sources de cette copie et exécuter `.github/workflows/ci.yml` sur une branche de travail.
- **Informations nécessaires :** compte organisationnel, droits d’écriture et branche principale choisie. Ne communiquez pas de jeton GitHub en conversation.
- **Résultat attendu :** dépôt accessible, historique/branche vérifiés, workflow vert et revue des alertes de dépendances.
- **Étape suivante :** revue humaine de la pull request avant toute fusion. La copie locale actuelle n’a pas de métadonnées `.git`; aucun push ou commit distant n’est revendiqué.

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
- **Étape suivante :** installer depuis le canal fermé, vérifier l’icône et les parcours sur appareils physiques; ne passer à la production qu’après approbation produit, juridique et métier. L’APK/AAB local actuel est signé avec la clé de débogage et n’est pas publiable.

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

- **Liens officiels :** [loi burkinabè sur les données personnelles](https://www.an.bf/index.php/loip/143) · [Commission de l’Informatique et des Libertés](https://cil.bf/?page_id=783)
- **Action :** demander à un juriste local d’identifier les formalités applicables, valider base légale, information/consentement, droits des personnes, durées de conservation, sous-traitants et transferts de données; publier politique de confidentialité et conditions d’utilisation.
- **Informations nécessaires :** entité juridique responsable, finalités, catégories de données, prestataires, pays d’hébergement, contact de réclamation et politique de suppression.
- **Résultat attendu :** avis documenté et formalités validées par la personne ou l’autorité compétente. Ce rapport technique ne déclare pas GLUCK ONE conforme, certifié ou autorisé.
- **Étape suivante :** traiter les observations avant d’inscrire de vrais commerçants.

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
