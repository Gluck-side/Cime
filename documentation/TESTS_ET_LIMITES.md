# Audit des fonctionnalités et limites — 1 novembre 2026

Les statuts ci-dessous distinguent le backend, les écrans réellement présents et le niveau de vérification. Une route API ou un écran de démonstration seul ne signifie pas qu’un parcours marchand complet est prêt pour la production.

## Fonctionnalités métier

| Fonction | Statut | État vérifié |
|---|---|---|
| Produits et stocks | Partiellement opérationnelle | API de création/lecture/modification, ajustements tracés et stock mis à jour à la vente. L’application crée et liste les produits; elle ne propose pas encore modifier/archiver/ajuster le stock ni l’écran d’alertes. |
| Ventes et crédit initial | Partiellement opérationnelle | Saisie locale d’une vente à un seul produit, contrôle du stock, paiement reçu et client/échéance si crédit. L’API backend accepte les ventes et plusieurs lignes. Pas d’encaissement ultérieur d’une créance, d’annulation ni de retour. |
| Achats | Partiellement opérationnelle | API backend et synchronisation prennent en charge les achats; aucun écran d’achat dans l’application Flutter. |
| Dépenses | Partiellement opérationnelle | Saisie locale, file d’envoi et API. La catégorisation est actuellement limitée et aucun export n’est disponible. |
| Clients et fournisseurs | Partiellement opérationnelle | Le nom est attaché à une vente à crédit ou à un achat; aucun répertoire, fiche, historique ou CRUD dédié. |
| Dettes et créances | Partiellement opérationnelle | Le montant de crédit initial et le total des créances du jour sont calculés; aucun paiement ultérieur ou échéancier complet. |
| Bénéfice | Partiellement opérationnelle | Marge et bénéfice journaliers estimés à partir des coûts connus et dépenses saisies. Ce calcul n’est ni un bilan ni une clôture de caisse. |
| Clôture de caisse | Non implémentée | Pas de sessions de caisse, solde d’ouverture, rapprochement ou clôture. |
| Alertes de stock et d’échéance | Non implémentées | Un seuil de stock est enregistré; il n’y a pas de notification ou de liste d’alertes/échéances. |
| Factures et reçus PDF | Non implémentés | Pas de génération de facture ou de reçu PDF. |
| Rapports PDF, Excel, CSV | Non implémentés | Flutter affiche un résumé local simple; il n’exporte pas ces formats. Le backend fournit un résumé quotidien, pas un système complet de rapports. |
| Sauvegarde/restauration | Partiellement opérationnelle | Procédure manuelle documentée pour SQLite et PostgreSQL. Pas de fonction intégrée, script de sauvegarde vérifié ou restauration testée sur une vraie base. |
| Fonctionnement hors ligne | Partiellement opérationnel | Base SQLite locale distincte par compte et file d’envoi pour produits, ventes et dépenses; le résumé reste local. |
| Synchronisation | Partiellement opérationnelle | Push idempotent côté API, reprises, rejets et conflits journalisés. Le client Flutter ne réalise pas le pull des données serveur et ne présente pas d’outil de résolution de conflits. |
| Employés et rôles | Partiellement opérationnelle | Rôles d’administration backend stockés en base et contrôle d’accès testés. Pas de gestion d’équipe/comptes employés par commerçant dans le client. |
| Démonstration en français | Partiellement opérationnelle | Le mode démo et l’interface actuelle sont en français. Pas de parcours d’onboarding guidé. Le mode démo ne prouve pas la connexion Supabase. |
| Assistance WhatsApp Business | Non implémentée | Aucun lien conversationnel, webhook ou gestion de modèles WhatsApp dans les applications. |
| Abonnements et quotas | Partiellement opérationnels | Plans, limites et statut côté backend; Admin peut lister/modifier les plans et activer un abonnement. Le client Flutter ne présente pas le parcours de souscription/paiement complet. |

## Paiements et administration

