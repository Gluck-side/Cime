# CIME — registre des traitements et inventaire des données

**État :** audit technique de préproduction arrêté au 12 novembre 2026. Il décrit le code et le projet Supabase staging; ce n’est ni une politique publiée ni une validation juridique.

## Résumé exécutif

- CIME traite ou est conçu pour traiter les comptes, coordonnées, membres/employés, noms et contacts de clients/fournisseurs/invités/destinataires, opérations commerciales et financières, place de marché et métadonnées techniques d’authentification/synchronisation.
- Flutter conserve localement des opérations SQLite, puis les synchronise vers l’API FastAPI sur Render et PostgreSQL Supabase. Supabase Auth gère identifiants, confirmation, connexion, récupération et sessions.
- Le staging vérifié est Supabase GLUCK-ONE-STAGING, projet sytvjinzmrjrrmztufsd, région eu-central-1 (Francfort), et Render gluck-one-staging-j6pr, région Frankfurt. Au contrôle du 12 novembre, Auth comptait 0 utilisateur; les 26 tables publiques étaient sans données métier. Seuls les catalogues/configurations contenaient des lignes : 4 offres, 6 types d’espace, 60 permissions et 1 réglage de paiement; le contenu de ces réglages n’a pas été lu.
- Un service Render nommé GLUCK-ONE, marqué Production et situé en Oregon, est présent. Ses secrets, DATABASE_URL et base cible n’ont pas été consultés. La région Supabase et les flux de production sont donc inconnus. Aucune donnée ni configuration de production n’a été modifiée.
- Écarts principaux : aucune durée générale ni purge, pas de suppression de compte dans l’app, SQLite sans chiffrement applicatif explicite, manifeste Android fusionné sans règle de sauvegarde explicite (donc comportement Auto Backup Android par défaut), pas de preuve d’acceptation d’une version des textes légaux, fournisseurs/transferts incomplets à vérifier, 8 tables RLS sans policy et aucun privilège client observé sur ces tables.

## Périmètre et méthode

Audit en lecture seule du checkout GLUCK_ONE_source_checkout, du schéma public et des migrations du seul staging sytvjinzmrjrrmztufsd, des Security Advisors Supabase, et des métadonnées Render. Aucun contenu personnel de production n’a été lu. Les valeurs de secrets Render n’ont pas été affichées ni examinées.

Statuts : **opérationnel dans le code** signifie route/interface/stockage présent, sans prétendre à une validation terrain; **partiel/à valider** signifie réglage ou parcours non confirmé; **prévu/modèle de données** signifie structures déclarées sans preuve d’usage; **absent du périmètre examiné** signifie non trouvé dans ce checkout.

## 1. Registre des traitements

