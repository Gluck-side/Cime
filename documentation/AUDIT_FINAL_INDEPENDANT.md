# Audit final indépendant — GLUCK ONE

**Date : 2 novembre 2026** · **Périmètre : revue distincte de la consolidation technique, fondée sur les sources, builds et observations disponibles.** Aucun audit d’organisme tiers ou test d’intrusion n’a eu lieu.

## Conclusion indépendante

Le code existant peut être montré en inspection locale, mais les preuves disponibles ne justifient pas un lancement public ou commercial. Le blocage principal n’est plus la présence d’une icône générique Android : la signature, l’installation AVD, le nom « GLUCK ONE » et l’emblème officiel dans App info ont été observés. Les risques opérationnels et comptables persistent : absence de configuration d’infrastructure de production, tests PostgreSQL/RLS et restauration, signatures de distribution, validations métier et juridiques.

## Méthode

- Comparaison du logo principal de la présentation Word officielle à `assets/logo.png`, et du symbole de la présentation aux ressources d’icône générées.
- Revue des métadonnées Android/Windows/iOS/macOS et de l’intégration des ressources.
- Exécution des tests Flutter/analyse et compilation Android APK/AAB et Windows après changement des icônes.
- Vérification `apksigner`, installation ADB sur AVD API 37, lecture de la fiche Android App info et démarrage de l’application en démo locale.
- Revue des rapports de tests backend/Admin antérieurs, workflow CI, fonctions financières principales, paiement webhook, configurations et interventions non terminées.
- Contrôle local non destructif des services : backend `/health` HTTP 200, Admin HTTP 200. Le script a détecté un backend déjà actif et a évité de le dupliquer ou d’arrêter le processus.

## Risques classés

| Priorité | Risque constaté | Preuve/limite | Décision requise |
|---|---|---|---|
| **P0 — avant données réelles** | Pas d’environnement PostgreSQL/Supabase de production ni preuve RLS inter-comptes | Les 56 tests backend utilisent l’environnement local de test; aucune instance distante disponible | Configurer environnement isolé, tester chaque rôle et l’isolation des profils |
| **P0** | APK/AAB signé debug; Windows sans installateur/signature éditeur | Vérifications locales réussies pour test uniquement | Clés/certificats de distribution créés et sécurisés par le propriétaire |
| **P0** | Paiement non testé contre YengaPay sandbox réel | Endpoint et signature locale sont alignés sur la documentation publique actuelle; aucun accès marchand | Test marchand sandbox + doublon/concurrence sur PostgreSQL |
| **P0** | Validation légale et confidentialité absentes | Aucun avis de juriste ou formalité CIL dans le dossier | Revue locale, textes publics et formalités avant d’utiliser des données personnelles réelles |
| **P0** | Règles métier comptables non approuvées indépendamment | Modèle XOF entier et calculs/tests présents; annulations/remboursements et règlements de dettes incomplets | Rapprochement par comptable, définition des rapports de gestion et limites de présentation |
| **P1 — avant un pilote réel** | Incident de l’AVD Pixel Launcher | Installation et App info vérifiées; le tiroir n’a pas fourni une preuve propre, alerte du lanceur observée | Refaire le contrôle sur appareil Android physique et un AVD sain |
| **P1** | Authentification utilisateur, changement PIN après reset et révocation des sessions à vérifier | La politique d’opération n’est pas validée de bout en bout | Tester parcours de reset/révocation et imposer le changement PIN avant accès réel |
| **P1** | Sauvegarde/restauration, journaux, alertes, rotation des secrets et support non exercés en production | Documentation préparatoire seulement, aucune infrastructure déployée | Désigner propriétaires et réussir un exercice chronométré de restauration/incident |
| **P1** | Performance/capacité inconnues | Aucun test de charge ni mesure d’usage réel | Définir charge cible et mesurer API/base avant toute croissance |
| **P2 — après validation du cœur** | Fonctionnalités financières et opérationnelles incomplètes | Paiement ultérieur des créances, remboursements/annulations complets, exports et clôture manquants | Prioriser avec les commerçants et comptable; éviter de présenter ces fonctions comme disponibles |
| **P2** | Notifications, multi-devise/internationalisation et accessibilité pas évaluées exhaustivement | Pas de push/localisation multi-devise; audit contraste/navigation complet non exécuté | Ne développer que selon besoin validé, avec tests de consentement et d’accessibilité |
| **P2** | iOS/macOS non compilés | Catalogues et métadonnées présents dans les sources; hôte Windows | Construire/signature/installer sur macOS avant offre iOS/macOS |

