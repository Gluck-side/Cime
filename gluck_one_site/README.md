# Site institutionnel CIME

Vitrine statique, FAQ, assistance, informations légales et portail de téléchargement. Le site ne contient ni l’application complète ni l’API. L’APK Android signé est servi depuis `releases/`; l’installation Windows renvoie vers la fiche officielle Microsoft Store.

## Vitrine publique et préversion

La vitrine publique est servie sur `https://cime-vitrine.onrender.com`; le service Render utilise aussi un domaine miroir. Les pages Accueil, FAQ et Assistance sont indexables. Les pages juridiques restent en brouillon non indexé, et le portail de téléchargement reste non indexé tant que des versions vérifiées ne sont pas publiées. Les téléchargements commerciaux et les paiements ne sont pas annoncés comme disponibles.

Pour l’aperçu, lancer un serveur statique depuis ce dossier, par exemple avec Python sur le port 8080, puis ouvrir l’adresse locale correspondante. Les pages juridiques chargent leurs brouillons Markdown; aucun formulaire ni service tiers n’est appelé.

## Identité et informations juridiques

site-config.json centralise la marque, le sous-titre, le nom/capacité de l’éditeur, les contacts et l’état de publication. Les coordonnées non renseignées restent des champs à compléter. L’identité par défaut est Emmanuel Bénaja Yempabou TINDANO, personne physique; valider le statut, l’adresse, les identifiants et les obligations avant publication. La marque CIME ne dépend pas d’une société particulière.

Les documents de conditions et de confidentialité sont configurables depuis la salle de contrôle de l’application. Les copies statiques du site servent à l’aperçu et doivent être synchronisées avec les versions approuvées avant toute ouverture publique.

## Portail de téléchargement

downloads.json est le manifeste des versions. Une entrée Android publiée doit contenir le nom du fichier, l’URL HTTPS, l’empreinte SHA-256 et une signature vérifiée. Une entrée Windows distribuée par Microsoft Store utilise `deliveryMethod: microsoft_store` et doit pointer vers une fiche `apps.microsoft.com/detail/...` en HTTPS; Microsoft gère la signature et l’installation du package Store. Les packages Windows destinés à une installation directe ne doivent être publiés qu’après vérification de leur signature et de leur provenance.

Les builds locaux non signés et les paquets de démonstration ne doivent pas être proposés aux clients.

## Consentement et mesure d’audience

Le site n’a actuellement aucun outil de mesure d’audience configuré. `analyticsMeasurementId` dans `site-config.json` est volontairement vide. Le code ne charge Google Analytics 4 qu’après un consentement explicite et ne le charge jamais si le visiteur refuse ou active le signal Global Privacy Control / Do Not Track. Le choix est conservé dans le stockage local du navigateur. L’identifiant de mesure GA4 est public, mais ne doit jamais être confondu avec une clé secrète. Ajouter un identifiant valide (`G-...`) uniquement après avoir créé la propriété Analytics et confirmé la politique de confidentialité correspondante.

La vitrine n’a pas de formulaire HTML qui transmet des demandes à un serveur. Les liens de contact ouvrent les canaux WhatsApp, téléphone et e-mail; les tests de liens vérifient ces coordonnées. La validation serveur et l’anti-spam côté serveur ne s’appliquent pas tant qu’aucun formulaire avec endpoint n’est mis en place. Ne pas présenter un honeypot client seul comme protection suffisante.

## Build Render

Les services de vitrine doivent exécuter `bash gluck_one_site/render-build.sh` avec `output/cime-public-site` comme dossier publié. Le script copie les pages, la favicon, l’aperçu social, le sitemap et les documents légaux nécessaires, sans publier le dossier de tests ni le README. Le `buildCommand` actuellement enregistré dans Render doit être remplacé sur les deux services vitrine pour inclure les nouveaux fichiers.

Render fournit automatiquement TLS pour les domaines `onrender.com` et redirige les requêtes HTTP vers HTTPS. Le fichier `_headers` documente les en-têtes de sécurité attendus; les sites statiques Render exigent leur configuration dans le tableau **Headers** du Dashboard ou dans un Blueprint lié. Le simple fait de copier `_headers` ne prouve pas que les en-têtes sont servis. Vérifier les en-têtes après publication.

## Avant toute publication publique

1. Faire valider les conditions, la politique de confidentialité, les mentions, les tarifs, les paiements et la procédure de réclamation par l’éditeur et son conseil.
2. Compléter l’identité et les coordonnées dans site-config.json; vérifier les pays servis, l’hébergeur, le domaine et les prestataires.
3. Publier seulement des builds signés, testés et identifiés par version; valider les empreintes SHA-256 et la signature avant d’ouvrir les liens.
4. Finaliser et approuver les documents juridiques; conserver les pages en noindex tant que les mentions et coordonnées sont incomplètes.
5. Ajouter l’identifiant GA4 uniquement après validation du texte de confidentialité et vérifier que le script ne charge rien avant consentement.
6. Configurer les en-têtes depuis Render Dashboard, puis vérifier TLS, les redirections HTTP, les en-têtes, la page 404 et le sitemap sur l’URL publique.
7. Exécuter les tests du site et vérifier les téléchargements sur mobile et ordinateur.

Les prix montrés sur l’accueil restent des valeurs de prévisualisation basées sur le catalogue backend de staging; ils ne sont pas synchronisés avec la salle de contrôle. Les confirmer avant publication.

## Tests

Depuis la racine du dépôt, exécuter python -m unittest discover -s gluck_one_site/tests -v.