| Traitement / statut | Données et signification | Source, nécessité et stockage | Transmission et accès | Conservation et protections observées |
|---|---|---|---|---|
| **Compte et authentification — parcours présent, configuration à valider** | Supabase Auth : e-mail réel et mot de passe à la création; téléphone facultatif puis vérifié pour la récupération; session/jetons et métadonnées gérés par Auth. `profiles` : `id`, `phone_number`, `full_name`, `role`, `must_change_pin`, `created_at`. | Propriétaire saisit l’adresse et le mot de passe; peut renseigner son nom et lier un téléphone. La création locale d’un compte avec un simple numéro est refusée. `profiles` est dans PostgreSQL; les identifiants sont dans le schéma géré par Supabase Auth. | Flutter et console Admin appellent Auth. Sont codés : confirmation e-mail, connexion, reset e-mail, changement/vérification de téléphone et récupération WhatsApp par OTP. Après validation de l’OTP WhatsApp, l’application ouvre un formulaire de nouveau mot de passe et appelle `auth.updateUser(password)`. Le titulaire voit son profil; le backend traite les données; les rôles Admin et Super Admin voient nom/téléphone dans certaines vues. | Configuration Auth/WhatsApp, fournisseur d’envoi et parcours complet en staging non validés. Pas de purge GLUCK ni suppression de compte dans l’app. Session persistée par le SDK; le code GLUCK ne configure pas de coffre de jetons dédié. Supabase Auth journalise les événements; IP/agent utilisateur ne sont présents que selon l’événement/la session et la configuration. |
| **Employés, rôles et espaces — opérationnel, invitation partiellement manuelle** | workspaces : nom/type/propriétaire/créateur/dates. workspace_members : user_id, rôle, statut, invitation, dates. workspace_role_permissions : permission_key/allowed. workspace_invitations : e-mail ou téléphone cible, target_key, rôle, token_hash, statut, expiration, émetteur/acceptant. | Propriétaire/gestionnaires créent espaces, invitent et changent les rôles. Le point d’entrée courant InvitationCreate demande un téléphone; le modèle admet aussi email, sans envoi e-mail/SMS implémenté dans le flux examiné. Code d’invitation partagé manuellement. | PostgreSQL via Render. Membres avec les permissions requises voient rôles/invitations de leur espace; admin voit des statistiques et certaines données des espaces/propriétaires. | expires_at est défini; expiration/révocation change le statut sans preuve de purge. Jeton brut remplacé en base par token_hash. Backend contrôle rôle et espace. |
| **Produits, ventes, achats, stock, dépenses et PDF — opérationnel; multi-appareil réel à valider** | Produits/prix/stock; sales.customer_name, dates, montant total/payé, méthode; lignes sale_items; purchases.supplier_name et lignes; mouvements de stock/notes; dépenses/libellés/notes. Montants entiers utilisés comme FCFA/XOF. | Commerçant/employé autorisé saisit dans Flutter. Client/fournisseur sont des champs libres, pas de fiches centrales dédiées. SQLite local; push/pull via /api/v1/sync vers PostgreSQL. | Appareil → Render API → Supabase PostgreSQL via DATABASE_URL. Permissions d’espace telles que sales.read, expenses.write, stock.read. Les écrans admin ne listent pas toutes les ventes; un accès DB serveur privilégié peut toutefois lire les données. | Pas de durée générale. Produit peut être archivé; transactions gardées par défaut. Routes et permissions scoppent par workspace. SQLite sans chiffrement applicatif explicite. |
| **Outils de domaines — API/écrans présents, aucun dossier staging** | workspace_domain_records.data est un JSON validé par type : foyer, contact/devis, association/cotisation/tontine/bénéfices, agriculture, élevage, restaurant, hébergement, import-export et livraison. Peut contenir nom, téléphone, e-mail, adresse, valeur déclarée, notes, paiements. | Propriétaire/employé autorisé. JSON requis, champs requis variables selon record_type. Stocké en PostgreSQL; pas de table locale domaine trouvée, parcours dépend du réseau/API. | Render puis PostgreSQL. Accès selon workspace.read et permissions de gestion; certains domaines soumis au forfait. | archived/dates/revision existent; archiver ne supprime pas. Notes libres peuvent recueillir du contenu personnel inattendu. |
| **Place de marché — routes et écran présents, aucune donnée staging** | `marketplace_business_profiles`: nom public, catégorie, description et offre de services. `marketplace_listings`: annonces produit/service. Conversations: espaces vendeur/acheteur, utilisateur acheteur, sujet. Messages: texte, auteur, date. | Utilisateur inscrit renseigne profil, annonces et messages depuis Flutter. Les profils/annonces sont prévus pour être visibles par les utilisateurs connectés d’autres espaces; la messagerie est réservée aux participants. | Render et PostgreSQL; les routes contrôlent l’espace, l’annonce et les participants. Pas de réseau social externe identifié dans ce code. | Pas de durée de conservation ni de modération/signalement/suppression de message identifié. Pause/retrait d’annonce n’efface pas son historique. Pas de policy RLS explicite sur ces quatre tables en staging; la protection au travers de l’API dépend donc des contrôles serveur. |
| **Abonnement/paiement — catalogue opérationnel; Sandbox de staging, Live de production non vérifié** | subscriptions : user/workspace, formule/état/dates/grâce/snapshot. subscription_payments : montant, méthode, référence, formule/durée, token fournisseur/URL checkout/statut/validateur/dates. Pas de champ carte bancaire GLUCK identifié. | Client choisit formule; serveur calcule et enregistre pending; prestataire héberge checkout. Requête PayDunya transmet montant, description/store et custom_data : gluck_reference, gluck_workspace_id, gluck_plan_code, gluck_months, gluck_currency. Le code n’envoie pas nom/e-mail/téléphone client dans la création de facture. | Flutter → Render → PayDunya Sandbox dans le staging vérifié; confirmation/webhook → Render → PostgreSQL. Admin peut voir nom/téléphone, espace, montant, référence, statut. PayDunya reçoit ce que le payeur fournit à son propre checkout. | Pas de purge GLUCK. provider_payment_id et checkout_url sont conservés; protéger et ne pas journaliser. Le code comporte des garde-fous et une autorisation distincte pour Live, mais les secrets et la configuration de production n’ont pas été inspectés; cet audit n’a initié aucun paiement réel. |
| **Assistance et textes juridiques — partiel/opérationnel** | `platform_settings.support_whatsapp_number`, `legal_terms_fr`, `legal_privacy_fr`; `admin_audit_log.old_value/new_value` peut conserver le texte intégral avant/après. Le message préparé contient le nom de l’espace, le sujet et le texte saisi par l’utilisateur. | Super Admin saisit le numéro public ou les textes. Aucun ticket/message support n’est conservé par l’API; l’utilisateur doit confirmer l’envoi dans WhatsApp. | Endpoint public renvoie le numéro; l’application ouvre WhatsApp avec un lien `wa.me`. Les textes sont renvoyés par `/legal-documents/{kind}`; la lecture est Admin, l’édition Super Admin. | Pas de purge d’audit, ni preuve d’acceptation d’une version par compte. |
| **Voix et saisie assistée — opérationnelle par le système, traitement métier partiel, pas de LLM** | Audio dicté traité par le moteur vocal du système; transcription; texte libre; contexte de produits; proposition vente/achat/dépense, quantité, prix et ambiguïtés. `assistant.py` applique des règles déterministes et rapproche les produits. | L’utilisateur choisit le micro ou le clavier. La dictée dure au plus 45 secondes dans ce parcours. Le texte est envoyé à `/api/v1/assistant/parse`; la réponse indique une proposition non enregistrée. Une opération n’est créée qu’après confirmation par une route métier. | Le service de reconnaissance Android peut transmettre l’audio à un serveur distant; moteur et pays dépendent du téléphone. GLUCK envoie le texte et les données de catalogue nécessaires à Render; aucun fichier audio n’est téléversé par le code examiné. | Texte de parsing non persisté par cette route avant confirmation; le moteur vocal peut traiter l’audio. Après confirmation, les champs deviennent une vente, un achat ou une dépense. |
| **Stockage local, préférences, session et PDF — présent** | SQLite `gluck_one_<scope>.sqlite`; cache `workspace_<userId>.json` (espace, rôle, permissions; sans jeton); `display_preference.txt`; `app_language.txt`; session gérée par Supabase Flutter; PDF contenant notamment ventes, dates, dépenses et parfois nom client. | Opérations saisies localement; préférences choisies; jetons gérés par le SDK. Fichiers sous le répertoire de support de l’application. PDF créé sur l’appareil par le plugin `printing`. | SQLite/outbox reste sur l’appareil jusqu’à synchronisation. PDF ne quitte GLUCK que si l’utilisateur le partage/imprime vers une cible qu’il choisit. Les sauvegardes Android, si actives sur l’appareil, peuvent transférer les fichiers sauvegardables vers Google Drive ou un transfert appareil-à-appareil. | Pas de fonction d’effacement global local repérée. Le manifeste Android fusionné de release cible API 36 mais ne fixe ni `android:allowBackup` ni `dataExtractionRules`; le défaut Android `allowBackup=true` s’applique. SQLite sans chiffrement applicatif GLUCK explicite. |

## 2. Données personnelles observées ou prévues

Marqueur schéma public : * non nullable; ? nullable. Nullable ne signifie pas toujours facultatif pour une route. Les valeurs avec défaut ou générées (ID, rôle, dates, états, calculs) sont attribuées par GLUCK/la base; le propriétaire ou un employé autorisé saisit les données métier. Dans le JSON métier, les marqueurs ci-dessous indiquent les règles Pydantic. Toutes les données du schéma public sont persistées dans PostgreSQL via l’API, sauf la sous-partie explicitement signalée comme stockée hors ligne dans SQLite. Les rôles/permissions déterminent l’accès; les flux externes correspondants figurent aux sections 5–6.