## Comptabilité, dates et stockage

- Les montants visibles sont exprimés en XOF entiers et quelques calculs de vente ont des tests indépendants. Les tests ne constituent pas une certification comptable. Il reste à vérifier le comportement des remises, opérations annulées, remboursements, paiements partiels, périodes et rapprochements avec un comptable.
- Le backend utilise des dates UTC et le contexte métier burkinabè est UTC sans changement saisonnier; les périodes comptables/règles multi-pays ne sont pas implémentées comme politique configurable. Les montants et modèles restent XOF; une extension devises nécessite une décision de modèle et tests d’arrondi avant implémentation.
- SQLite local, outbox et données de démonstration existent. Le client n’a pas une sauvegarde/restauration utilisateur validée, ni synchronisation descendante complète. Il faut tester effacement/perte appareil et règles de conservation avant usage réel.
- Les indicateurs et bénéfices calculés sont des rapports de gestion. Aucune conformité fiscale/comptable réglementaire ou certification n’est revendiquée.

## Sécurité et qualité

- Webhook YengaPay vérifie HMAC avec comparaison constante, valide le montant/devise/URL de checkout et traite une répétition de façon idempotente; la ligne de paiement est verrouillée sous transaction afin d’éviter une activation concurrente en PostgreSQL. Seuls les tests séquentiels SQLite ont été exécutés; Postgres demeure à valider.
- Gitleaks 8.30.1 : aucun secret détecté dans le périmètre sources/configurations/tests/documents scanné. `pnpm audit --prod` : aucune vulnérabilité connue signalée à la date du contrôle. Actionlint 1.7.12 : workflow valide. `pip-audit`, Bandit, Semgrep, Trivy, ZAP, audit externe et revue des licences complète ne sont pas terminés.
- Le workflow CI a été validé localement, mais aucune exécution GitHub n’est prouvée. La copie de travail n’a pas de métadonnées Git locales utilisables.
- La revue complète des licences/transitivités Python, Dart et JavaScript, des polices et de toutes les ressources redistribuées n’est pas terminée. Vérifier les licences et avis tiers avant une distribution commerciale.
- Vérifier `RAPPORT_TESTS.md` pour la liste exacte des commandes exécutées et les résultats des consolidations précédentes.

## Décision

**Statut : inspection humaine possible avec réserves; préproduction uniquement.** Aucun feu vert pour publication publique, prise de paiement réelle ou utilisation de données commerciales/personnelles réelles tant que les éléments P0 ne sont pas clos et que le pilote sur appareils physiques n’a pas été accepté.

## Mise à jour après corrections ciblées — 2 novembre 2026

Les modifications ont ciblé cinq écarts backend démontrés, après sauvegarde et manifeste SHA-256 : plafond de crédits ouverts, contrôle de formule à la confirmation de l’assistant, lien des paiements manuels à l’abonnement, validation stricte des montants de paiement et état indéterminé des erreurs réseau YengaPay, garde-fous sur quelques paramètres de production. Les tests backend sont passés à **73 réussis** (1 avertissement de dépréciation). Voir `RAPPORT_TESTS.md`.

La comparaison complète des engagements MVP du document officiel avec les écrans/routes disponibles est consignée dans `COMPARAISON_PRESENTATION_V2_ET_ETAT_REEL.md`. Le rendu du document Word n’a pas été contrôlé visuellement faute de LibreOffice; l’extraction OOXML et l’identité binaire du logo ont été vérifiées. Plusieurs éléments MVP restent partiels ou non livrés, notamment règlements de créances, achats dans l’app, exports/factures, alertes, synchronisation descendante, parcours vocal mobile et sauvegarde intégrée.

Le verdict reste **NON VALIDÉ pour la production publique**. Les tests corrigés sont isolés locaux; ils ne fournissent aucune preuve supplémentaire de RLS réelle, d’intégration sandbox, de restauration, de signature de publication ou de validation juridique/comptable. La liste consolidée des actions du propriétaire est `INTERVENTIONS_HUMAINES.md`.

Au dernier contrôle local de cette mission, les ports 8000 et 5173 ne répondaient plus. Aucun serveur n’a été lancé durant cet audit; les réponses HTTP 200 précédemment consignées décrivent l’état lors de la consolidation antérieure seulement.
