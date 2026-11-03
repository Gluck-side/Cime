# Formules et abonnements

Les prix et quotas de départ reprennent la présentation V2 : Discovery gratuit, Basic 3 000 FCFA, Standard 7 500 FCFA et Complet 15 000 FCFA par mois. Les quotas et fonctionnalités associés figurent dans `ANALYSE_PROJET.md` et dans `app/plans.py`.

Dans GLUCK ONE ADMIN, ouvrez Formules pour modifier prix, capacités et état actif. Les modifications sont contrôlées par le rôle backend et ajoutées au journal d’administration. Dans Utilisateurs, l’action d’activation requiert un code formule, le montant effectivement reçu, une référence de paiement traçable et un motif; le serveur vérifie le tarif minimal, crée l’abonnement et l’audit.

Une activation manuelle ne valide pas un transfert bancaire par elle-même : l’administrateur doit vérifier le paiement auprès de l’opérateur avant de soumettre la référence. L’activation automatisée passe par la vérification du webhook YengaPay. Un compte Super Admin initial doit être promu par une procédure contrôlée dans la base; aucun compte ou mot de passe privilégié n’est préconfiguré.
