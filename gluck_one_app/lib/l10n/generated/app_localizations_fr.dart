// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for French (`fr`).
class AppLocalizationsFr extends AppLocalizations {
  AppLocalizationsFr([String locale = 'fr']) : super(locale);

  @override
  String get tagline => 'Gestion simple de votre activité';

  @override
  String get home => 'Accueil';

  @override
  String get quickEntry => 'VIGIE';

  @override
  String get quickEntryAction => 'Décrire ou dicter une opération à VIGIE';

  @override
  String get marketplace => 'Marché';

  @override
  String get industryTools => 'Outils métier';

  @override
  String get phoneOrEmail => 'Téléphone ou e-mail';

  @override
  String get phoneEmailHint => '+226 70 00 00 00 ou nom@domaine.com';

  @override
  String get emailAccountHelper =>
      'Pour créer un compte, utilisez une adresse e-mail personnelle.';

  @override
  String get passwordOrOldPin => 'Mot de passe';

  @override
  String get signIn => 'Se connecter';

  @override
  String get signingIn => 'Connexion…';

  @override
  String get createAccountWithEmail => 'Créer un compte';

  @override
  String get createAccount => 'Créer un compte';

  @override
  String get creatingAccount => 'Création du compte…';

  @override
  String get forgotPassword => 'Mot de passe oublié ?';

  @override
  String get otherOptions => 'Autres options';

  @override
  String get chooseRecoveryMethod =>
      'Choisissez comment récupérer votre compte.';

  @override
  String get signupWhatsappOtpSent =>
      'Un code de confirmation a été envoyé par WhatsApp.';

  @override
  String get accountCreatedConfirmPhone =>
      'Compte créé. Confirmez votre numéro avec le code WhatsApp.';

  @override
  String get recoverByEmail => 'Récupérer par e-mail';

  @override
  String get recoverByWhatsApp => 'Récupérer par WhatsApp';

  @override
  String get demoMode => 'Essayer en mode démonstration';

  @override
  String get termsPrivacy => 'Conditions et confidentialité';

  @override
  String get displayAndLanguage => 'Langue et affichage';

  @override
  String get language => 'Langue';

  @override
  String get chooseLanguage => 'Choisissez la langue de CIME.';

  @override
  String get languageSaveFailed =>
      'La langue est appliquée, mais n’a pas pu être mémorisée sur cet appareil.';

  @override
  String get theme => 'Thème';

  @override
  String get chooseTheme =>
      'Choisissez l’apparence de CIME. Le réglage « Selon l’appareil » suit automatiquement le mode clair ou sombre de votre téléphone ou ordinateur.';

  @override
  String get themeSystem => 'Selon l’appareil';

  @override
  String get themeSystemDescription =>
      'Suit le thème défini dans les réglages de votre appareil.';

  @override
  String get themeLight => 'Clair';

  @override
  String get themeLightDescription => 'Utilise toujours le thème clair.';

  @override
  String get themeDark => 'Sombre';

  @override
  String get themeDarkDescription => 'Utilise toujours le thème sombre.';

  @override
  String get themeSaveFailed =>
      'Le thème est appliqué, mais n’a pas pu être mémorisé sur cet appareil.';

  @override
  String get connectionRetry =>
      'Connexion impossible. Vérifiez le réseau et réessayez.';

  @override
  String get enterPassword => 'Saisissez votre mot de passe.';

  @override
  String get passwordMin8 =>
      'Le mot de passe doit contenir au moins 8 caractères.';

  @override
  String get accountCreatedConfirmEmail =>
      'Compte créé. Confirmez votre adresse e-mail avant de vous connecter.';

  @override
  String get accountCreatedWelcome => 'Compte créé. Bienvenue sur CIME.';

  @override
  String get products => 'Produits';

  @override
  String get sales => 'Ventes';

  @override
  String get purchases => 'Achats';

  @override
  String get expenses => 'Dépenses';

  @override
  String get reports => 'Rapports';

  @override
  String get subscription => 'Abonnement';

  @override
  String get team => 'Équipe';

  @override
  String get support => 'Assistance et Support';

  @override
  String get profile => 'Mon profil';

  @override
  String get legalInfo => 'Informations légales';

  @override
  String get noAccess => 'Aucune fonction n’est accessible pour ce rôle.';

  @override
  String get dashboardGreeting => 'Bonjour 👋';

  @override
  String get dashboardIntro =>
      'Voici les chiffres de votre commerce aujourd’hui.';

  @override
  String get pendingSync => 'À synchroniser';

  @override
  String get revenue => 'Chiffre d’affaires';

