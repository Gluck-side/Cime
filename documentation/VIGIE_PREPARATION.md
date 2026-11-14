# VIGIE — préparation de l’assistant CIME

## Identité

Le compagnon de saisie de CIME s’appelle **VIGIE**. Le nom est utilisé dans l’application et dans le centre de contrôle.

## État actuel

La saisie vocale s’appuie sur le service de reconnaissance vocale du système de l’appareil; selon le téléphone et ses réglages, le traitement vocal peut dépendre d’un service du fabricant ou du système. Le texte est analysé par les règles du backend pour proposer une vente, un achat ou une dépense. L’utilisateur vérifie la proposition et confirme séparément l’opération. Aucun modèle d’IA générative ni prestataire d’IA externe n’est actuellement connecté.

Le backend possède maintenant un contrat `VigieProvider` et un adaptateur `LocalRulesProvider`. La réponse est contrôlée par `AssistantProposal` et renvoie le fournisseur actif (`local_rules`, `external: false`). Ce contrat prépare un futur raccordement; il ne choisit, ne configure et n’appelle aucun fournisseur IA.

## Base prévue pour une évolution IA

- Garder tout appel à une IA derrière le backend CIME et un adaptateur indépendant du fournisseur. Le contrat VIGIE est présent, mais seul l’adaptateur local est livré pour le moment.
- Conserver le moteur actuel comme solution de repli. Avant l’ajout d’un sélecteur de fournisseur, prévoir une option serveur désactivée par défaut et un retour automatique au moteur local en cas de panne.
- Utiliser le schéma `AssistantProposal` comme format métier indépendant du fournisseur; rejeter les réponses invalides et empêcher la sélection d’un produit absent du catalogue de l’espace.
- N’envoyer à un fournisseur externe que les informations nécessaires à la demande, après une information claire et un choix de l’utilisateur.
- Exclure par défaut les noms et coordonnées des clients, les numéros de téléphone, les justificatifs, les identifiants de compte, les secrets et l’historique complet des opérations.
- Valider chaque réponse IA contre les schémas métier du serveur; l’IA ne crée ni ne modifie directement une opération.
- Garder les clés du fournisseur sur le serveur, appliquer des délais, limites de taille et de coût, et interdire à l’adaptateur l’accès direct aux outils de paiement, comptes, opérations ou administration.
- Présenter les éléments compris et leurs incertitudes; demander une précision lorsqu’un produit, une quantité, un prix ou une devise manque.
- Exiger la confirmation du commerçant avant l’enregistrement, puis utiliser les mêmes contrôles de permissions, de formule et d’idempotence que les autres opérations.
- Limiter les journaux aux informations de diagnostic nécessaires et éviter de conserver le texte brut lorsqu’il contient des données commerciales.

## Conditions avant activation

Une intégration future nécessite un fournisseur choisi, un examen de ses conditions, des lieux de traitement et de ses coûts, une configuration protégée côté serveur, une décision de conservation, une validation de confidentialité, des tests avec données synthétiques et une autorisation distincte avant tout envoi de données. Il faut aussi vérifier séparément le fonctionnement et le transfert éventuel des données par la reconnaissance vocale du système de chaque appareil. Le mode de démonstration VIGIE fourni avec le prototype affiche un exemple fixe et n’appelle aucun service externe.
