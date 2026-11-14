# Politique de confidentialité CIME — projet de travail

> **BROUILLON — version 2026-11-12-draft-0.2 — NON VALIDÉ JURIDIQUEMENT — NE PAS PUBLIER**
> Cette note décrit l’architecture visible dans le dépôt; elle ne constitue pas une déclaration de conformité. L’identité du responsable, les prestataires d’hébergement, les durées de conservation, les pays de traitement et les formalités applicables doivent être confirmés avant toute commercialisation.

## 1. Responsable et contact

Responsable de traitement envisagé : **[[publisherName]] ([[publisherCapacity]])**, **[[publisherAddress]]**. Contact pour les données personnelles et les demandes de droits : **[[publisherEmail]]**. Ces valeurs sont modifiables dans la configuration juridique de CIME. Le rôle exact de l’éditeur et de chaque entreprise cliente doit être analysé pour chaque traitement.

## 2. Données traitées selon les fonctions utilisées

CIME peut traiter :

- des informations de compte et d’authentification traitées par Supabase Auth (par exemple numéro utilisé comme identifiant, identifiant de compte et jetons de session conservés par les composants techniques) ;
- des données commerciales saisies par l’utilisateur, notamment produits, prix, ventes, achats, dépenses, inventaire, clients, fournisseurs, dettes et créances ;
- des informations d’espace de travail, membres, rôles, invitations et abonnements ;
- des références et statuts de transactions nécessaires à leur suivi, sans stocker de données complètes de carte bancaire ;
- des informations techniques minimales nécessaires à la sécurité, au diagnostic et à la synchronisation, selon les journaux effectivement activés.

La base SQLite de l’application peut conserver des données sur l’appareil. Les données synchronisées sont traitées par le backend et la base PostgreSQL/Supabase selon la configuration de l’environnement. Cette description doit être rapprochée des réglages réels et des journaux de production avant publication.

## 3. Finalités et bases à confirmer

Les finalités envisagées comprennent la création et la sécurisation du compte, l’exécution des fonctions de gestion demandées, le partage autorisé dans les espaces, la synchronisation, la gestion des abonnements/paiements, l’assistance et la prévention des abus. La base juridique applicable à chaque finalité (exécution du service, obligation légale, consentement ou autre fondement admis) doit être documentée par le responsable et validée pour les pays concernés. L’acceptation des conditions d’utilisation ne vaut pas consentement universel à tout traitement.

## 4. Destinataires et prestataires

Les données peuvent être accessibles, selon la fonction et les habilitations, à l’utilisateur, aux membres autorisés de son espace, à l’éditeur pour l’assistance et l’exploitation, à l’hébergeur/backend et à Supabase pour les fonctions configurées, et à PayDunya pour les opérations de paiement effectivement initiées. Les noms des hébergeurs, régions, sous-traitants, contrats, durées et mesures applicables doivent être renseignés après vérification de l’environnement utilisé. Aucune clé secrète ne doit être stockée dans le client mobile, le frontend web ou le dépôt.

## 5. Transferts et hébergement

La localisation des serveurs et les transferts hors du Burkina Faso ne sont pas confirmés par ce dépôt. Avant lancement, cartographier les lieux de traitement, vérifier les garanties contractuelles et les formalités requises auprès de l’autorité compétente. La Commission de l’Informatique et des Libertés (CIL) a publié en septembre 2026 la loi burkinabè n°037-2026/ALP relative aux données personnelles ainsi qu’une loi organique sur le nouvel organe de régulation; les anciennes pages de la CIL citant la loi de 2021 ne suffisent donc pas à conclure sur les règles actuellement applicables. Une revue juridique et une vérification directe des textes et procédures en vigueur sont obligatoires.

## 6. Durées de conservation

Les durées exactes par catégorie (compte, historique commercial, facturation, acceptations juridiques, sécurité et réclamations) ne sont pas encore définies dans une politique validée. Elles doivent être fixées en fonction des finalités, obligations légales applicables et droits des personnes. L’historique d’acceptation doit conserver les versions et dates nécessaires à la preuve, sans collecte superflue comme une adresse IP, sauf justification juridique et technique approuvée.

## 7. Sécurité, disponibilité et sauvegardes

Le code prévoit des contrôles d’authentification backend et des permissions d’espace; leur efficacité en production doit être validée sur l’environnement de lancement. Aucun système de sauvegarde/restauration CIME n’est déclaré opérationnel sans exercice concluant. Les mécanismes du fournisseur d’hébergement ne constituent pas automatiquement une sauvegarde exploitable par l’éditeur. L’application peut contenir des copies locales; les utilisateurs doivent protéger leur appareil et définir leur propre conservation jusqu’à mise en place d’une procédure vérifiée.

En cas d’incident, les rôles, délais d’escalade, notification aux personnes et notification à l’autorité doivent être formalisés selon la loi applicable. Aucun délai réglementaire n’est affirmé dans ce brouillon.

## 8. Droits et demandes

Les personnes pourront demander l’accès, la rectification, l’opposition, l’effacement ou exercer les autres droits applicables auprès de **[contact officiel à compléter]**, sous réserve des conditions et exceptions prévues par la loi. La procédure de vérification d’identité, les délais, les réponses et l’escalade auprès de l’autorité compétente doivent être définis avant publication. Une demande ne doit pas être envoyée avec un mot de passe, PIN ou jeton.

## 9. Enfants, données sensibles et données client

CIME est conçu pour la gestion d’activité; aucune finalité visant les enfants ni aucun traitement de données sensibles n’est annoncé. Les utilisateurs doivent éviter de saisir des données personnelles non nécessaires concernant des clients ou fournisseurs et les informer de leurs propres pratiques lorsqu’ils déterminent les finalités du traitement. Toute fonction nouvelle impliquant des données sensibles doit faire l’objet d’une analyse juridique et de sécurité préalable.

## 10. Réclamations et mise à jour

Contact : **[coordonnées de réclamation à compléter]**. Le droit de contacter directement l’autorité de protection des données compétente doit rester préservé. La version, date d’entrée en vigueur et changements substantiels seront affichés dans l’application. La politique sera révisée après validation de l’identité du responsable, du schéma réel d’hébergement et des textes en vigueur.

### Références officielles consultées

- CIL Burkina Faso, liste des lois et décrets : https://cil.bf/?page_id=1017
- Assemblée législative du peuple, annonce de l’adoption de la loi sur les données personnelles le 3 août 2026 : https://www.assembleenationale.bf/pleniere