  @override
  String get cashReceived => 'Argent reçu';

  @override
  String get receivablesCreated => 'Créances créées';

  @override
  String get grossMargin => 'Marge brute estimée';

  @override
  String get estimatedProfit => 'Bénéfice estimé';

  @override
  String cashFlowToday(String amount) {
    return 'Trésorerie nette du jour : $amount';
  }

  @override
  String get cashFlowExplanation =>
      'C’est le mouvement de trésorerie enregistré aujourd’hui, pas le solde total en caisse.';

  @override
  String get stockProducts => 'Produits en stock';

  @override
  String get estimateCosts =>
      'Les estimations dépendent des coûts d’achat saisis.';

  @override
  String get productAdd => 'Ajouter un produit';

  @override
  String get productName => 'Nom du produit';

  @override
  String get nameRequired => 'Nom obligatoire';

  @override
  String get unitWithExample => 'Unité (sac, carton…)';

  @override
  String get purchasePrice => 'Prix d’achat (FCFA)';

  @override
  String get retailPriceDetail => 'Prix de vente détail (FCFA)';

  @override
  String get initialStock => 'Stock initial';

  @override
  String get alertThreshold => 'Seuil d’alerte';

  @override
  String get cancel => 'Annuler';

  @override
  String get save => 'Enregistrer';

  @override
  String get productEdit => 'Modifier le produit';

  @override
  String get unit => 'Unité';

  @override
  String get unitRequired => 'Unité obligatoire';

  @override
  String get amountInvalid => 'Montant invalide';

  @override
  String get quantityInvalid => 'Quantité invalide';

  @override
  String get quantityPositive => 'La quantité doit être positive.';

  @override
  String adjustStockFor(String name) {
    return 'Ajuster le stock de $name';
  }

  @override
  String get quantityVariation => 'Variation (+ entrée, − sortie)';

  @override
  String get quantityExample => 'Ex. 2 ou -0,5';

  @override
  String get adjustmentReason => 'Motif de l’ajustement';

  @override
  String get adjustmentReasonRequired =>
      'Motif obligatoire (3 caractères minimum)';

  @override
  String get archiveProduct => 'Archiver le produit ?';

  @override
  String archiveProductExplanation(String name) {
    return '$name ne sera plus proposé pour les nouvelles opérations. Son historique reste conservé.';
  }

  @override
  String get archive => 'Archiver';

  @override
  String get noProduct => 'Aucun produit.';

  @override
  String get addFirstItem => 'Ajoutez votre premier article.';

  @override
  String get myProducts => 'Mes produits';

  @override
  String get purchaseAmount => 'Achat';

  @override
  String get saleAmount => 'Vente';

  @override
  String lowStockLabel(String quantity, String unit) {
    return 'Stock bas · seuil $quantity $unit';
  }

  @override
  String get productActions => 'Actions du produit';

  @override
  String get edit => 'Modifier';

  @override
  String get adjustStock => 'Ajuster le stock';

  @override
  String get recentSales => 'Ventes récentes';

  @override
  String get noSales => 'Aucune vente enregistrée.';

  @override
  String get paid => 'Payée';

  @override
  String get credit => 'Crédit';

  @override
  String saleReceived(String amount) {
    return 'reçu $amount';
  }

  @override
  String get purchaseHeading => 'Achats et approvisionnements';

  @override
  String get noPurchases => 'Aucun achat enregistré.';

  @override
  String get supplierUnknown => 'Fournisseur non renseigné';

  @override
  String purchaseReceived(String amount) {
    return 'reçu $amount';
  }

  @override
  String purchaseDebt(String amount) {
    return 'Dette $amount';
  }

  @override
  String get newExpense => 'Nouvelle dépense';

  @override
  String get expenseReason => 'Motif (transport, loyer…)';

  @override
  String get amountFCFA => 'Montant en FCFA';

  @override
  String get addExpense => 'Ajouter une dépense';

  @override
  String get noExpenses => 'Aucune dépense enregistrée.';

  @override
  String get reportToday => 'Aujourd’hui';

  @override
  String get reportMonth => 'Ce mois-ci';

  @override
  String get reportCustom => 'Période personnalisée';

  @override
  String get chooseReportPeriod => 'Choisir la période du rapport';

  @override
  String get apply => 'Appliquer';

  @override
  String get periodMax => 'La période du rapport ne peut pas dépasser un an.';

  @override
  String get pdfShared => 'Le rapport PDF est prêt à être partagé.';

  @override
  String get pdfPreview => 'L’aperçu du rapport PDF est ouvert.';