| Parcours | Statut | État vérifié |
|---|---|---|
| YengaPay | Partiellement opérationnel | Le backend crée une intention, valide la signature HMAC du webhook, la référence, l’identifiant fournisseur, le montant et XOF; un webhook déjà vérifié est traité comme doublon. L’intégration n’a pas été testée contre un vrai compte/sandbox marchand; gestion de concurrence, retries et format réel restent à confirmer. |
| Paiement manuel | Partiellement opérationnel | Admin enregistre une activation avec formule, montant, référence unique et justification, puis audite la mutation. Pas de soumission de preuve par le client ni de pièce jointe; le marchand doit confirmer la référence par un canal externe. Aucune activation de paiement n’a été exécutée dans cette reprise. |
| Carte bancaire | Non implémentée | Aucun fournisseur ni flux carte. |
| Administration web | Partiellement opérationnelle | Connexion Supabase et appels backend pour aperçu, plans, comptes, paiements, activation manuelle et réinitialisation de PIN. Build vérifié; aucun compte réel disponible pour test de session. |
| Journal d’audit | Partiellement opérationnel | Les mutations sensibles écrivent dans `admin_audit_log`; l’interface Admin ne propose pas encore de lecture du journal. |
| Réglages YengaPay/WhatsApp | Partiellement opérationnels / non implémentés | YengaPay est configuré par variables serveur, sans écran Admin. WhatsApp n’est pas intégré. |
| Changement du PIN temporaire | À corriger avant mise en production | La réinitialisation Admin marque `must_change_pin`; l’application ne force pas encore le changement de PIN. Ne pas traiter cette action comme un cycle complet de récupération de compte. |

## Sécurité, données et validation

- Le backend valide les JWT Supabase (JWKS par défaut), lit le rôle depuis le profil en base, filtre les données métier par utilisateur et met les politiques RLS dans la migration SQL. Les tests couvrent authentification, autorisations et plusieurs mutations Admin.
- Les clés serveur sont lues depuis l’environnement et typées `SecretStr`; aucune clé réelle n’a été intégrée aux sources ou aux bundles de cette reprise. Le frontend web utilise une clé publique Supabase configurée au build.
- L’application Android et Windows est compilée sans constantes Supabase/API réelles : elle démarre en mode démo. L’exécution sur AVD vérifie l’ouverture du client, pas une connexion au backend.
- Android APK et AAB sont signés avec la clé de débogage; un certificat de publication distinct est requis. Windows a été testé comme dossier Release portable, pas comme installateur signé.
- Aucun test contre une base Supabase réelle, restauration, transaction réelle, webhook marchand réel, test de charge, audit de sécurité externe ou appareil physique n’a été effectué.
- Résultats de tests locaux : analyse Flutter sans remarque; 2 tests Flutter; 56 tests backend avec un avertissement de dépréciation Starlette; build TypeScript/Vite réussi; builds Android APK/AAB et Windows réussis. Voir `RAPPORT_TESTS.md`.

## Étapes avant production

Voir `INTERVENTIONS_HUMAINES.md` pour les comptes, clés privées, signature, packaging et validations humaines requis. L’API et le bundle Admin ne sont pas déployés sur Internet par ce dépôt.

## Revalidation du 2 novembre 2026

Statut du backend mis à jour : **73 tests réussis** après ajout des contrôles du plafond de crédits, de la confirmation d’assistant, du rapprochement paiement/abonnement, des montants YengaPay exacts, des erreurs transport indéterminées et de la configuration minimale de production. Une alerte Starlette/AnyIO de dépréciation reste présente. Ces tests sont locaux et ne changent pas les limites d’intégration ci-dessus.

Le tableau comparatif détaillé avec la présentation V2 se trouve dans `COMPARAISON_PRESENTATION_V2_ET_ETAT_REEL.md`. Les statuts des fonctions ne doivent pas être augmentés sur la seule base des tests API : un parcours complet accessible aux commerçants et une intégration de production n’ont pas été vérifiés.