| Personne / données | Nom exact et statut | Qui renseigne; stockage/transmission | Accès, conservation, protection |
|---|---|---|---|
| Propriétaire de compte | auth.users.email, identifiant Auth, mot de passe géré par Supabase; profiles.id, phone_number?, full_name?, role*, must_change_pin*, created_at*. E-mail/mot de passe requis à l’inscription neuve; téléphone/nom facultatifs au modèle. Staging : zéro compte. | Propriétaire → Supabase Auth; profile créé/utilisé par Render/PostgreSQL. | Titulaire, Supabase, backend; admin voit nom/téléphone dans certaines vues. Mot de passe absent de profiles et routes métier. Suppression/rétention GLUCK non définies. |
| Employés | workspace_members.user_id/role/status/invited_by/joined_at; workspace_invitations.email?/phone_number?/target_key/token_hash/expires_at. Invitation actuellement par téléphone; e-mail présent au modèle, sans flux d’envoi confirmé. | Gestionnaire crée; employé répond au code; PostgreSQL. | Membres autorisés et admin selon route. Statut removed ne supprime ni compte ni historique; jeton haché, expiration stockée. |
| Clients | sales.customer_name?; BusinessContact.display_name*, company_name?, phone_number?, email?, notes?; BusinessQuote.customer_name*; HospitalityReservation.guest_name*, guest_contact?; DeliveryOrder.customer_name*, customer_phone*, pickup_address*, delivery_address*. Utilisables dans les dossiers. Pas de master client dans models.py. | Commerçant/employé renseigne des données de tiers; stockage local puis API/DB si synchronisées. | Membres autorisés du workspace et fournisseur DB; pas d’échéance purge. Le commerçant doit traiter ses obligations envers les personnes concernées. |
| Fournisseurs/contacts | purchases.supplier_name?; BusinessContact; TradeShipment.origin_country/destination_country; TradeDocument.reference. Nom fournisseur libre facultatif; fiche contact possible, aucun document fichier téléversé par ce schéma. | Commerçant/employé; local puis serveur. | Droits d’achat/gestion; durée non définie. |
| Participants, bénéficiaires, invités, livreurs | AssociationParticipant.display_name*, phone_number?, joined_on?, notes?; AssociationContribution.participant_name*, amount*, paid_on*…; TontinePeriod.recipient_name*; DeliveryOrder.courier_name?, courier_phone?. Présents dans modèles de domaines; aucun transfert d’argent tontine dans l’app. | Propriétaire/gestionnaire/employé; local/API/DB selon la fonction. | Membres autorisés; pas de purge automatique. Données sociales/financières associées à une personne. |
| Connexions et appareils | Supabase session gérée fournisseur; logs Auth peuvent avoir user_id/action/ip_address selon événement/user_agent. Aucune table GLUCK d’appareils, GPS, carnet de contacts, IMEI repérée. JWT en requête; session gérée par SDK. | Supabase Auth/Render/OS reçoivent les métadonnées nécessaires à la connexion. | Rétention fournisseur/plan non inspectée. Backend valide JWT, issuer/audience/signature JWKS; aucune interface GLUCK de gestion globale des sessions trouvée. |
| Support | support_whatsapp_number; texte composé workspaceName/topic/message. Numéro configuré par Super Admin; message libre, non collecté par API. | Envoyé à WhatsApp/Meta uniquement si utilisateur choisit l’envoi. | GLUCK ne stocke pas le ticket; WhatsApp et destinataire peuvent conserver le message. |
| Données sensibles non visées | Aucun champ dédié à la santé humaine, biométrie, pièce d’identité, GPS, carte bancaire complète, carnet d’adresses ou photo n’a été trouvé. `notes`, `description`, `body`, `justification` et certains JSON restent libres; le JSON de tontine et de répartition de bénéfices accepte des champs supplémentaires. | Collecte non intentionnelle possible dans les champs libres, puis local/API/DB. Le profil d’entreprise/les annonces de place de marché sont visibles par d’autres utilisateurs connectés. | Ajouter des consignes contre les secrets, codes OTP et informations sensibles; limiter les champs libres; faire valider les exceptions JSON avant lancement. |

## 3. Données commerciales et financières

| Groupe | Champs exacts principaux | Usage, visibilité et conservation |
|---|---|---|
| products | name*, sku?, category?, unit*, purchase_price*, average_cost*, retail_price*, wholesale_price?, stock_quantity*, alert_threshold*, archived*, user_id*, workspace_id*, created_by?, dates | Inventaire/coûts/prix. Workspace selon products.read/write. Archiver conserve la ligne. |
| sales / sale_items | customer_name?, due_date?, total_amount*, amount_paid*, payment_method*; product_name*, quantity*, unit_price*, unit_cost*, IDs/dates/workspace | Vente, crédit client, calculs de marge. Méthodes espèces, Orange Money, Moov Money, Telecel Money, autre; pas de référence/secret mobile money client dans le modèle. Workspace selon sales.read/write. |
| purchases / purchase_items | supplier_name?, total_amount*, amount_paid*, occurred_at*; product_name*, quantity*, unit_cost*, identifiants | Achats, coûts et dettes. Workspace selon purchases.read/write. Pas de durée. |
| stock_movements / expenses | kind*, quantity_delta*, unit_cost*, note?; label*, category*, amount*, occurred_at*, note? | Ajustements, frais et rapports; notes libres. Droits stock/expenses par espace. |
| subscriptions / subscription_payments | user/workspace, plan, status, dates, grace, snapshot; amount, method, reference, months, provider_payment_id?, checkout_url?, status, verified_by?, created_at | Admin API expose certains champs nominaux et financiers. Pas de purge. Réduire accès aux URL/token de checkout. |
| audit/config/sync | sync_conflicts.operation_id/entity_type/reason/dates/status; admin_audit_log.actor/action/target/justification/old_value/new_value; platform_settings et payment_provider_settings | Trace support/sécurité et contrôle admin. Admin API limité par rôle, mais JSON d’audit peut contenir nom/téléphone ou texte légal complet. Purge non définie. |

### Schéma exact des tables publiques Supabase staging

* = NOT NULL; ? = nullable. Auth interne n’est pas exposé dans cette liste.

- profiles : id*, phone_number?, full_name?, role*, must_change_pin*, created_at*
- products : id*, user_id*, name*, sku?, category?, unit*, purchase_price*, average_cost*, retail_price*, wholesale_price?, stock_quantity*, alert_threshold*, archived*, created_at*, updated_at*, workspace_id*, created_by*
- sales : id*, user_id*, operation_id*, occurred_at*, customer_name?, due_date?, total_amount*, amount_paid*, payment_method*, workspace_id*, created_by*, created_at*
- sale_items : id*, sale_id*, product_id*, product_name*, quantity*, unit_price*, unit_cost*, workspace_id*, created_by*
- purchases : id*, user_id*, operation_id*, supplier_name?, occurred_at*, total_amount*, amount_paid*, workspace_id*, created_by*, created_at*
- purchase_items : id*, purchase_id*, product_id*, product_name*, quantity*, unit_cost*, workspace_id*, created_by*
- stock_movements : id*, user_id*, product_id*, operation_id*, kind*, quantity_delta*, unit_cost*, note?, created_at*, workspace_id*, created_by*
- expenses : id*, user_id*, operation_id*, label*, category*, amount*, occurred_at*, note?, workspace_id*, created_by*, created_at*
- subscription_plans : code*, label*, monthly_price*, max_products*, max_operations_month*, max_open_credits*, history_days*, voice_minutes*, features*, active*, updated_at*, description*, billing_period*, period_months*, sort_order*, promo_price?, promo_starts_at?, promo_ends_at?, archived_at?, max_members?, owner_counts_toward_member_limit?
- subscriptions : id*, user_id*, plan_code*, status*, started_at*, expires_at*, grace_days*, created_at*, workspace_id*, created_by*, plan_snapshot?
- subscription_payments : id*, user_id*, subscription_id?, amount*, payment_method*, reference*, plan_code?, months*, provider_payment_id?, checkout_url?, status*, verified_by?, created_at*, workspace_id*, created_by*, unit_price?, plan_snapshot?
- admin_audit_log : id*, actor_id?, action*, target_id*, justification*, created_at*, workspace_id?, old_value?, new_value?
- sync_conflicts : id*, user_id*, operation_id*, entity_type*, reason*, client_updated_at?, server_updated_at?, status*, created_at*, workspace_id*, created_by*
- workspace_types : code*, label*, enabled*, created_at*
- workspaces : id*, workspace_type*, name*, owner_user_id*, created_by*, created_at*, updated_at*
- workspace_members : id*, workspace_id*, user_id*, role*, status*, invited_by?, joined_at?, created_at*
- workspace_invitations : id*, workspace_id*, invited_by*, email?, phone_number?, role*, token_hash*, status*, expires_at*, accepted_by?, created_at*, target_key*
- workspace_settings : workspace_id*, currency_code*, timezone_name*, locale_code*, settings*, updated_at*
- workspace_role_permissions : role*, permission_key*, allowed*
- platform_settings : key*, value*, updated_by?, updated_at*
- workspace_domain_records : id*, workspace_id*, created_by*, domain*, record_type*, title*, occurred_at?, data*, idempotency_key?, revision*, archived*, created_at*, updated_at*
- payment_provider_settings : id*, provider*, enabled*, updated_by?, updated_at*
- marketplace_listings : id*, workspace_id*, created_by*, title*, description?, category?, unit*, price*, currency_code*, listing_kind*, status*, created_at*, updated_at*
- marketplace_conversations : id*, listing_id?, seller_workspace_id*, buyer_workspace_id*, buyer_user_id*, subject*, created_at*, updated_at*
- marketplace_messages : id*, conversation_id*, sender_workspace_id*, sender_user_id*, body*, created_at*
- marketplace_business_profiles : workspace_id*, public_name*, category?, description?, accepts_service_offers*, updated_at*

