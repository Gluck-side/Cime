# Comparaison du projet au document officiel de présentation V2

**Date de contrôle : 2 novembre 2026**  
**Référence :** `GLUCK_ONE_Document_de_presentation_V2.docx` fourni par le propriétaire. Le contenu a été extrait du DOCX pour comparaison. Le rendu visuel complet du document n’a pas pu être contrôlé : LibreOffice/`soffice` n’est pas installé sur cet hôte.

## Résumé

Le dépôt fournit une base d’application, un backend et une administration, mais plusieurs éléments décrits comme objectifs MVP dans la présentation ne sont pas disponibles dans un parcours complet côté commerçant. Le texte de présentation distingue explicitement les fonctions de vision/feuille de route des fonctions MVP et demande de ne présenter comme disponibles que celles qui ont été développées et testées. En conséquence, ce rapport ne traite pas les fonctions de feuille de route comme des fonctions livrées.

| Engagement ou fonction mentionné dans la présentation | Statut | Comparaison avec les preuves du projet |
|---|---|---|
| Catalogue produits avec informations et suivi de stock | PARTIEL | API de produits, mouvements et ajustements, interface Flutter de création/liste et décrémentation à la vente. Pas d’interface complète d’édition, d’archivage, d’ajustement, ni d’alertes de stock. |
| Ventes comptant et différées | PARTIEL | Création de ventes mono-produit dans l’app; le backend accepte plusieurs lignes et crédits initiaux. Aucun règlement ultérieur, remboursement, annulation ou retour complet dans l’app. Le plafond de crédits ouverts est maintenant contrôlé côté backend. |
| Achats, dépenses et suivi de rentabilité | PARTIEL | Dépenses accessibles dans l’app; achats présents dans le backend, sans parcours d’achat Flutter complet. Résumés et bénéfices sont indicatifs, non une comptabilité réglementaire; règles d’arrondi et rapprochement restent à valider avec un comptable. |
| Résumés jour/semaine/mois et graphiques/classements | PARTIEL | Résumé backend et calculs locaux simples présents. Les graphiques, classements et limites de période ne sont pas tous exposés dans une interface marchande et vérifiés de bout en bout. |
| Clients, fournisseurs, créances et dettes simples | PARTIEL | Noms liés aux opérations et crédit initial; pas de répertoire client/fournisseur ni de règlement/échéancier complet des dettes. |
| Rapports PDF/image et factures/reçus | NON VALIDÉ | Aucun parcours complet d’export PDF/image, facture ou reçu dans l’application n’a été prouvé. Les fonctions déclarées dans les plans ne doivent pas être présentées comme livrées. |
| Fonctionnement hors ligne et synchronisation | PARTIEL | SQLite et file d’envoi locale pour produits, ventes et dépenses. Pas de synchronisation descendante ni d’interface complète de résolution de conflits. |
| Assistant vocal avec proposition puis confirmation | PARTIEL | Parseur backend déterministe et routes de proposition/confirmation; contrôle de formule ajouté aux deux routes. L’application mobile ne présente pas de parcours vocal marchand prouvé; l’usage de minutes vocales par formule reste non contrôlé. |
| Plans et limites (produits, opérations, crédits) | PARTIEL | Contrôles backend présents; le plafond de crédits ouverts a été ajouté pendant cet audit. Les minutes vocales et plusieurs fonctions annoncées par plan restent incomplètement appliquées ou non livrées en interface. |
| Connexion par numéro/PIN et récupération | PARTIEL | Authentification Supabase présente; parcours de changement obligatoire du PIN temporaire après réinitialisation non imposé dans l’app. Récupération et révocation doivent être validées sur le vrai projet. |
| Administration minimale et protection des données | PARTIEL | Administration web et rôles côté backend présents. L’accès distant, MFA, RLS, journaux, rotation de secrets et opérations réelles ne sont pas validés; les données commerciales ne sont pas prouvées comme isolées sur un vrai projet Supabase. |
| Sauvegarde, restauration et continuité | NON VALIDÉ | Procédures documentées, aucun exercice de sauvegarde/restauration sur une infrastructure réelle réalisé. |
| Pilote de 5 à 10 commerçants | INTERVENTION HUMAINE | La présentation le propose; aucun pilote réel ni retour commerçant n’est documenté dans les preuves examinées. |
| Application Android avec identité officielle | PARTIEL | Icône officielle et libellé GLUCK ONE vérifiés dans la fiche Android App info d’un AVD. Installation réussie. Le lanceur Pixel a affiché une alerte ANR; le tiroir d’applications n’est donc pas validé sur ce contrôle. |
| Windows, iOS et macOS | PARTIEL | Build Windows portable vérifié. Les catalogues d’icônes iOS/macOS existent, mais aucun build/essai Apple n’a été réalisé faute de macOS/Xcode. Windows n’a pas d’installateur signé validé. |

## Identité visuelle

L’image principale incluse dans le document DOCX (`word/media/image1.png`) et `gluck_one_app/assets/logo.png` ont la même somme SHA-256 : `9EA97FE7F67C1625CBB1671DA41E6B0538E6685A6EFC79E0F61D6D4B50699DC2`. C’est une preuve d’identité binaire, pas seulement une ressemblance visuelle. Les icônes générées reprennent le symbole officiel sans redessiner le logo. Le document présente le logo comme proposition principale retenue et prévoit encore des déclinaisons vectorielles/print : aucun fichier vectoriel maître n’a été retrouvé dans les éléments inspectés; la préparation print reste ouverte.

## Écarts qui bloquent la promesse commerciale

Ne pas annoncer comme disponibles dans la première version : gestion complète des dettes, remboursements/annulations, achats dans l’application, factures/reçus PDF, exports, alertes, synchronisation bidirectionnelle, assistant vocal mobile, sauvegarde intégrée, fonctions iOS/macOS. Le contenu commercial doit distinguer fonctions livrées, fonctions en pilote et feuille de route. Les indicateurs financiers sont des rapports de gestion et ne constituent ni une certification ni une comptabilité réglementaire.

## Éléments humains nécessaires

Un pilote avec commerçants, les règles d’acceptation métier, les validations d’un comptable et d’un juriste, les comptes/projets réels, l’accès sandbox YengaPay, les signatures de distribution, et les essais sur appareils physiques/Apple nécessitent les interventions du propriétaire. La checklist unique reste dans `INTERVENTIONS_HUMAINES.md`.
