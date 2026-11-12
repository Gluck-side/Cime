# Site institutionnel Cime

Vitrine statique, FAQ, assistance, informations légales et portail de téléchargement. Le site ne contient ni l’application complète, ni l’API, ni les binaires Android/Windows. Le portail redirige vers un stockage externe de versions publiées.

## Préversion locale

Le site reste volontairement non indexé et marqué comme préproduction. robots.txt interdit l’indexation; les mentions, conditions et politique de confidentialité sont des brouillons. Aucun domaine ni site public n’est configuré par ce dépôt.

Pour l’aperçu, lancer un serveur statique depuis ce dossier, par exemple avec Python sur le port 8080, puis ouvrir l’adresse locale correspondante. Les pages juridiques chargent leurs brouillons Markdown; aucun formulaire ni service tiers n’est appelé.

## Identité et informations juridiques

site-config.json centralise la marque, le sous-titre, le nom/capacité de l’éditeur, les contacts et l’état de publication. Les coordonnées non renseignées restent des champs à compléter. L’identité par défaut est Emmanuel Bénaja Yempabou TINDANO, personne physique; valider le statut, l’adresse, les identifiants et les obligations avant publication. La marque Cime ne dépend pas d’une société particulière.

Les documents de conditions et de confidentialité sont configurables depuis la salle de contrôle de l’application. Les copies statiques du site servent à l’aperçu et doivent être synchronisées avec les versions approuvées avant toute ouverture publique.

## Portail de téléchargement

downloads.json est le manifeste des versions. Le portail n’affiche un lien que si une entrée est publiée et contient une version, un nom de fichier, une URL HTTPS externe, une empreinte SHA-256 de 64 caractères et une signature dont l’état est vérifié. Les binaires ne doivent pas être copiés dans le dossier du site. Héberger les paquets dans une release GitHub ou un stockage de livraison contrôlé, puis mettre à jour les URL et métadonnées du manifeste après vérification des fichiers signés.

La configuration actuelle ne publie aucun binaire. Les builds locaux non signés et les paquets de démonstration ne doivent pas être proposés aux clients.

## Avant toute publication publique

1. Faire valider les conditions, la politique de confidentialité, les mentions, les tarifs, les paiements et la procédure de réclamation par l’éditeur et son conseil.
2. Compléter l’identité et les coordonnées dans site-config.json; vérifier les pays servis, l’hébergeur, le domaine et les prestataires.
3. Publier seulement des builds signés, testés et identifiés par version; valider les empreintes SHA-256 et la signature avant d’ouvrir les liens.
4. Remplacer le statut de préproduction, retirer noindex et mettre à jour robots.txt seulement après approbation des pages et du domaine.
5. Choisir l’hébergement du site, configurer TLS et vérifier les en-têtes de sécurité. Le fichier _headers n’est pris en charge que par certains hébergeurs.
6. Exécuter les tests du site et vérifier les téléchargements sur mobile et ordinateur.

Les prix montrés sur l’accueil restent des valeurs de prévisualisation basées sur le catalogue backend de staging; ils ne sont pas synchronisés avec la salle de contrôle. Les confirmer avant publication.

## Tests

Depuis la racine du dépôt, exécuter python -m unittest discover -s gluck_one_site/tests -v.