### Sens des colonnes et qui les renseigne

Les colonnes exactes et leur nullabilité sont données dans la liste ci-dessus; voici leur sens et leur provenance. `id`, `operation_id`, `created_at`, `updated_at`, `created_by`, `user_id` et `workspace_id` sont généralement générés, hérités de la session ou posés par le backend; ils ne sont pas des champs libres de contact. `role`, `status`, `archived`, les limites de forfait, les snapshots et les valeurs de calcul sont choisis/calculés par GLUCK ou par l’administration selon la route. Le propriétaire/employé autorisé renseigne les noms, contacts, prix, quantités, libellés, dates et notes métier. Le nom du champ ne signifie pas que chaque champ est demandé à chaque parcours : `*` indique seulement la non-nullité SQL et les schémas Pydantic déterminent les champs réellement exigés à la saisie.

| Table(s) | Signification des champs exacts listés ci-dessus |
|---|---|
| `profiles` | `id` relie le profil au compte Auth; `phone_number` et `full_name` sont les coordonnées affichées; `role` contrôle l’administration; `must_change_pin` impose un changement de mot de passe temporaire; `created_at` est système. |
| `workspace_types`, `workspaces`, `workspace_members`, `workspace_role_permissions`, `workspace_settings`, `workspace_invitations` | Catalogues de types/permissions; espaces (nom, type, propriétaire, créateur, dates); membres et leur rôle/état; droits par rôle; devise, fuseau et langue; invitations avec e-mail/téléphone cible, rôle, statut, expiration, émetteur, répondant et empreinte du jeton. Ces données sont fournies par le propriétaire/gestionnaire ou calculées par GLUCK. |
| `products` | Fiche de produit : nom, référence SKU, catégorie, unité, prix d’achat/de revient/de détail/de gros, quantité en stock, seuil d’alerte, archivage et auteur/espace. |
| `sales`, `sale_items` | Vente : client facultatif, échéance de crédit, date, total, montant encaissé, mode de paiement; lignes : produit, quantité, prix de vente et coût unitaire. Les identifiants rattachent les lignes à la vente, au produit, au membre et à l’espace. |
| `purchases`, `purchase_items` | Achat : fournisseur facultatif, date, total et montant payé; lignes : produit, quantité et coût unitaire, rattachées à l’achat, au membre et à l’espace. |
| `stock_movements`, `expenses` | Mouvement : produit, type, variation de quantité, coût, note facultative et date; dépense : libellé, catégorie, montant, date, note éventuelle et auteur/espace. |
| `subscription_plans`, `subscriptions`, `subscription_payments` | Catalogue et plafonds des offres; souscription d’un espace (offre, état, début/expiration, délai de grâce, snapshot); paiement (montant, méthode, référence, durée, prix/snapshot, identifiants et URL checkout PayDunya, état et vérificateur). Les champs `provider_payment_id` et `checkout_url` ne sont pas des numéros de carte. |
| `admin_audit_log`, `sync_conflicts` | Journal : auteur, action, cible, motif, valeurs JSON avant/après, date/espace. Conflit de synchro : utilisateur, opération/entité, raison, dates client/serveur, état et espace. |
| `workspace_domain_records` | Une fiche datée, typée et archivable par espace; `data` contient le contenu métier JSON; `revision` sert au contrôle de concurrence; `idempotency_key` évite les doublons. Le JSON peut contenir des coordonnées, dates, montants, adresses et notes selon le domaine. |
| `marketplace_business_profiles`, `marketplace_listings`, `marketplace_conversations`, `marketplace_messages` | Vitrine professionnelle publique (nom/catégorie/description/services); annonce produit/service (titre, descriptif, catégorie, unité, prix, devise, état); conversation (annonce, vendeur, acheteur, sujet); message (texte, auteur, espace, date). |
| `platform_settings`, `payment_provider_settings` | Paramètres d’exploitation : numéro WhatsApp de support et textes légaux dans `platform_settings.value`; bascule PayDunya, auteur et date dans `payment_provider_settings`. Ne contiennent pas les secrets PayDunya, conservés côté serveur. |

### Champs métier exacts dans workspace_domain_records.data

* = requis par le schéma Pydantic; ? = facultatif/par défaut. La plupart des types interdisent les champs supplémentaires. Exception observée : `association/tontine_period` et `association/profit_distribution` autorisent les extras pour conserver les valeurs calculées; ils peuvent donc aussi recevoir des champs additionnels. `tontine_period` calcule notamment `expected_amount`, `collected_amount`, `payout_amount` et `currency_code`; `profit_distribution` ajoute `reserve_amount`, `distributed_amount` et `allocations` (participant, pourcentage, montant). Ces extras sont stockés dans le JSON.

