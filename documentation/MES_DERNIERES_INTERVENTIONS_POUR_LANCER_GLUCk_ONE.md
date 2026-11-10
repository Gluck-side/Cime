# MES DERNIÈRES INTERVENTIONS POUR LANCER GLUCK ONE

Cette checklist regroupe les interventions du propriétaire. Aucun mot de passe, code de vérification, jeton privé ou secret ne doit être envoyé dans une conversation ou enregistré dans le dépôt. Les builds présents sont des artefacts de validation non signés pour la distribution.

## 1. GitHub — accès au dépôt et à la CI

- **Plateforme :** [GitHub](https://github.com/) et [secrets GitHub Actions](https://docs.github.com/en/actions/concepts/security/secrets)
- **Action :** ouvrir le dépôt GLUCK ONE correct et confirmer l’organisation, le nom du dépôt, la branche par défaut et les règles de protection. Rétablir un checkout Git dans l’environnement de travail ou reconnecter l’intégration GitHub avec le rôle minimal nécessaire.
- **Informations nécessaires :** URL du dépôt, branche cible, identité du propriétaire et personne autorisée à approuver les changements. Ne pas communiquer de PAT ou jeton en clair.
- **Résultat attendu :** le dépôt et son remote sont vérifiables ; le workflow CI est exécuté sur une branche de travail et ses quatre jobs sont verts.
- **Étape technique suivante :** vérifier le diff puis préparer un commit/PR. La CI utilise les secrets GitHub uniquement s’ils sont explicitement référencés dans le workflow.

## 2. Supabase et hébergement backend — préproduction puis production

- **Plateforme :** [Supabase Dashboard](https://supabase.com/dashboard), [documentation des clés API](https://supabase.com/docs/guides/getting-started/api-keys)
- **Action :** identifier le projet exact de préproduction et confirmer qu’une sauvegarde restaurable existe. Configurer URL, clé publique/publishable et connexion PostgreSQL par les paramètres de l’hébergeur. Les clés `sb_secret`, `service_role`, clés JWT privées et mots de passe DB restent côté serveur, dans le gestionnaire de secrets.
- **Informations nécessaires :** référence du projet, environnement, URL publique, clé publique appropriée, hôte backend et propriétaire de la base. Les secrets ne doivent pas être transmis à Codex.
- **Résultat attendu :** health-check réel réussi sans révéler de secret ; migration et tests RLS réalisés sur préproduction ; séparation démontrée entre deux comptes de test.
- **Étape technique suivante :** vérifier les résultats, effectuer un exercice de restauration, puis présenter le plan de migration de production pour approbation avant toute application.

## 3. Paiements et abonnements — validation commerciale

- **Plateforme :** opérateurs mobile money retenus et écran admin GLUCK ONE
- **Action :** publier les coordonnées officielles du bénéficiaire marchand, définir la preuve acceptable et l’équipe qui rapproche les transactions. Approuver la politique de renouvellement anticipé, prorata, changement de formule, annulation et remboursement.
- **Informations nécessaires :** nom légal du bénéficiaire, canaux réellement acceptés, règles comptables et responsable de vérification. Ne pas envoyer de numéro bancaire ou donnée de paiement ici.
- **Résultat attendu :** instructions affichées avant toute demande de transfert ; une procédure opérateur/admin vérifie montant, devise et référence avant approbation.
- **Étape technique suivante :** configurer le texte et les contrôles commerciaux, puis essayer les transitions sur des demandes de test sans mouvement d’argent. Aucun paiement réel n’a été tenté.

## 4. Android — signature et publication

- **Plateforme :** [Google Play Console](https://play.google.com/console/) et [signature Android/Play App Signing](https://developer.android.com/studio/publish/app-signing)
- **Action :** confirmer le compte développeur, le package Android et le canal de test. Créer ou récupérer l’upload key dans un stockage privé sécurisé ; le build actuel utilise encore la clé debug pour la variante Release.
- **Informations nécessaires :** compte Play Console, identifiant/package retenu, politique de sauvegarde de la clé et responsable de publication. Ne pas envoyer le keystore, son mot de passe ou une clé privée.
- **Résultat attendu :** AAB Release signé avec l’upload key, reçu par le canal de test Play et installable depuis ce canal.
- **Étape technique suivante :** mettre le chemin/alias/mot de passe dans les secrets sécurisés locaux/CI, compiler à nouveau, vérifier la signature et seulement ensuite préparer une soumission publique.

## 5. Windows — choix du canal et signature

- **Plateforme :** [Microsoft Store et options de signature](https://learn.microsoft.com/en-us/windows/apps/package-and-deploy/code-signing-options)
- **Action :** choisir distribution Microsoft Store/MSIX ou téléchargement direct. L’exécutable de validation est non signé ; le dépôt ne contient aucun certificat de publication.
- **Informations nécessaires :** canal, compte éditeur, certificat de signature déjà détenu ou budget à approuver si un achat est requis.
- **Résultat attendu :** paquet signé et installable par le canal retenu. Pour un EXE/MSI envoyé au Store, Microsoft indique que l’éditeur doit le signer ; un paquet MSIX publié par le Store suit un mécanisme différent.
- **Étape technique suivante :** après décision et disponibilité du certificat, configurer la signature dans l’environnement sécurisé et refaire le paquet. Aucun achat de certificat n’a été effectué.

## 6. Propriétaire — décisions produit restantes

- **Plateforme :** GLUCK ONE, toute plateforme
- **Action :** tester la dictée sur les téléphones cibles et préciser les langues prises en charge ; la saisie textuelle/vocale existe déjà, mais les minutes ne sont pas mesurées et ne constituent pas un quota commercial. Nommer le responsable du support, de l’incident sécurité et de la restauration.
- **Informations nécessaires :** appareils et langues de lancement, support publié, disponibilité souhaitée et règles de conservation/restauration des données.
- **Résultat attendu :** fiche commerciale cohérente avec la dictée réellement disponible et procédure humaine documentée.
- **Étape technique suivante :** réaliser un essai de transcription sur appareils réels, puis faire réaliser un contrôle indépendant sur préproduction.

## État avant ces interventions

- **Vérifié localement :** 89 tests backend réussis ; analyse et tests Flutter réussis ; builds locaux APK, AAB, Windows et administration web réussis ; artefacts et sauvegardes datés dans `outputs/` et `backups/`.
- **En attente :** dépôt/remote GitHub, accès à un projet Supabase réel, secrets hébergés, sauvegarde restaurable confirmée, signature de distribution, paramètres marchands et décisions commerciales.
- **Pas une preuve de lancement :** compilation locale, tests SQLite ou présence d’un workflow ne démontrent pas le fonctionnement d’un service distant, les règles RLS déployées ou l’approbation d’un paiement.

Voir aussi [l’audit final des abonnements](ABONNEMENTS_AUDIT_FINAL.md) et [le bilan GitHub/Supabase](MISSION_AUTONOMIE_GITHUB_SUPABASE.md).