  @override
  String get pdfFailed => 'Impossible de préparer le rapport PDF.';

  @override
  String get reportUnavailable =>
      'Le rapport de cette période est indisponible.';

  @override
  String get retry => 'Réessayer';

  @override
  String reportDateRange(String end, String period, String start) {
    return '$period · du $start au $end UTC';
  }

  @override
  String get preparing => 'Préparation…';

  @override
  String get sharePDF => 'Partager le PDF';

  @override
  String get printSavePDF => 'Imprimer / enregistrer PDF';

  @override
  String get pdfOnly =>
      'Le rapport comprend la synthèse, les ventes et les dépenses. Export disponible uniquement au format PDF.';

  @override
  String get reportSales => 'Ventes (chiffre d’affaires)';

  @override
  String get reportCashReceived => 'Argent effectivement reçu';

  @override
  String get reportSoldCost => 'Coût des produits vendus';

  @override
  String get reportGrossMargin => 'Marge brute estimée';

  @override
  String get reportExpenses => 'Dépenses courantes';

  @override
  String get reportProfit => 'Bénéfice estimé';

  @override
  String get reportDisclaimer =>
      'Résumé local de gestion. Les montants de marge et de bénéfice sont estimatifs; ce document ne remplace pas une comptabilité réglementaire.';

  @override
  String get weekPeriod => '7 jours';

  @override
  String purchasesUnavailable(String error) {
    return 'Achats indisponibles : $error';
  }

  @override
  String get backendNotConfigured => 'CIME n’est pas configuré';

  @override
  String get environmentServicesMissing =>
      'Les services nécessaires à cette version ne sont pas configurés. Installez une version préparée pour votre environnement.';

  @override
  String get recoverAccount => 'Récupérer mon compte';

  @override
  String get verifiedAccountEmail => 'E-mail vérifié du compte';

  @override
  String get sendRecoveryLink => 'Envoyer le lien';

  @override
  String get recoveryLinkIfKnown =>
      'Si cette adresse est associée à un compte, un lien de récupération va lui être envoyé.';

  @override
  String get recoveryRequestFailed =>
      'Demande impossible. Vérifiez la connexion puis réessayez.';

  @override
  String get resetPasswordTitle => 'Réinitialiser le mot de passe';

  @override
  String get passwordEightHint =>
      'Choisissez un mot de passe d’au moins 8 caractères.';

  @override
  String get newPassword => 'Nouveau mot de passe';

  @override
  String get confirmPassword => 'Confirmer le mot de passe';

  @override
  String get passwordEightError => 'Utilisez au moins 8 caractères.';

  @override
  String get passwordMismatch => 'Les mots de passe ne correspondent pas.';

  @override
  String get passwordUpdated => 'Votre mot de passe a été mis à jour.';

  @override
  String get passwordUpdateFailed => 'Mise à jour impossible. Réessayez.';

  @override
  String get saving => 'Enregistrement…';

  @override
  String get refresh => 'Actualiser';

  @override
  String subscriptionStatus(String status) {
    return 'État : $status';
  }

  @override
  String expiresAt(String date) {
    return 'Échéance : $date';
  }

  @override
  String gracePeriod(String days) {
    return 'Délai de grâce : $days jours';
  }

  @override
  String get quotaUsed => 'Quotas utilisés';

  @override
  String get quotaProducts => 'Produits actifs';

  @override
  String get quotaOperations => 'Opérations ce mois-ci';

  @override
  String get quotaOpenCredits => 'Crédits clients ouverts';

  @override
  String get quotaHistory => 'Historique visible (jours)';

  @override
  String get quotaTrackingUnavailable => 'Suivi indisponible';

  @override
  String quotaRemaining(String count) {
    return 'Restant : $count';
  }

  @override
  String get featureTitle => 'Fonctionnalités';

  @override
  String get featureIncluded => 'Disponible · incluse';

  @override
  String get featurePartially => 'Partiellement disponible';

  @override
  String get featurePlannedUnavailable =>
      'Prévue au forfait · pas encore disponible';

  @override
  String get featureNotIncluded => 'Non incluse';

  @override
  String get paymentSecureTitle => 'Paiement sécurisé PayDunya';

  @override
  String get paymentSandboxNotice =>
      'PayDunya est raccordé au Sandbox. Aucun paiement réel ni abonnement commercial ne sera activé par ces essais. Le statut est confirmé par le backend auprès de PayDunya.';

  @override
  String get paySandbox => 'Payer avec PayDunya Sandbox';

  @override
  String get requestPaidPlan => 'Demander une formule payante';