- family/budget: period_start*, period_end*, category*, planned_amount*, currency_code?, note?
- family/task: category*, due_at?, assigned_member_id?, status?, note?
- business/contact: contact_type*, display_name*, company_name?, phone_number?, email?, notes?
- business/quote: customer_name*, valid_until?, currency_code?, lines*, notes?; quote line: label*, quantity*, unit_price*
- association/participant: display_name*, phone_number?, joined_on?, status?, notes?
- association/contribution: participant_name*, category*, amount*, currency_code?, paid_on*, period_start?, period_end?, cycle_code?, period_number?, note?
- association/tontine_cycle: cycle_code*, mode*, contribution_amount*, currency_code?, frequency?, starts_on*, total_periods*, members*, beneficiary_order?, status?, notes?
- association/tontine_period: cycle_code*, period_number*, recipient_name*, payout_amount?, paid_out_on?, status?, note?
- association/profit_rule: rule_name*, method*, reserve_percentage?, custom_shares*, notes?; share: participant_name*, percentage*
- association/profit_distribution: rule_name*, profit_amount*, currency_code?, occurred_at*, period_start?, period_end?, notes?
- agriculture/plot: area*, area_unit?, soil_type?, water_source?, status?, notes?
- agriculture/crop_cycle: plot_id*, crop*, variety?, sowing_date*, expected_harvest_date?, status?, seed_quantity?, seed_unit?, notes?
- agriculture/farm_activity: crop_cycle_id?, activity_type*, happened_at*, input_category?, input_name?, input_quantity?, input_unit?, cost_amount?, currency_code?, labor_hours?, notes?
- agriculture/harvest: crop_cycle_id*, harvested_at*, quantity*, unit*, grade?, storage_location?, notes?
- livestock/animal: identification?, species_code*, species_name*, breed?, purpose*, sex?, birth_date?, acquired_date?, parent_ids?, status?, notes?
- livestock/poultry_batch: species_code*, species_name?, breed?, purpose*, started_on*, initial_count*, housing_system*, notes?
- livestock/group: species_code*, species_name*, breed?, purpose*, started_on*, initial_count*, housing_system?, notes?
- livestock/hatchery_batch: species_code*, species_name?, breed?, set_on*, expected_hatch_date?, eggs_set*, eggs_fertile*, chicks_hatched*, chicks_dead_on_arrival?, eggs_unhatched?, incubator_reference?, notes?
- livestock/target: animal_id?, group_id?
- livestock/health_observation: observed_at*, signs_observed*, severity?, action_taken?, veterinarian_contacted?, follow_up_at?
- livestock/welfare_check: checked_at*, clean_water_available*, feed_available*, shelter_condition*, space_condition*, distress_signs?, intervention_needed?, action_taken?
- livestock/breeding_event: dam_id*, sire_id?, happened_at*, method?, outcome?, expected_birth_date?, offspring_count?, notes?
- livestock/feed_log: given_at*, feed_name*, quantity*, unit*, notes?
- livestock/production_log: produced_at*, product_type*, quantity*, unit*, notes?
- restaurant/menu_item: category*, price*, currency_code?, allergens?, available?, notes?
- restaurant/recipe: ingredients*, yield_quantity*, yield_unit*, preparation_notes?, allergens?; ingredient: name*, product_id?, quantity*, unit*
- restaurant/service_order: order_type*, status?, table_reference?, lines*, sale_id?, notes?; line: label*, quantity*, unit_price*
- restaurant/food_safety_check: checked_at*, area*, temperature_c?, cleaning_completed*, corrective_action?, notes?
- hospitality/room: room_code*, room_type*, capacity*, nightly_rate*, currency_code?, status?, notes?
- hospitality/reservation: room_id*, guest_name*, guest_contact?, arrival_date*, departure_date*, status?, quoted_total*, currency_code?, notes?
- hospitality/maintenance: room_id?, priority?, status?, reported_at*, issue*, resolution?
- import_export/shipment: direction*, reference*, origin_country*, destination_country*, shipping_method*, incoterm?, currency_code?, declared_value?, status?, departure_date?, expected_arrival_date?, notes?
- import_export/cost: shipment_id*, cost_type*, amount*, currency_code*, exchange_rate_to_xof?, incurred_at*, notes?
- import_export/document: shipment_id*, document_type*, reference*, issued_on?, expires_on?, storage_reference?, notes?
- delivery/order: customer_name*, customer_phone*, pickup_address*, delivery_address*, package_description*, delivery_fee*, currency_code?, status?, scheduled_for?, delivered_at?, courier_name?, courier_phone?, notes?

## 4. Stockage local et synchronisation

SQLite local `gluck_one_<scope>.sqlite` dans `getApplicationSupportDirectory()` :

- products(id, name, sku, category, unit, purchase_price, average_cost, retail_price, wholesale_price, stock_milli, alert_milli, archived, updated_at)
- sales(id, operation_id, occurred_at, total, paid, payment_method, customer, due_date)
- sale_items(id, sale_id, product_id, product_name, quantity_milli, unit_price, unit_cost)
- expenses(id, operation_id, label, category, amount, occurred_at)
- purchases(id, operation_id, occurred_at, total, paid, supplier)
- purchase_items(id, purchase_id, product_id, product_name, quantity_milli, unit_cost)
- outbox(operation_id, type, created_at, payload, synced)
- sync_state(key, value)
- sync_conflicts(operation_id, entity_type, reason, status)

outbox.payload peut contenir le nom du client/fournisseur et les montants des opérations en attente. WorkspaceCache écrit workspace_<userId>.json avec espace/rôle/permissions; il ne contient pas le jeton selon le code. Préférences locales : display_preference.txt et app_language.txt.

La synchro envoie un JWT Bearer et X-Workspace-ID à l’API. Les erreurs de conflit gardent identifiant d’opération, type, raison et statut. Le backend contrôle JWT, espace et permission. Les URL Render/Supabase sont HTTPS dans la configuration; vérifier l’URL effective injectée dans chaque binaire de lancement.

Le PDF est construit sur appareil. Un rapport peut contenir nom du client, ventes, méthodes de paiement, dépenses, agrégats de revenus/marges et dates. Si l’utilisateur partage/imprime le PDF, le destinataire choisi reçoit ces données hors du contrôle de l’API GLUCK.

## 5. Cartographie des flux

1. Commerçant/employé → Flutter Android/Windows → SQLite local et outbox.
2. Flutter ↔ Supabase Auth : e-mail, mot de passe, téléphone/OTP, session; Render valide les JWT via JWKS.
3. Flutter → Render API : JWT + workspace + opération; Render → PostgreSQL Supabase via DATABASE_URL.
4. Dictée → moteur vocal de l’OS (fournisseur/pays inconnus, audio potentiellement transmis); texte → Render parser; sauvegarde métier seulement après confirmation.
5. Abonnement → Render → PayDunya Sandbox avec montant, référence/workspace/formule/durée/devise; retour/confirmation signée → Render → PostgreSQL.
6. WhatsApp support et PDF : quittent GLUCK uniquement si l’utilisateur choisit d’envoyer/partager.
7. Navigateur admin → Supabase Auth puis API Render avec jeton.

Le site vitrine statique n’est pas publié sur Render dans l’état observé. `gluck_one_site/site-config.json` expose sur le site, si celui-ci est publié, `publisherName`, `publisherCapacity`, `publisherAddress`, `publisherEmail` et `supportWhatsApp`; le fichier contient le nom de l’éditeur personne physique, alors que l’adresse, l’e-mail et le WhatsApp y sont `null`. Aucun outil d’analyse ni formulaire collecteur trouvé dans les assets du site.

