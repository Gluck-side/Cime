# Analyse du projet GLUCK ONE

## Objet et public

GLUCK ONE vise les petits commerces du Burkina Faso, d’abord à Ouagadougou. Le produit doit rendre ventes, stocks, dépenses, crédits et résultats compréhensibles pour des utilisateurs qui ne sont pas nécessairement à l’aise avec l’écrit. Les montants sont en FCFA entiers; le réseau irrégulier impose une saisie locale sans attente du serveur.

Le document de présentation est une vision produit, pas un état de fonctionnalités livrées. Une fonction ne doit être annoncée comme disponible qu’après réalisation et vérification. Le logo fourni est retenu comme marque centrale; ses couleurs vert profond/croissance et or, avec fond clair, guident les interfaces.

## Périmètre commercial lu dans le document

| Formule | Prix mensuel | Limites et fonctions de départ |
|---|---:|---|
| Découverte | 0 FCFA | 5 produits, 15 opérations/mois, 5 crédits ouverts, 3 jours d’historique visible, résumé du jour, graphique 7 jours, mode hors ligne, 10 minutes vocales/mois |
| Basique | 3 000 FCFA | 25 produits, 150 opérations/mois, 15 crédits ouverts, gestion quotidienne, rapports PDF simples, image partageable, graphiques, top/bas 3, réapprovisionnement, sauvegarde, 60 minutes vocales/mois |
| Standard | 7 500 FCFA | 60 produits, 500 opérations/mois, 25 crédits, alertes et échéances complètes, dettes/créances, PDF détaillé, CSV, analyse, 160 minutes vocales/mois |
| Complet | 15 000 FCFA | 150 produits, 1 500 opérations/mois, 50 crédits, analyse avancée, prévisions indicatives, anomalies, assistant commenté, 300 minutes vocales/mois |

Les compteurs et la matrice d’accès doivent être centralisés et modifiables, pas répétés dans le code client. Une opération créée localement pendant un abonnement valide devra rester synchronisable après expiration. Le retour à Découverte ne doit ni supprimer les données, ni réécrire l’historique.

## Priorités MVP

Le document priorise catalogue et mouvements de stock, ventes et paiements partiels/crédits, achats/dépenses, calculs simples fiables, résumé journalier, saisie hors ligne et synchronisation testable, comptes/sauvegardes, limites Découverte/Basique et administration minimale. Il recommande un pilote auprès de 5 à 10 commerçants avant une ouverture commerciale.

Les recommandations ajoutent inventaire physique, traçabilité des corrections/retours, paiements échelonnés, exports, clôture de caisse et une démo sans données réelles. Famille, agro et élevage sont hors MVP.

## Règles métier retenues

- Le chiffre d’affaires est calculé sur les ventes validées, y compris à crédit. Les encaissements mesurent l’argent effectivement reçu; les deux ne sont pas interchangeables.
- La marge brute est le chiffre d’affaires moins le coût des marchandises vendues. Le bénéfice estimé soustrait les dépenses d’exploitation; il ne représente pas un résultat comptable certifié.
- Le solde de trésorerie est un flux d’encaissements et décaissements enregistrés. Une dette/créance ne devient une entrée/sortie de trésorerie qu’au paiement.
- Les stocks sont des quantités décimales exactes (pour unités fractionnables), les montants des entiers FCFA. Le coût moyen pondéré est recalculé à la réception des achats; sorties, retours et ajustements créent des écritures traçables.
- Les opérations sont des événements immuables identifiés par UUID; une correction est une nouvelle écriture compensatrice. Les mises à jour éditoriales non financières peuvent utiliser une version `updated_at`.
- Les propositions vocales ne créent rien avant confirmation explicite. Les suggestions utilisent des données observées; un échantillon insuffisant est signalé.
- Les droits sont contrôlés côté serveur. Découverte donne accès au mode hors ligne; les règles de plan ne bloquent pas la conservation locale.

## Écarts et décisions

1. Le précédent cadrage technique demandait de démarrer avec Basique et n’avait pas de formule gratuite. Le document de présentation précise Découverte et ses quotas. Cette analyse prend le document V2 comme référence produit; la configuration sera centralisée.
2. Le document fixe « 10 min » vocales pour Découverte et 60/160/300 minutes payantes. Ce sont des valeurs de départ à valider au pilote, pas une promesse d’usage illimité.
3. Le document cite parfois Wave, parfois les opérateurs burkinabè Orange, Moov, Telecel, Coris et Sank. Les paiements manuels resteront configurables; YengaPay se limitera aux opérateurs/environnements documentés et autorisés au compte marchand.
4. YengaPay est optionnel, pas une condition du MVP. Sa documentation actuelle décrit API REST, checkout hébergé, sandbox, création PaymentIntent et webhook signé HMAC-SHA256. Aucun compte marchand ni secret n’a été fourni; l’intégration restera désactivée par défaut jusqu’à configuration et essai sandbox.
5. L’email technique et le PIN à 6 chiffres évitent le SMS, mais rendent le secret peu robuste et la récupération fragile. L’API ne reçoit ni ne conserve le PIN; une limitation des essais par identité est à définir avant lancement.
6. La compilation des trois composants installables dépasse les outils présents : Flutter, Dart, Java, Android SDK, Gradle et npm ne sont pas trouvés. Les sources peuvent être préparées, mais Android, Windows et le build web ne sont pas vérifiables ici.

## Architecture proposée

```text
gluck_one_app/       Flutter Android/Windows, SQLite, file d’attente hors ligne
gluck_one_admin/     React + TypeScript, interface web indépendante
gluck_one_backend/   FastAPI, PostgreSQL/Supabase, JWT, droits, rapports, paiements
database/            Migrations, fonctions et politiques RLS
documentation/       Architecture, installation, usage, confidentialité, tests
deployment/          Modèles de configuration et exécution locale
scripts/             Commandes de développement et contrôles
```

Le backend est l’autorité pour identité, rôles, abonnements, paiements, limites, opérations synchronisées et indicateurs. SQLite est l’autorité de saisie hors ligne sur l’appareil; la synchronisation append-only rapproche les événements. La connexion SQL du service peut contourner RLS; chaque route filtre donc aussi par utilisateur.

## Limites d’accès

Aucun compte Supabase, compte administrateur, numéro de paiement, compte YengaPay, secret webhook, clé de signature ou hébergement n’est disponible. Aucune donnée de vrai commerçant n’est utilisée. Compilation Flutter bloquée par l’absence de l’outillage; publication, paiements réels, déploiement public et test sur téléphone nécessitent des comptes/équipements externes.