  @override
  String get manualPaymentInstruction =>
      'Demande de paiement manuel : effectuez le transfert uniquement après avoir confirmé les coordonnées officielles CIME, puis saisissez la référence pour vérification par un administrateur.';

  @override
  String get plan => 'Formule';

  @override
  String get billingPeriod => 'Périodicité';

  @override
  String get monthlyOne => 'Mensuel · 1 mensualité';

  @override
  String get annualConfigured => 'Annuel · tarif configuré';

  @override
  String get annualTenMonths => 'Annuel · 10 mensualités (2 offertes)';

  @override
  String get annualDiscountInfo =>
      'Paiement annuel : 10 × le tarif mensuel, soit 2 mois offerts. Le montant final est calculé par le backend.';

  @override
  String get paymentMethodLabel => 'Moyen utilisé';

  @override
  String get transactionReference => 'Référence de transaction';

  @override
  String amountToDeclare(String amount) {
    return 'Montant à déclarer : $amount';
  }

  @override
  String get declarePayment => 'Déclarer un paiement déjà effectué';

  @override
  String get paymentHistory => 'Historique des demandes';

  @override
  String get noPaymentRequests => 'Aucune demande enregistrée.';

  @override
  String get verifyPayment => 'Vérifier';

  @override
  String get paymentConfirmTitle => 'Déclarer le paiement';

  @override
  String manualPaymentConfirmation(String amount, String months, String plan) {
    return 'Confirmez-vous avoir payé $amount FCFA pour $plan ($months mois) ? Vérifiez les coordonnées marchand CIME avant tout transfert. Cette demande restera en attente de vérification.';
  }

  @override
  String get sandboxConfirmTitle => 'Ouvrir le paiement PayDunya';

  @override
  String sandboxConfirmation(String amount, String months, String plan) {
    return 'La demande Sandbox sera créée pour $amount FCFA · $plan · $months mois. Le retour depuis PayDunya ne suffit pas à activer l’abonnement; CIME vérifiera le statut côté serveur.';
  }

  @override
  String get confirm => 'Confirmer';

  @override
  String get selectPlanReference =>
      'Choisissez une formule et saisissez la référence fournie après le paiement.';

  @override
  String get selectPlan => 'Choisissez une formule avant de continuer.';

  @override
  String get paymentPendingStatus =>
      'Le paiement est en attente. Réessayez la vérification plus tard.';

  @override
  String paymentCheckStatus(String status) {
    return 'Le paiement est $status. Réessayez la vérification plus tard.';
  }

  @override
  String get planDiscovery => 'Découverte';

  @override
  String get planBasic => 'Basique';

  @override
  String get planStandard => 'Standard';

  @override
  String get planComplete => 'Complet';

  @override
  String get statusActive => 'Actif';

  @override
  String get statusPending => 'En attente';

  @override
  String get statusExpired => 'Expiré';

  @override
  String get demoSubscriptionUnavailable =>
      'Données d’abonnement non disponibles en démonstration';

  @override
  String get demoSubscriptionNotice =>
      'Cette démonstration affiche des tarifs et limites indicatifs. Aucun abonnement ni paiement n’est créé ou confirmé.';

  @override
  String get monthUnit => 'mois';

  @override
  String get yearUnit => '12 mois';

  @override
  String get noExpiration => 'aucune';

  @override
  String get continueAction => 'Continuer';

  @override
  String get plansNotLoaded =>
      'Les données réelles de formule ne sont pas chargées.';

  @override
  String get quotaUnlimited => 'Illimité';

  @override
  String get quotaAvailable => 'Disponible';

  @override
  String get quotaLimitReached => 'Limite atteinte';

  @override
  String get quotaAppliedHistory =>
      'Appliqué à l’historique de synchronisation';

  @override
  String get paymentCompleted => 'Terminé';

  @override
  String get paymentFailed => 'Échec';

  @override
  String get paymentCanceled => 'Annulé';

  @override
  String get phoneRecoveryTitle => 'Téléphone de récupération';

  @override
  String get verifyYourNumber => 'Vérifiez votre numéro';

  @override
  String get addWhatsAppNumber => 'Ajouter un numéro WhatsApp';

  @override
  String phoneLinkVerifiedSms(String phone) {
    return 'Saisissez le code envoyé par SMS au numéro $phone. Après vérification, ce numéro pourra recevoir les codes de récupération sur WhatsApp.';
  }

  @override
  String get phoneLinkDescription =>
      'Un SMS vérifie que vous contrôlez ce numéro. Ensuite, vous pourrez l’utiliser pour récupérer votre compte par WhatsApp.';

