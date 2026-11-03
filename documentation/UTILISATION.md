# Guide d’utilisation GLUCK ONE

## Démarrage

En mode démo, les données restent sur cet appareil et ne sont pas synchronisées. En mode connecté, chaque compte dispose d’un fichier SQLite local distinct; les opérations sont mises en attente puis envoyées au backend lors de la synchronisation.

## Produits et ventes

Ajoutez un produit avec son coût d’achat, son prix de vente, son unité, son stock initial et son seuil d’alerte. Depuis Ventes, choisissez le produit et la quantité. Si le paiement est partiel, indiquez le client et son échéance. Le total et le stock sont calculés à partir des articles saisis. Vérifiez la synchronisation avant de changer d’appareil.

## Résumé

Le chiffre d’affaires correspond au total des ventes, l’argent reçu aux paiements effectivement enregistrés, et les créances à la différence. La marge brute estime ventes moins coût des produits vendus. Le bénéfice estimé retranche ensuite les dépenses enregistrées. La trésorerie nette affichée est un mouvement journalier (encaissements moins dépenses), pas le solde réel de caisse.

## Sauvegarde

La base SQLite est dans le dossier de données de l’application. Fermez l’application avant de copier le fichier `gluck_one_<compte>.sqlite`. La sauvegarde/restauration intégrée et l’export complet ne sont pas encore implémentés; la source de vérité distante en production devra être sauvegardée avec les outils PostgreSQL/Supabase et testée avant mise en service.