## 6. Prestataires et transferts

| Prestataire | Données/usage | Pays/région connue | Conservation/état/inconnues |
|---|---|---|---|
| **Supabase staging** | Auth, identifiants, sessions, PostgreSQL métier, JWKS, sauvegardes si plan/fonction activés. | Projet `sytvjinzmrjrrmztufsd`, `eu-central-1` (Francfort, Allemagne). La base principale, Auth et sauvegardes suivent la région choisie; Supabase déclare des traitements hors région pour certaines opérations de compte, support, sécurité, télémétrie et journaux. | 0 utilisateur Auth au contrôle; plan du projet et paramètres/rétention effectifs des journaux/backups non exposés par la vérification. Docs : logs Auth accessibles selon plan (1 jour Free, 7 Pro, 28 Team, 90 Enterprise); backups automatiques quotidiens documentés pour Pro/Team/Enterprise (7/14/30 jours), les projets Free devant organiser leurs propres exports. [Régions](https://supabase.com/docs/guides/platform/regions), [résidence/transferts](https://supabase.com/legal/privacy-resources/data-residency-and-transfers-faq), [logs Auth](https://supabase.com/docs/guides/auth/audit-logs), [backups](https://supabase.com/docs/guides/platform/backups). |
| **Render API/admin staging** | API métier, requêtes HTTP; console Admin statique. | API à Frankfurt, Allemagne; site statique servi par CDN global sans région sélectionnable. | Plan du workspace inconnu. La durée documentée des logs Render varie selon le plan de workspace : 7 jours Hobby, 14 Pro, 30 Scale/Enterprise. Selon le plan, les logs HTTP incluent méthode, code, hôte, chemin et request ID; aucun journal personnalisé des corps métier n’a été trouvé dans le code. [Régions](https://render.com/docs/regions), [logs](https://render.com/docs/logging). |
| **Render GLUCK-ONE (service à traiter comme production)** | Backend susceptible de traiter les requêtes métier; valeurs de configuration et base connectée non inspectées. | Service dans Render Oregon, États-Unis; code sur la branche `stabilisation/preproduction`. | Le service a été laissé intact; impossible de confirmer la région Supabase, l’identité du rôle DB ou la résidence des données qu’il traite. |
| **PayDunya** | À la création de facture, GLUCK envoie le montant, la description de l’offre, le nom boutique et `custom_data` (`gluck_reference`, `gluck_workspace_id`, `gluck_plan_code`, `gluck_months`, `gluck_currency`). GLUCK ne transmet pas explicitement le nom, e-mail ou téléphone de l’abonné dans cette requête; le checkout PayDunya peut les demander au payeur et traite les informations de paiement. | API `app.paydunya.com`; hébergement exact du checkout et des données non établi. La politique publique se réfère à la loi sénégalaise. | Le staging vérifié utilise le chemin Sandbox. L’état de l’environnement Live en production n’a pas été vérifié; cet audit n’a initié aucune transaction réelle. PayDunya déclare conserver les comptes/transactions jusqu’à 10 ans maximum après résiliation du contrat; cette durée appartient au prestataire, pas à GLUCK. Valider le contrat/DPA marchand. [Politique](https://paydunya.com/privacy-policy), [conditions](https://paydunya.com/terms-of-service). |
| **E-mail / SMS / WhatsApp via Supabase Auth** | E-mail de confirmation/reset; numéro et OTP lors de l’association ou de la récupération WhatsApp; statut de session. Après OTP WhatsApp validé, Flutter ouvre la saisie du nouveau mot de passe et appelle `auth.updateUser(password)`. | Projet Supabase en Allemagne pour le staging; sous-traitant d’envoi et pays de remise inconnus, car configuration Auth/SMTP/WhatsApp non consultée. | Auth utilisateur vide sur le staging au contrôle; délivrabilité, paramètres d’envoi, anti-abus et parcours complet non validés. Confirmer les fournisseurs, paramètres et durées avant publication. |
| **Moteur vocal Android/Windows** | Audio prononcé et transcription dans l’interface; seul le texte reconnu est envoyé par GLUCK au parseur métier. | Fournisseur et pays varient selon le moteur installé/configuré sur l’appareil. | La documentation Android indique que SpeechRecognizer est susceptible de diffuser l’audio vers des serveurs distants. [Documentation Android](https://developer.android.com/reference/android/speech/SpeechRecognizer). |
| **WhatsApp / Meta** | Message de support prérempli dans un lien `wa.me` (nom d’espace, sujet, texte libre); envoyé seulement si l’utilisateur confirme dans WhatsApp. Le parcours de récupération demande un OTP via Supabase Auth (canal WhatsApp), puis fait saisir un nouveau mot de passe dans GLUCK. | Services WhatsApp potentiellement internationaux; fournisseur d’OTP exact et configuration Auth non identifiés. | GLUCK ne stocke pas le ticket; WhatsApp et le destinataire peuvent conserver la conversation. L’envoi OTP et le changement de mot de passe restent à valider en staging. |
| **Google / Android Auto Backup** | Copie potentielle des fichiers de données de l’application, notamment cache/SQLite si ces chemins sont inclus par la règle système/appareil. | Google Drive / appareils Android; lieu et durée dépendent du compte et des paramètres utilisateur. | Le manifeste fusionné n’oppose pas `allowBackup` ni règles d’extraction; Android définit `allowBackup=true` par défaut et sauvegarde presque toutes les données. Chiffrement cloud lié à l’écran verrouillé selon version/appareil; transferts appareil-à-appareil peuvent suivre des règles distinctes. [Auto Backup](https://developer.android.com/identity/data/autobackup). |
| **YengaPay — intégration résiduelle** | Helper de création de facture non appelé par les routes de paiement actuelles; webhook historique. Le contrôle de connexion Admin peut envoyer une requête de statut et la clé API/identifiants d’organisation-projet, sans données client. | API sandbox ou live déclarée par configuration; région/hébergement non déduits du code. | Aucun parcours de checkout YengaPay actif identifié. Ne pas le présenter comme fournisseur courant avant vérification des secrets et du compte. |
| **GitHub / CI** | Code source, fichiers de build et tests synthétiques par le dépôt et GitHub Actions; aucun flux runtime de données utilisateur identifié. | Hébergement GitHub, résidence du dépôt non déterminée ici. | Prestataire de développement/déploiement, non destinataire opérationnel des données commerçants selon le code inspecté. |
| **Analytics / IA tiers** | Aucun SDK Analytics, Sentry, Firebase, OpenAI ou appel à API de modèle génératif trouvé. Parseur métier déterministe. | — | Google Play n’est pas encore un flux opérationnel de distribution dans le code inspecté. |

## 7. Sécurité, droits et écarts

### Isolation et RLS

- Les 26 tables publiques du staging ont toutes RLS activé; 22 imposent `FORCE ROW LEVEL SECURITY`, les quatre tables Marketplace n’ont pas ce drapeau.
- Les policies métier principales utilisent private.has_workspace_permission(workspace_id, permission). profiles est limité à soi-même pour lecture et mise à jour de nom. FastAPI contrôle aussi espace actif et permissions.
- Dans les privilèges PostgreSQL du staging, seul `authenticated:SELECT` sur `profiles` a été observé; aucune permission `anon` ou `authenticated` n’a été observée sur les autres tables publiques. Aucun client Flutter/Admin n’appelle la Data API pour lire ces tables directement.
- Security Advisor liste 8 tables « RLS enabled, no policy » : `admin_audit_log`, les quatre tables Marketplace, `payment_provider_settings`, `platform_settings`, `subscription_plans`. Le rôle PostgreSQL `postgres` inspecté a `BYPASSRLS=true`, mais le nom/les privilèges du rôle réellement utilisé par `DATABASE_URL` Render n’ont pas été lus. Il est donc impossible de conclure que RLS protège les requêtes du backend : les barrières d’isolation visibles dans le code sont les scopes workspace et les permissions FastAPI. Valider avec un rôle DB minimal et deux comptes/workspaces synthétiques.
- Métadonnées des policies ne remplacent pas des tests négatifs d’isolation et de rôles.

### Secrets et accès admin

- Client Flutter/Admin utilise clé Supabase publishable et Auth; ne jamais mettre service_role, DATABASE_URL ou clés PayDunya/YengaPay dans un binaire/dépôt.
- Les paramètres backend déclarent les secrets via SecretStr; valeurs Render non examinées. Vérification JWT par JWKS, issuer/audience/expiration.
- Les routes `AdminProfile` autorisent les rôles `admin` et `super_admin` à consulter la liste globale des comptes (nom/téléphone/rôle/date), espaces/propriétaires, abonnements, paiements et journal d’audit; elles autorisent aussi certains changements, dont reset du mot de passe/PIN, approbation/refus de paiement et activation manuelle. `SuperAdminProfile` seul peut modifier les offres, la bascule PayDunya, le numéro de support et les textes juridiques. Les routes métier commerciales détaillées n’ont pas de vue générale Super Admin dans les écrans inspectés.
- Le reset admin appelle Supabase Admin avec une clé privilégiée; génère un mot de passe temporaire à six chiffres, impose `must_change_pin` et retourne la valeur dans la réponse une fois. Le code temporaire n’est pas écrit dans `profiles` ou l’audit; l’action l’est. Revoir le facteur de sécurité faible/communication de ce secret et exiger MFA Super Admin avant commercialisation.
- Callbacks PayDunya vérifient empreinte, référence, ID de facture, montant/devise et état côté serveur. Les secrets et le mode Live du service Render traité comme production n’ont pas été inspectés; aucune transaction réelle n’a été déclenchée durant cet audit.

### Appareil, sauvegardes, suppression et durées

- SQLite local n’utilise pas SQLCipher ni chiffrement applicatif déclaré. Le bac à sable OS protège l’accès normal, mais GLUCK ne chiffre pas la base au niveau applicatif.
- Le manifeste fusionné de release cible Android API 36 et ne définit ni `android:allowBackup` ni `dataExtractionRules`. Android indique `allowBackup=true` par défaut pour API cible ≥23 et sauvegarde presque toutes les données; le contenu exact sauvegardé sur un appareil n’a pas été testé. Définir explicitement la politique de sauvegarde en tenant compte des opérations locales non synchronisées.
- Aucun endpoint suppression de compte, export global, purge automatique ou calendrier de conservation trouvé. archived/removed/expired/rejected ne signifie pas effacement.
- Pas d’enregistrement d’acceptation de version des conditions/politique; l’app affiche les documents/date de mise à jour, sans preuve d’acceptation.
- Sauvegarde/restauration PostgreSQL non confirmée en staging; aucun exercice de restauration associé au code. Durées fournisseur ≠ calendrier GLUCK.

### Logs et audit

- Aucun logger explicite, capture corps de requête ou appel Analytics trouvé dans les sources FastAPI examinées. Les journaux Render intégrés et Supabase Auth existent toutefois au niveau fournisseur même sans logger GLUCK. Les événements Auth documentés peuvent contenir `timestamp`, `user_id`, `action`, `ip_address`, `user_agent`, `metadata`; IP vide pour la plupart des événements courants, renseignée pour certains événements sensibles. `auth.sessions.ip` peut également contenir une IP. Le stockage de ces logs dans PostgreSQL et leur rétention effective dépendent du paramétrage/plan, non vérifiés ici.
- admin_audit_log conserve actor_id, action, target_id, justification, old_value/new_value. Mise à jour juridique peut y sauvegarder intégralement textes avant/après. Routes admin protégées; aucune purge.
- sync_conflicts.reason et notes/messages libres peuvent recevoir du contenu personnel; réduire le texte libre et limiter les accès.

### Registre synthétique des risques

| Risque | Niveau | Constat vérifié | Mesure de réduction |
|---|---|---|---|
| Rétention illimitée/suppression incomplète | Élevé | Pas de suppression de compte, export global ni purge automatique; archivage/retrait ne supprime pas. | Définir durées par finalité; implémenter export, demande d’effacement/anonymisation et suppression des copies locales/sauvegardes dans la mesure possible. |
| Exposition d’une base locale ou sauvegarde Android | Élevé | SQLite sans chiffrement applicatif; manifeste release n’explicite pas Auto Backup ni ses exclusions. | Décider et tester chiffrement/stockage sauvegarde; exclure/limiter les données non synchronisées selon une politique de restauration validée. |
| Mauvais réglage des limites inter-entreprises/RLS | Élevé | 8 tables sans policy; rôle `postgres` a BYPASSRLS; rôle DB de Render et tests négatifs cross-workspace non vérifiés. | Rôle DB dédié à privilèges minimaux, policies adaptées et tests staging à deux espaces/rôles, y compris Marketplace et données financières. |
| Accès interne large | Élevé | Admin et Super Admin lisent globalement des noms/téléphones, paiements et audit; reset mot de passe temporaire à six chiffres. | MFA obligatoire, moindre privilège, journalisation/revue d’accès, réduire champs de l’admin et sécuriser le reset. |
| Champs libres contenant des données sensibles | Moyen/élevé | Notes, messages, descriptions, justifications et exceptions JSON peuvent enregistrer tout texte. | Limiter les champs, avertir les utilisateurs et ajouter modération/signalement et procédures d’effacement aux messages. |
| Transferts hors pays non décrits complètement | Élevé | Supabase/Render régions staging connues, prod Supabase et sous-traitants de l’Auth, PayDunya, voix/WhatsApp et pays de traitement incomplets. | Obtenir les DPA, sous-traitants, lieux de traitement et durées; publier les transferts réels avant ouverture. |
| Journal d’audit contenant des copies complètes | Moyen/élevé | `old_value/new_value` conserve notamment versions complètes des documents légaux sans expiration. | Conserver version/hash et métadonnées plutôt que tout texte ou ajouter contrôle d’accès et durée d’expiration. |
| Accord juridique non démontré | Élevé | Pas de trace liée au compte de la version acceptée et date de consentement/prise de connaissance. | Ajouter version, horodatage et preuve d’acceptation lorsque requis; traiter les anciennes versions avec une durée définie. |
| Suppression/backup du fournisseur et capacité de restauration | Moyen/élevé | Plan Supabase et restauration testée inconnus; les sauvegardes peuvent survivre à la suppression applicative. | Confirmer plan/rétention, exécuter un exercice de restauration et documenter l’effacement différé des backups. |

## 8. État réel des fonctionnalités

| Fonction | État du code | Limite |
|---|---|---|
| Auth e-mail/mot de passe, confirmation, reset e-mail | **Opérationnel côté client** | SMTP/templates/limites/délivrabilité Supabase non vérifiés. |
| Téléphone et récupération WhatsApp OTP | **Parcours codé, à valider en staging** | Le numéro est vérifié par SMS; le code WhatsApp crée une session Auth puis l’app demande un nouveau mot de passe. Fournisseur, configuration, coûts, délivrabilité et parcours complet non confirmés. |
| Synchronisation multi-appareil | **Code opérationnel** | Pas de compte/opération staging ni appareil terrain dans ce relevé. |
| Ventes, stock, achats, dépenses, PDF | **Code opérationnel** | Staging vide; test terrain non réalisé dans cet audit. PDF peut contenir noms/montants. |
| Abonnements mensuels/annuels | **Catalogue/calcul opérationnels** | Le chemin PayDunya Sandbox est utilisé dans le staging vérifié; l’état Live en production n’a pas été inspecté. |
| Admin/salle de contrôle | **Routes/vues présentes** | Accès aux données personnelles/paiements; tests de minimisation et permissions à compléter. |
| Cotisations/tontines, domaines, livraison | **Modèles/routes/écrans présents** | Pas de données live; scopes JSON et rôles à tester. |
| Marketplace/messagerie | **Schéma/route/UI présents** | Aucune donnée live; modération, suppression et rétention à valider. |
| Assistant vocal | **Parseur déterministe + dictée système** | Pas de LLM; audio potentiellement distant par moteur OS. |
| Langue/thème | **Opérationnels localement** | 6 langues; préférences locales, aucun transfert serveur observé. |
| Suppression de compte, export complet, purge, consentement versionné, ticket support | **Absents du checkout examiné** | À concevoir avant promesse publique. |

## 9. Recommandations pour préparer la politique de confidentialité

1. **Responsable et coordonnées :** confirmer identité de l’éditeur personne physique, adresse, pays/territoires servis, contact droits/réclamations et éventuel représentant. La loi burkinabè no 037-2026/ALP a été promulguée par décret no 2026-1034/PF du 22 septembre 2026. Faire valider le texte applicable, les formalités auprès de l’autorité et transferts internationaux par conseil local. [Décret officiel CIL](https://cil.bf/wp-content/uploads/2026/10/DECRET-N%C2%B02026-1034-PF.pdf), [adoption par l’Assemblée](https://assembleenationale.bf/830).
2. **Finalités et bases :** distinguer compte, synchro/opérations, abonnement/paiement, sécurité/anti-fraude, assistance, marketplace et dictée vocale. Faire valider la base légale pour chaque finalité; ne pas présenter le consentement comme base universelle.
3. **Catégories :** inclure identifiants, employés, données de tiers saisies par commerçants, opérations/dettes, messages marketplace, adresses livraison, références paiement, logs IP/session, données locales et PDF. Indiquer les responsabilités du commerçant pour les données de ses clients/fournisseurs.
4. **Destinataires/pays :** lister Supabase Auth/Postgres, Render, PayDunya, WhatsApp/Meta, moteur vocal OS, et la cible de PDF choisie. Mentionner région production réelle uniquement après vérification; Supabase production inconnu à ce stade.
5. **Conservation :** choisir une durée et un déclencheur par comptes, transactions, cotisations, messages, invitations, audit/logs, sauvegardes, fichiers locaux et exports. Définir suppression/anonymisation et exceptions légales; aligner la purge réelle au texte publié.
6. **Droits :** implémenter/tester accès, rectification, opposition/limitation applicable, export, suppression/désactivation, révocation de sessions et gestion des données historiques partagées. Définir contact et délais.
7. **Voix et champs libres :** signaler le traitement distant possible du son par moteur système; offrir saisie texte. Interdire dans notes/messages données sensibles non nécessaires. Dire que le parseur préremplit et qu’utilisateur vérifie avant sauvegarde.
8. **Sécurité et incidents :** décrire permissions par espace, TLS, hash d’invitation, validation callbacks, sauvegardes testées, stockage local, secrets, logs et traitement d’incident. Ne pas affirmer chiffrement local ou restauration démontrés.
9. **Textes et consentement :** enregistrer version/date acceptée; distinguer cette preuve de la date d’édition. Limiter l’accès aux textes archivés dans audit_log, car old_value/new_value garde le contenu intégral.
10. **Revue juridique :** ce registre technique ne certifie pas conformité, ne tranche pas les rôles de responsable/sous-traitant et ne garantit pas de protection en justice. Faire valider textes et formalités au Burkina Faso et dans les marchés réellement ouverts.

## Sources techniques principales

- Backend : gluck_one_backend/app/models.py, auth.py, config.py, admin.py, payment_routes.py, paydunya.py, assistant.py, assistant_routes.py, sync_routes.py, workspace_routes.py, domain_schemas.py, domain_routes.py, marketplace_routes.py, support_routes.py.
- Client : gluck_one_app/lib/main.dart, auth_identity.dart, phone_recovery.dart, quick_entry_page.dart, report_pdf.dart, workspace_cache.dart, display_settings.dart, language_settings.dart, legal_documents.dart; Android app/src/main/AndroidManifest.xml.
- Supabase staging : list_tables, pg_policies, grants anon/authenticated, count agrégé auth.users et Security Advisors, consultés le 12 novembre 2026; aucun contenu de ligne utilisateur lu.
- [Sauvegarde Android](https://developer.android.com/identity/data/autobackup).
- [Logs Render](https://render.com/docs/logging) et [régions Render](https://render.com/docs/regions).
- [Régions Supabase](https://supabase.com/docs/guides/platform/regions), [résidence/transferts Supabase](https://supabase.com/legal/privacy-resources/data-residency-and-transfers-faq), [logs Auth Supabase](https://supabase.com/docs/guides/auth/audit-logs).
- [Politique de confidentialité PayDunya](https://paydunya.com/privacy-policy).
- [Loi burkinabè no 037-2026/ALP — décret de promulgation](https://cil.bf/wp-content/uploads/2026/10/DECRET-N%C2%B02026-1034-PF.pdf).