  @override
  String get internationalNumber => 'Numéro international';

  @override
  String get smsCodeReceived => 'Code reçu par SMS';

  @override
  String get verifying => 'Vérification…';

  @override
  String get verifyNumber => 'Vérifier le numéro';

  @override
  String get sendVerificationSms => 'Envoyer le SMS de vérification';

  @override
  String get whatsappRecoveryTitle => 'Récupération WhatsApp';

  @override
  String get enterWhatsappCode => 'Saisissez le code WhatsApp';

  @override
  String get recoverMyAccount => 'Récupérer mon compte';

  @override
  String get ifPhoneAccountCodeSent =>
      'Si ce numéro est associé à un compte, le code a été envoyé sur WhatsApp.';

  @override
  String get phoneMustBeVerified =>
      'Le numéro doit déjà être vérifié dans votre compte CIME.';

  @override
  String get verifiedWhatsappNumber => 'Numéro WhatsApp vérifié';

  @override
  String get receivedCode => 'Code reçu';

  @override
  String get verifyCodeContinue => 'Vérifier le code et continuer';

  @override
  String get receiveWhatsappCode => 'Recevoir un code WhatsApp';

  @override
  String get phoneRequired => 'Saisissez un numéro de téléphone.';

  @override
  String get invalidPhone =>
      'Entrez un numéro international valide, par exemple +226 70 00 00 00.';

  @override
  String get enterReceivedCode => 'Entrez le code reçu.';

  @override
  String get verificationSmsFailed =>
      'Impossible d’envoyer le SMS de vérification. Vérifiez le numéro et réessayez.';

  @override
  String get invalidExpiredCode =>
      'Code invalide ou expiré. Demandez un nouveau code.';

  @override
  String get whatsappCodeRequestFailed =>
      'Impossible de demander un code pour le moment. Vérifiez le numéro et réessayez plus tard.';

  @override
  String get supportTitle => 'Assistance et Support';

  @override
  String get supportCanHelp => 'Nous pouvons vous aider';

  @override
  String get supportReportTechnical => 'Signaler un problème technique';

  @override
  String get supportFeaturesHelp => 'Obtenir de l’aide sur les fonctionnalités';

  @override
  String get supportSubscriptionQuestion =>
      'Poser une question sur votre abonnement';

  @override
  String get supportUnconfigured =>
      'Le service de contact n’est pas configuré dans cette installation.';

  @override
  String supportContactUnavailable(String status) {
    return 'Le contact d’assistance est temporairement indisponible ($status).';
  }

  @override
  String get supportContactLoadFailed =>
      'Impossible de charger les coordonnées d’assistance. Réessayez plus tard.';

  @override
  String get supportAdminNotConfigured =>
      'Le numéro WhatsApp du Super Administrateur n’a pas encore été configuré.';

  @override
  String businessWhatsappContact(String phone) {
    return 'Contact WhatsApp Business : $phone';
  }

  @override
  String get prepareRequest => 'Préparez votre demande';

  @override
  String get businessWorkspace => 'Entreprise / espace (modifiable)';

  @override
  String get requestSubject => 'Objet de la demande';

  @override
  String get supportTopicTechnical => 'Problème technique';

  @override
  String get supportTopicFeatures => 'Aide sur les fonctionnalités';

  @override
  String get supportTopicSubscription => 'Question sur mon abonnement';

  @override
  String get supportTopicOther => 'Autre demande';

  @override
  String get yourMessage => 'Votre message';

  @override
  String get supportMessageSafetyHint =>
      'Décrivez votre demande. Ne saisissez aucun mot de passe ni code de vérification.';

  @override
  String get supportMessageWillNotSend =>
      'Le message est préparé et reste modifiable. CIME ne l’envoie pas : WhatsApp s’ouvre seulement après votre action, puis vous choisissez vous-même de l’envoyer.';

  @override
  String get contactAdminWhatsapp =>
      'Contacter le Super Administrateur sur WhatsApp';

  @override
  String get whatsappOpenFallback =>
      'WhatsApp n’a pas pu s’ouvrir. Copiez le message ou réessayez depuis un navigateur compatible.';

  @override
  String get whatsappOpenFailed =>
      'Impossible d’ouvrir WhatsApp sur cet appareil.';

  @override
  String get phoneRecoveryGenericError =>
      'Une erreur est survenue. Vérifiez les informations et réessayez.';

  @override
  String get offlineAccessActive =>
      'Accès hors connexion sur cet appareil. Les changements seront envoyés au serveur au retour du réseau; certaines fonctions en ligne restent indisponibles.';
}
