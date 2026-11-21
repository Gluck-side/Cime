import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_de.dart';
import 'app_localizations_en.dart';
import 'app_localizations_es.dart';
import 'app_localizations_fr.dart';
import 'app_localizations_it.dart';
import 'app_localizations_pt.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'generated/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations? of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations);
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('de'),
    Locale('en'),
    Locale('es'),
    Locale('fr'),
    Locale('it'),
    Locale('pt'),
  ];

  /// No description provided for @tagline.
  ///
  /// In fr, this message translates to:
  /// **'Gestion simple de votre activité'**
  String get tagline;

  /// No description provided for @home.
  ///
  /// In fr, this message translates to:
  /// **'Accueil'**
  String get home;

  /// No description provided for @quickEntry.
  ///
  /// In fr, this message translates to:
  /// **'VIGIE'**
  String get quickEntry;

  /// No description provided for @quickEntryAction.
  ///
  /// In fr, this message translates to:
  /// **'Décrire ou dicter une opération à VIGIE'**
  String get quickEntryAction;

  /// No description provided for @marketplace.
  ///
  /// In fr, this message translates to:
  /// **'Marché'**
  String get marketplace;

  /// No description provided for @industryTools.
  ///
  /// In fr, this message translates to:
  /// **'Outils métier'**
  String get industryTools;

  /// No description provided for @phoneOrEmail.
  ///
  /// In fr, this message translates to:
  /// **'Téléphone ou e-mail'**
  String get phoneOrEmail;

  /// No description provided for @phoneEmailHint.
  ///
  /// In fr, this message translates to:
  /// **'+226 70 00 00 00 ou nom@domaine.com'**
  String get phoneEmailHint;

  /// No description provided for @emailAccountHelper.
  ///
  /// In fr, this message translates to:
  /// **'Pour créer un compte, utilisez une adresse e-mail personnelle.'**
  String get emailAccountHelper;

  /// No description provided for @passwordOrOldPin.
  ///
  /// In fr, this message translates to:
  /// **'Mot de passe'**
  String get passwordOrOldPin;

  /// No description provided for @signIn.
  ///
  /// In fr, this message translates to:
  /// **'Se connecter'**
  String get signIn;

  /// No description provided for @signingIn.
  ///
  /// In fr, this message translates to:
  /// **'Connexion…'**
  String get signingIn;

  /// No description provided for @createAccountWithEmail.
  ///
  /// In fr, this message translates to:
  /// **'Créer un compte'**
  String get createAccountWithEmail;

  /// No description provided for @createAccount.
  ///
  /// In fr, this message translates to:
  /// **'Créer un compte'**
  String get createAccount;

  /// No description provided for @creatingAccount.
  ///
  /// In fr, this message translates to:
  /// **'Création du compte…'**
  String get creatingAccount;

  /// No description provided for @forgotPassword.
  ///
  /// In fr, this message translates to:
  /// **'Mot de passe oublié ?'**
  String get forgotPassword;

  /// No description provided for @otherOptions.
  ///
  /// In fr, this message translates to:
  /// **'Autres options'**
  String get otherOptions;

  /// No description provided for @chooseRecoveryMethod.
  ///
  /// In fr, this message translates to:
  /// **'Choisissez comment récupérer votre compte.'**
  String get chooseRecoveryMethod;

  /// No description provided for @signupWhatsappOtpSent.
  ///
  /// In fr, this message translates to:
  /// **'Un code de confirmation a été envoyé par WhatsApp.'**
  String get signupWhatsappOtpSent;

  /// No description provided for @accountCreatedConfirmPhone.
  ///
  /// In fr, this message translates to:
  /// **'Compte créé. Confirmez votre numéro avec le code WhatsApp.'**
  String get accountCreatedConfirmPhone;

  /// No description provided for @recoverByEmail.
  ///
  /// In fr, this message translates to:
  /// **'Récupérer par e-mail'**
  String get recoverByEmail;

  /// No description provided for @recoverByWhatsApp.
  ///
  /// In fr, this message translates to:
  /// **'Récupérer par WhatsApp'**
  String get recoverByWhatsApp;

  /// No description provided for @demoMode.
  ///
  /// In fr, this message translates to:
  /// **'Essayer en mode démonstration'**
  String get demoMode;

  /// No description provided for @termsPrivacy.
  ///
  /// In fr, this message translates to:
  /// **'Conditions et confidentialité'**
  String get termsPrivacy;

  /// No description provided for @displayAndLanguage.
  ///
  /// In fr, this message translates to:
  /// **'Langue et affichage'**
  String get displayAndLanguage;

  /// No description provided for @language.
  ///
  /// In fr, this message translates to:
  /// **'Langue'**
  String get language;

  /// No description provided for @chooseLanguage.
  ///
  /// In fr, this message translates to:
  /// **'Choisissez la langue de CIME.'**
  String get chooseLanguage;

  /// No description provided for @languageSaveFailed.
  ///
  /// In fr, this message translates to:
  /// **'La langue est appliquée, mais n’a pas pu être mémorisée sur cet appareil.'**
  String get languageSaveFailed;

  /// No description provided for @theme.
  ///
  /// In fr, this message translates to:
  /// **'Thème'**
  String get theme;

  /// No description provided for @chooseTheme.
  ///
  /// In fr, this message translates to:
  /// **'Choisissez l’apparence de CIME. Le réglage « Selon l’appareil » suit automatiquement le mode clair ou sombre de votre téléphone ou ordinateur.'**
  String get chooseTheme;

  /// No description provided for @themeSystem.
  ///
  /// In fr, this message translates to:
  /// **'Selon l’appareil'**
  String get themeSystem;

  /// No description provided for @themeSystemDescription.
  ///
  /// In fr, this message translates to:
  /// **'Suit le thème défini dans les réglages de votre appareil.'**
  String get themeSystemDescription;

  /// No description provided for @themeLight.
  ///
  /// In fr, this message translates to:
  /// **'Clair'**
  String get themeLight;

  /// No description provided for @themeLightDescription.
  ///
  /// In fr, this message translates to:
  /// **'Utilise toujours le thème clair.'**
  String get themeLightDescription;

  /// No description provided for @themeDark.
  ///
  /// In fr, this message translates to:
  /// **'Sombre'**
  String get themeDark;

  /// No description provided for @themeDarkDescription.
  ///
  /// In fr, this message translates to:
  /// **'Utilise toujours le thème sombre.'**
  String get themeDarkDescription;

  /// No description provided for @themeSaveFailed.
  ///
  /// In fr, this message translates to:
  /// **'Le thème est appliqué, mais n’a pas pu être mémorisé sur cet appareil.'**
  String get themeSaveFailed;

  /// No description provided for @connectionRetry.
  ///
  /// In fr, this message translates to:
  /// **'Connexion impossible. Vérifiez le réseau et réessayez.'**
  String get connectionRetry;

  /// No description provided for @enterPassword.
  ///
  /// In fr, this message translates to:
  /// **'Saisissez votre mot de passe.'**
  String get enterPassword;

  /// No description provided for @passwordMin8.
  ///
  /// In fr, this message translates to:
  /// **'Le mot de passe doit contenir au moins 8 caractères.'**
  String get passwordMin8;

  /// No description provided for @accountCreatedConfirmEmail.
  ///
  /// In fr, this message translates to:
  /// **'Compte créé. Confirmez votre adresse e-mail avant de vous connecter.'**
  String get accountCreatedConfirmEmail;

  /// No description provided for @accountCreatedWelcome.
  ///
  /// In fr, this message translates to:
  /// **'Compte créé. Bienvenue sur CIME.'**
  String get accountCreatedWelcome;

  /// No description provided for @products.
  ///
  /// In fr, this message translates to:
  /// **'Produits'**
  String get products;

  /// No description provided for @sales.
  ///
  /// In fr, this message translates to:
  /// **'Ventes'**
  String get sales;

  /// No description provided for @purchases.
  ///
  /// In fr, this message translates to:
  /// **'Achats'**
  String get purchases;

  /// No description provided for @expenses.
  ///
  /// In fr, this message translates to:
  /// **'Dépenses'**
  String get expenses;

  /// No description provided for @reports.
  ///
  /// In fr, this message translates to:
  /// **'Rapports'**
  String get reports;

  /// No description provided for @subscription.
  ///
  /// In fr, this message translates to:
  /// **'Abonnement'**
  String get subscription;

  /// No description provided for @team.
  ///
  /// In fr, this message translates to:
  /// **'Équipe'**
  String get team;

  /// No description provided for @support.
  ///
  /// In fr, this message translates to:
  /// **'Assistance et Support'**
  String get support;

  /// No description provided for @profile.
  ///
  /// In fr, this message translates to:
  /// **'Mon profil'**
  String get profile;

  /// No description provided for @legalInfo.
  ///
  /// In fr, this message translates to:
  /// **'Informations légales'**
  String get legalInfo;

  /// No description provided for @noAccess.
  ///
  /// In fr, this message translates to:
  /// **'Aucune fonction n’est accessible pour ce rôle.'**
  String get noAccess;

  /// No description provided for @dashboardGreeting.
  ///
  /// In fr, this message translates to:
  /// **'Bonjour 👋'**
  String get dashboardGreeting;

  /// No description provided for @dashboardIntro.
  ///
  /// In fr, this message translates to:
  /// **'Voici les chiffres de votre commerce aujourd’hui.'**
  String get dashboardIntro;

  /// No description provided for @pendingSync.
  ///
  /// In fr, this message translates to:
  /// **'À synchroniser'**
  String get pendingSync;

  /// No description provided for @revenue.
  ///
  /// In fr, this message translates to:
  /// **'Chiffre d’affaires'**
  String get revenue;

  /// No description provided for @cashReceived.
  ///
  /// In fr, this message translates to:
  /// **'Argent reçu'**
  String get cashReceived;

  /// No description provided for @receivablesCreated.
  ///
  /// In fr, this message translates to:
  /// **'Créances créées'**
  String get receivablesCreated;

  /// No description provided for @grossMargin.
  ///
  /// In fr, this message translates to:
  /// **'Marge brute estimée'**
  String get grossMargin;

  /// No description provided for @estimatedProfit.
  ///
  /// In fr, this message translates to:
  /// **'Bénéfice estimé'**
  String get estimatedProfit;

  /// No description provided for @cashFlowToday.
  ///
  /// In fr, this message translates to:
  /// **'Trésorerie nette du jour : {amount}'**
  String cashFlowToday(String amount);

  /// No description provided for @cashFlowExplanation.
  ///
  /// In fr, this message translates to:
  /// **'C’est le mouvement de trésorerie enregistré aujourd’hui, pas le solde total en caisse.'**
  String get cashFlowExplanation;

  /// No description provided for @stockProducts.
  ///
  /// In fr, this message translates to:
  /// **'Produits en stock'**
  String get stockProducts;

  /// No description provided for @estimateCosts.
  ///
  /// In fr, this message translates to:
  /// **'Les estimations dépendent des coûts d’achat saisis.'**
  String get estimateCosts;

  /// No description provided for @productAdd.
  ///
  /// In fr, this message translates to:
  /// **'Ajouter un produit'**
  String get productAdd;

  /// No description provided for @productName.
  ///
  /// In fr, this message translates to:
  /// **'Nom du produit'**
  String get productName;

  /// No description provided for @nameRequired.
  ///
  /// In fr, this message translates to:
  /// **'Nom obligatoire'**
  String get nameRequired;

  /// No description provided for @unitWithExample.
  ///
  /// In fr, this message translates to:
  /// **'Unité (sac, carton…)'**
  String get unitWithExample;

  /// No description provided for @purchasePrice.
  ///
  /// In fr, this message translates to:
  /// **'Prix d’achat (FCFA)'**
  String get purchasePrice;

  /// No description provided for @retailPriceDetail.
  ///
  /// In fr, this message translates to:
  /// **'Prix de vente détail (FCFA)'**
  String get retailPriceDetail;

  /// No description provided for @initialStock.
  ///
  /// In fr, this message translates to:
  /// **'Stock initial'**
  String get initialStock;

  /// No description provided for @alertThreshold.
  ///
  /// In fr, this message translates to:
  /// **'Seuil d’alerte'**
  String get alertThreshold;

  /// No description provided for @cancel.
  ///
  /// In fr, this message translates to:
  /// **'Annuler'**
  String get cancel;

  /// No description provided for @save.
  ///
  /// In fr, this message translates to:
  /// **'Enregistrer'**
  String get save;

  /// No description provided for @productEdit.
  ///
  /// In fr, this message translates to:
  /// **'Modifier le produit'**
  String get productEdit;

  /// No description provided for @unit.
  ///
  /// In fr, this message translates to:
  /// **'Unité'**
  String get unit;

  /// No description provided for @unitRequired.
  ///
  /// In fr, this message translates to:
  /// **'Unité obligatoire'**
  String get unitRequired;

  /// No description provided for @amountInvalid.
  ///
  /// In fr, this message translates to:
  /// **'Montant invalide'**
  String get amountInvalid;

  /// No description provided for @quantityInvalid.
  ///
  /// In fr, this message translates to:
  /// **'Quantité invalide'**
  String get quantityInvalid;

  /// No description provided for @quantityPositive.
  ///
  /// In fr, this message translates to:
  /// **'La quantité doit être positive.'**
  String get quantityPositive;

  /// No description provided for @adjustStockFor.
  ///
  /// In fr, this message translates to:
  /// **'Ajuster le stock de {name}'**
  String adjustStockFor(String name);

  /// No description provided for @quantityVariation.
  ///
  /// In fr, this message translates to:
  /// **'Variation (+ entrée, − sortie)'**
  String get quantityVariation;

  /// No description provided for @quantityExample.
  ///
  /// In fr, this message translates to:
  /// **'Ex. 2 ou -0,5'**
  String get quantityExample;

  /// No description provided for @adjustmentReason.
  ///
  /// In fr, this message translates to:
  /// **'Motif de l’ajustement'**
  String get adjustmentReason;

  /// No description provided for @adjustmentReasonRequired.
  ///
  /// In fr, this message translates to:
  /// **'Motif obligatoire (3 caractères minimum)'**
  String get adjustmentReasonRequired;

  /// No description provided for @archiveProduct.
  ///
  /// In fr, this message translates to:
  /// **'Archiver le produit ?'**
  String get archiveProduct;

  /// No description provided for @archiveProductExplanation.
  ///
  /// In fr, this message translates to:
  /// **'{name} ne sera plus proposé pour les nouvelles opérations. Son historique reste conservé.'**
  String archiveProductExplanation(String name);

  /// No description provided for @archive.
  ///
  /// In fr, this message translates to:
  /// **'Archiver'**
  String get archive;

  /// No description provided for @noProduct.
  ///
  /// In fr, this message translates to:
  /// **'Aucun produit.'**
  String get noProduct;

  /// No description provided for @addFirstItem.
  ///
  /// In fr, this message translates to:
  /// **'Ajoutez votre premier article.'**
  String get addFirstItem;

  /// No description provided for @myProducts.
  ///
  /// In fr, this message translates to:
  /// **'Mes produits'**
  String get myProducts;

  /// No description provided for @purchaseAmount.
  ///
  /// In fr, this message translates to:
  /// **'Achat'**
  String get purchaseAmount;

  /// No description provided for @saleAmount.
  ///
  /// In fr, this message translates to:
  /// **'Vente'**
  String get saleAmount;

  /// No description provided for @lowStockLabel.
  ///
  /// In fr, this message translates to:
  /// **'Stock bas · seuil {quantity} {unit}'**
  String lowStockLabel(String quantity, String unit);

  /// No description provided for @productActions.
  ///
  /// In fr, this message translates to:
  /// **'Actions du produit'**
  String get productActions;

  /// No description provided for @edit.
  ///
  /// In fr, this message translates to:
  /// **'Modifier'**
  String get edit;

  /// No description provided for @adjustStock.
  ///
  /// In fr, this message translates to:
  /// **'Ajuster le stock'**
  String get adjustStock;

  /// No description provided for @recentSales.
  ///
  /// In fr, this message translates to:
  /// **'Ventes récentes'**
  String get recentSales;

  /// No description provided for @noSales.
  ///
  /// In fr, this message translates to:
  /// **'Aucune vente enregistrée.'**
  String get noSales;

  /// No description provided for @paid.
  ///
  /// In fr, this message translates to:
  /// **'Payée'**
  String get paid;

  /// No description provided for @credit.
  ///
  /// In fr, this message translates to:
  /// **'Crédit'**
  String get credit;

  /// No description provided for @saleReceived.
  ///
  /// In fr, this message translates to:
  /// **'reçu {amount}'**
  String saleReceived(String amount);

  /// No description provided for @purchaseHeading.
  ///
  /// In fr, this message translates to:
  /// **'Achats et approvisionnements'**
  String get purchaseHeading;

  /// No description provided for @noPurchases.
  ///
  /// In fr, this message translates to:
  /// **'Aucun achat enregistré.'**
  String get noPurchases;

  /// No description provided for @supplierUnknown.
  ///
  /// In fr, this message translates to:
  /// **'Fournisseur non renseigné'**
  String get supplierUnknown;

  /// No description provided for @purchaseReceived.
  ///
  /// In fr, this message translates to:
  /// **'reçu {amount}'**
  String purchaseReceived(String amount);

  /// No description provided for @purchaseDebt.
  ///
  /// In fr, this message translates to:
  /// **'Dette {amount}'**
  String purchaseDebt(String amount);

  /// No description provided for @newExpense.
  ///
  /// In fr, this message translates to:
  /// **'Nouvelle dépense'**
  String get newExpense;

  /// No description provided for @expenseReason.
  ///
  /// In fr, this message translates to:
  /// **'Motif (transport, loyer…)'**
  String get expenseReason;

  /// No description provided for @amountFCFA.
  ///
  /// In fr, this message translates to:
  /// **'Montant en FCFA'**
  String get amountFCFA;

  /// No description provided for @addExpense.
  ///
  /// In fr, this message translates to:
  /// **'Ajouter une dépense'**
  String get addExpense;

  /// No description provided for @noExpenses.
  ///
  /// In fr, this message translates to:
  /// **'Aucune dépense enregistrée.'**
  String get noExpenses;

  /// No description provided for @reportToday.
  ///
  /// In fr, this message translates to:
  /// **'Aujourd’hui'**
  String get reportToday;

  /// No description provided for @reportMonth.
  ///
  /// In fr, this message translates to:
  /// **'Ce mois-ci'**
  String get reportMonth;

  /// No description provided for @reportCustom.
  ///
  /// In fr, this message translates to:
  /// **'Période personnalisée'**
  String get reportCustom;

  /// No description provided for @chooseReportPeriod.
  ///
  /// In fr, this message translates to:
  /// **'Choisir la période du rapport'**
  String get chooseReportPeriod;

  /// No description provided for @apply.
  ///
  /// In fr, this message translates to:
  /// **'Appliquer'**
  String get apply;

  /// No description provided for @periodMax.
  ///
  /// In fr, this message translates to:
  /// **'La période du rapport ne peut pas dépasser un an.'**
  String get periodMax;

  /// No description provided for @pdfShared.
  ///
  /// In fr, this message translates to:
  /// **'Le rapport PDF est prêt à être partagé.'**
  String get pdfShared;

  /// No description provided for @pdfPreview.
  ///
  /// In fr, this message translates to:
  /// **'L’aperçu du rapport PDF est ouvert.'**
  String get pdfPreview;

  /// No description provided for @pdfFailed.
  ///
  /// In fr, this message translates to:
  /// **'Impossible de préparer le rapport PDF.'**
  String get pdfFailed;

  /// No description provided for @reportUnavailable.
  ///
  /// In fr, this message translates to:
  /// **'Le rapport de cette période est indisponible.'**
  String get reportUnavailable;

  /// No description provided for @retry.
  ///
  /// In fr, this message translates to:
  /// **'Réessayer'**
  String get retry;

  /// No description provided for @reportDateRange.
  ///
  /// In fr, this message translates to:
  /// **'{period} · du {start} au {end} UTC'**
  String reportDateRange(String end, String period, String start);

  /// No description provided for @preparing.
  ///
  /// In fr, this message translates to:
  /// **'Préparation…'**
  String get preparing;

  /// No description provided for @sharePDF.
  ///
  /// In fr, this message translates to:
  /// **'Partager le PDF'**
  String get sharePDF;

  /// No description provided for @printSavePDF.
  ///
  /// In fr, this message translates to:
  /// **'Imprimer / enregistrer PDF'**
  String get printSavePDF;

  /// No description provided for @pdfOnly.
  ///
  /// In fr, this message translates to:
  /// **'Le rapport comprend la synthèse, les ventes et les dépenses. Export disponible uniquement au format PDF.'**
  String get pdfOnly;

  /// No description provided for @reportSales.
  ///
  /// In fr, this message translates to:
  /// **'Ventes (chiffre d’affaires)'**
  String get reportSales;

  /// No description provided for @reportCashReceived.
  ///
  /// In fr, this message translates to:
  /// **'Argent effectivement reçu'**
  String get reportCashReceived;

  /// No description provided for @reportSoldCost.
  ///
  /// In fr, this message translates to:
  /// **'Coût des produits vendus'**
  String get reportSoldCost;

  /// No description provided for @reportGrossMargin.
  ///
  /// In fr, this message translates to:
  /// **'Marge brute estimée'**
  String get reportGrossMargin;

  /// No description provided for @reportExpenses.
  ///
  /// In fr, this message translates to:
  /// **'Dépenses courantes'**
  String get reportExpenses;

  /// No description provided for @reportProfit.
  ///
  /// In fr, this message translates to:
  /// **'Bénéfice estimé'**
  String get reportProfit;

  /// No description provided for @reportDisclaimer.
  ///
  /// In fr, this message translates to:
  /// **'Résumé local de gestion. Les montants de marge et de bénéfice sont estimatifs; ce document ne remplace pas une comptabilité réglementaire.'**
  String get reportDisclaimer;

  /// No description provided for @weekPeriod.
  ///
  /// In fr, this message translates to:
  /// **'7 jours'**
  String get weekPeriod;

  /// No description provided for @purchasesUnavailable.
  ///
  /// In fr, this message translates to:
  /// **'Achats indisponibles : {error}'**
  String purchasesUnavailable(String error);

  /// No description provided for @backendNotConfigured.
  ///
  /// In fr, this message translates to:
  /// **'CIME n’est pas configuré'**
  String get backendNotConfigured;

  /// No description provided for @environmentServicesMissing.
  ///
  /// In fr, this message translates to:
  /// **'Les services nécessaires à cette version ne sont pas configurés. Installez une version préparée pour votre environnement.'**
  String get environmentServicesMissing;

  /// No description provided for @recoverAccount.
  ///
  /// In fr, this message translates to:
  /// **'Récupérer mon compte'**
  String get recoverAccount;

  /// No description provided for @verifiedAccountEmail.
  ///
  /// In fr, this message translates to:
  /// **'E-mail vérifié du compte'**
  String get verifiedAccountEmail;

  /// No description provided for @sendRecoveryLink.
  ///
  /// In fr, this message translates to:
  /// **'Envoyer le lien'**
  String get sendRecoveryLink;

  /// No description provided for @recoveryLinkIfKnown.
  ///
  /// In fr, this message translates to:
  /// **'Si cette adresse est associée à un compte, un lien de récupération va lui être envoyé.'**
  String get recoveryLinkIfKnown;

  /// No description provided for @recoveryRequestFailed.
  ///
  /// In fr, this message translates to:
  /// **'Demande impossible. Vérifiez la connexion puis réessayez.'**
  String get recoveryRequestFailed;

  /// No description provided for @resetPasswordTitle.
  ///
  /// In fr, this message translates to:
  /// **'Réinitialiser le mot de passe'**
  String get resetPasswordTitle;

  /// No description provided for @passwordEightHint.
  ///
  /// In fr, this message translates to:
  /// **'Choisissez un mot de passe d’au moins 8 caractères.'**
  String get passwordEightHint;

  /// No description provided for @newPassword.
  ///
  /// In fr, this message translates to:
  /// **'Nouveau mot de passe'**
  String get newPassword;

  /// No description provided for @confirmPassword.
  ///
  /// In fr, this message translates to:
  /// **'Confirmer le mot de passe'**
  String get confirmPassword;

  /// No description provided for @passwordEightError.
  ///
  /// In fr, this message translates to:
  /// **'Utilisez au moins 8 caractères.'**
  String get passwordEightError;

  /// No description provided for @passwordMismatch.
  ///
  /// In fr, this message translates to:
  /// **'Les mots de passe ne correspondent pas.'**
  String get passwordMismatch;

  /// No description provided for @passwordUpdated.
  ///
  /// In fr, this message translates to:
  /// **'Votre mot de passe a été mis à jour.'**
  String get passwordUpdated;

  /// No description provided for @passwordUpdateFailed.
  ///
  /// In fr, this message translates to:
  /// **'Mise à jour impossible. Réessayez.'**
  String get passwordUpdateFailed;

  /// No description provided for @saving.
  ///
  /// In fr, this message translates to:
  /// **'Enregistrement…'**
  String get saving;

  /// No description provided for @refresh.
  ///
  /// In fr, this message translates to:
  /// **'Actualiser'**
  String get refresh;

  /// No description provided for @subscriptionStatus.
  ///
  /// In fr, this message translates to:
  /// **'État : {status}'**
  String subscriptionStatus(String status);

  /// No description provided for @expiresAt.
  ///
  /// In fr, this message translates to:
  /// **'Échéance : {date}'**
  String expiresAt(String date);

  /// No description provided for @gracePeriod.
  ///
  /// In fr, this message translates to:
  /// **'Délai de grâce : {days} jours'**
  String gracePeriod(String days);

  /// No description provided for @quotaUsed.
  ///
  /// In fr, this message translates to:
  /// **'Quotas utilisés'**
  String get quotaUsed;

  /// No description provided for @quotaProducts.
  ///
  /// In fr, this message translates to:
  /// **'Produits actifs'**
  String get quotaProducts;

  /// No description provided for @quotaOperations.
  ///
  /// In fr, this message translates to:
  /// **'Opérations ce mois-ci'**
  String get quotaOperations;

  /// No description provided for @quotaOpenCredits.
  ///
  /// In fr, this message translates to:
  /// **'Crédits clients ouverts'**
  String get quotaOpenCredits;

  /// No description provided for @quotaHistory.
  ///
  /// In fr, this message translates to:
  /// **'Historique visible (jours)'**
  String get quotaHistory;

  /// No description provided for @quotaTrackingUnavailable.
  ///
  /// In fr, this message translates to:
  /// **'Suivi indisponible'**
  String get quotaTrackingUnavailable;

  /// No description provided for @quotaRemaining.
  ///
  /// In fr, this message translates to:
  /// **'Restant : {count}'**
  String quotaRemaining(String count);

  /// No description provided for @featureTitle.
  ///
  /// In fr, this message translates to:
  /// **'Fonctionnalités'**
  String get featureTitle;

  /// No description provided for @featureIncluded.
  ///
  /// In fr, this message translates to:
  /// **'Disponible · incluse'**
  String get featureIncluded;

  /// No description provided for @featurePartially.
  ///
  /// In fr, this message translates to:
  /// **'Partiellement disponible'**
  String get featurePartially;

  /// No description provided for @featurePlannedUnavailable.
  ///
  /// In fr, this message translates to:
  /// **'Prévue au forfait · pas encore disponible'**
  String get featurePlannedUnavailable;

  /// No description provided for @featureNotIncluded.
  ///
  /// In fr, this message translates to:
  /// **'Non incluse'**
  String get featureNotIncluded;

  /// No description provided for @paymentSecureTitle.
  ///
  /// In fr, this message translates to:
  /// **'Paiement sécurisé PayDunya'**
  String get paymentSecureTitle;

  /// No description provided for @paymentSandboxNotice.
  ///
  /// In fr, this message translates to:
  /// **'PayDunya est raccordé au Sandbox. Aucun paiement réel ni abonnement commercial ne sera activé par ces essais. Le statut est confirmé par le backend auprès de PayDunya.'**
  String get paymentSandboxNotice;

  /// No description provided for @paySandbox.
  ///
  /// In fr, this message translates to:
  /// **'Payer avec PayDunya Sandbox'**
  String get paySandbox;

  /// No description provided for @requestPaidPlan.
  ///
  /// In fr, this message translates to:
  /// **'Demander une formule payante'**
  String get requestPaidPlan;

  /// No description provided for @manualPaymentInstruction.
  ///
  /// In fr, this message translates to:
  /// **'Demande de paiement manuel : effectuez le transfert uniquement après avoir confirmé les coordonnées officielles CIME, puis saisissez la référence pour vérification par un administrateur.'**
  String get manualPaymentInstruction;

  /// No description provided for @plan.
  ///
  /// In fr, this message translates to:
  /// **'Formule'**
  String get plan;

  /// No description provided for @billingPeriod.
  ///
  /// In fr, this message translates to:
  /// **'Périodicité'**
  String get billingPeriod;

  /// No description provided for @monthlyOne.
  ///
  /// In fr, this message translates to:
  /// **'Mensuel · 1 mensualité'**
  String get monthlyOne;

  /// No description provided for @annualConfigured.
  ///
  /// In fr, this message translates to:
  /// **'Annuel · tarif configuré'**
  String get annualConfigured;

  /// No description provided for @annualTenMonths.
  ///
  /// In fr, this message translates to:
  /// **'Annuel · 10 mensualités (2 offertes)'**
  String get annualTenMonths;

  /// No description provided for @annualDiscountInfo.
  ///
  /// In fr, this message translates to:
  /// **'Paiement annuel : 10 × le tarif mensuel, soit 2 mois offerts. Le montant final est calculé par le backend.'**
  String get annualDiscountInfo;

  /// No description provided for @paymentMethodLabel.
  ///
  /// In fr, this message translates to:
  /// **'Moyen utilisé'**
  String get paymentMethodLabel;

  /// No description provided for @transactionReference.
  ///
  /// In fr, this message translates to:
  /// **'Référence de transaction'**
  String get transactionReference;

  /// No description provided for @amountToDeclare.
  ///
  /// In fr, this message translates to:
  /// **'Montant à déclarer : {amount}'**
  String amountToDeclare(String amount);

  /// No description provided for @declarePayment.
  ///
  /// In fr, this message translates to:
  /// **'Déclarer un paiement déjà effectué'**
  String get declarePayment;

  /// No description provided for @paymentHistory.
  ///
  /// In fr, this message translates to:
  /// **'Historique des demandes'**
  String get paymentHistory;

  /// No description provided for @noPaymentRequests.
  ///
  /// In fr, this message translates to:
  /// **'Aucune demande enregistrée.'**
  String get noPaymentRequests;

  /// No description provided for @verifyPayment.
  ///
  /// In fr, this message translates to:
  /// **'Vérifier'**
  String get verifyPayment;

  /// No description provided for @paymentConfirmTitle.
  ///
  /// In fr, this message translates to:
  /// **'Déclarer le paiement'**
  String get paymentConfirmTitle;

  /// No description provided for @manualPaymentConfirmation.
  ///
  /// In fr, this message translates to:
  /// **'Confirmez-vous avoir payé {amount} FCFA pour {plan} ({months} mois) ? Vérifiez les coordonnées marchand CIME avant tout transfert. Cette demande restera en attente de vérification.'**
  String manualPaymentConfirmation(String amount, String months, String plan);

  /// No description provided for @sandboxConfirmTitle.
  ///
  /// In fr, this message translates to:
  /// **'Ouvrir le paiement PayDunya'**
  String get sandboxConfirmTitle;

  /// No description provided for @sandboxConfirmation.
  ///
  /// In fr, this message translates to:
  /// **'La demande Sandbox sera créée pour {amount} FCFA · {plan} · {months} mois. Le retour depuis PayDunya ne suffit pas à activer l’abonnement; CIME vérifiera le statut côté serveur.'**
  String sandboxConfirmation(String amount, String months, String plan);

  /// No description provided for @confirm.
  ///
  /// In fr, this message translates to:
  /// **'Confirmer'**
  String get confirm;

  /// No description provided for @selectPlanReference.
  ///
  /// In fr, this message translates to:
  /// **'Choisissez une formule et saisissez la référence fournie après le paiement.'**
  String get selectPlanReference;

  /// No description provided for @selectPlan.
  ///
  /// In fr, this message translates to:
  /// **'Choisissez une formule avant de continuer.'**
  String get selectPlan;

  /// No description provided for @paymentPendingStatus.
  ///
  /// In fr, this message translates to:
  /// **'Le paiement est en attente. Réessayez la vérification plus tard.'**
  String get paymentPendingStatus;

  /// No description provided for @paymentCheckStatus.
  ///
  /// In fr, this message translates to:
  /// **'Le paiement est {status}. Réessayez la vérification plus tard.'**
  String paymentCheckStatus(String status);

  /// No description provided for @planDiscovery.
  ///
  /// In fr, this message translates to:
  /// **'Découverte'**
  String get planDiscovery;

  /// No description provided for @planBasic.
  ///
  /// In fr, this message translates to:
  /// **'Basique'**
  String get planBasic;

  /// No description provided for @planStandard.
  ///
  /// In fr, this message translates to:
  /// **'Standard'**
  String get planStandard;

  /// No description provided for @planComplete.
  ///
  /// In fr, this message translates to:
  /// **'Complet'**
  String get planComplete;

  /// No description provided for @statusActive.
  ///
  /// In fr, this message translates to:
  /// **'Actif'**
  String get statusActive;

  /// No description provided for @statusPending.
  ///
  /// In fr, this message translates to:
  /// **'En attente'**
  String get statusPending;

  /// No description provided for @statusExpired.
  ///
  /// In fr, this message translates to:
  /// **'Expiré'**
  String get statusExpired;

  /// No description provided for @demoSubscriptionUnavailable.
  ///
  /// In fr, this message translates to:
  /// **'Données d’abonnement non disponibles en démonstration'**
  String get demoSubscriptionUnavailable;

  /// No description provided for @demoSubscriptionNotice.
  ///
  /// In fr, this message translates to:
  /// **'Cette démonstration affiche des tarifs et limites indicatifs. Aucun abonnement ni paiement n’est créé ou confirmé.'**
  String get demoSubscriptionNotice;

  /// No description provided for @monthUnit.
  ///
  /// In fr, this message translates to:
  /// **'mois'**
  String get monthUnit;

  /// No description provided for @yearUnit.
  ///
  /// In fr, this message translates to:
  /// **'12 mois'**
  String get yearUnit;

  /// No description provided for @noExpiration.
  ///
  /// In fr, this message translates to:
  /// **'aucune'**
  String get noExpiration;

  /// No description provided for @continueAction.
  ///
  /// In fr, this message translates to:
  /// **'Continuer'**
  String get continueAction;

  /// No description provided for @plansNotLoaded.
  ///
  /// In fr, this message translates to:
  /// **'Les données réelles de formule ne sont pas chargées.'**
  String get plansNotLoaded;

  /// No description provided for @quotaUnlimited.
  ///
  /// In fr, this message translates to:
  /// **'Illimité'**
  String get quotaUnlimited;

  /// No description provided for @quotaAvailable.
  ///
  /// In fr, this message translates to:
  /// **'Disponible'**
  String get quotaAvailable;

  /// No description provided for @quotaLimitReached.
  ///
  /// In fr, this message translates to:
  /// **'Limite atteinte'**
  String get quotaLimitReached;

  /// No description provided for @quotaAppliedHistory.
  ///
  /// In fr, this message translates to:
  /// **'Appliqué à l’historique de synchronisation'**
  String get quotaAppliedHistory;

  /// No description provided for @paymentCompleted.
  ///
  /// In fr, this message translates to:
  /// **'Terminé'**
  String get paymentCompleted;

  /// No description provided for @paymentFailed.
  ///
  /// In fr, this message translates to:
  /// **'Échec'**
  String get paymentFailed;

  /// No description provided for @paymentCanceled.
  ///
  /// In fr, this message translates to:
  /// **'Annulé'**
  String get paymentCanceled;

  /// No description provided for @phoneRecoveryTitle.
  ///
  /// In fr, this message translates to:
  /// **'Téléphone de récupération'**
  String get phoneRecoveryTitle;

  /// No description provided for @verifyYourNumber.
  ///
  /// In fr, this message translates to:
  /// **'Vérifiez votre numéro'**
  String get verifyYourNumber;

  /// No description provided for @addWhatsAppNumber.
  ///
  /// In fr, this message translates to:
  /// **'Ajouter un numéro WhatsApp'**
  String get addWhatsAppNumber;

  /// No description provided for @phoneLinkVerifiedSms.
  ///
  /// In fr, this message translates to:
  /// **'Saisissez le code envoyé par SMS au numéro {phone}. Après vérification, ce numéro pourra recevoir les codes de récupération sur WhatsApp.'**
  String phoneLinkVerifiedSms(String phone);

  /// No description provided for @phoneLinkDescription.
  ///
  /// In fr, this message translates to:
  /// **'Un SMS vérifie que vous contrôlez ce numéro. Ensuite, vous pourrez l’utiliser pour récupérer votre compte par WhatsApp.'**
  String get phoneLinkDescription;

  /// No description provided for @internationalNumber.
  ///
  /// In fr, this message translates to:
  /// **'Numéro international'**
  String get internationalNumber;

  /// No description provided for @smsCodeReceived.
  ///
  /// In fr, this message translates to:
  /// **'Code reçu par SMS'**
  String get smsCodeReceived;

  /// No description provided for @verifying.
  ///
  /// In fr, this message translates to:
  /// **'Vérification…'**
  String get verifying;

  /// No description provided for @verifyNumber.
  ///
  /// In fr, this message translates to:
  /// **'Vérifier le numéro'**
  String get verifyNumber;

  /// No description provided for @sendVerificationSms.
  ///
  /// In fr, this message translates to:
  /// **'Envoyer le SMS de vérification'**
  String get sendVerificationSms;

  /// No description provided for @whatsappRecoveryTitle.
  ///
  /// In fr, this message translates to:
  /// **'Récupération WhatsApp'**
  String get whatsappRecoveryTitle;

  /// No description provided for @enterWhatsappCode.
  ///
  /// In fr, this message translates to:
  /// **'Saisissez le code WhatsApp'**
  String get enterWhatsappCode;

  /// No description provided for @recoverMyAccount.
  ///
  /// In fr, this message translates to:
  /// **'Récupérer mon compte'**
  String get recoverMyAccount;

  /// No description provided for @ifPhoneAccountCodeSent.
  ///
  /// In fr, this message translates to:
  /// **'Si ce numéro est associé à un compte, le code a été envoyé sur WhatsApp.'**
  String get ifPhoneAccountCodeSent;

  /// No description provided for @phoneMustBeVerified.
  ///
  /// In fr, this message translates to:
  /// **'Le numéro doit déjà être vérifié dans votre compte CIME.'**
  String get phoneMustBeVerified;

  /// No description provided for @verifiedWhatsappNumber.
  ///
  /// In fr, this message translates to:
  /// **'Numéro WhatsApp vérifié'**
  String get verifiedWhatsappNumber;

  /// No description provided for @receivedCode.
  ///
  /// In fr, this message translates to:
  /// **'Code reçu'**
  String get receivedCode;

  /// No description provided for @verifyCodeContinue.
  ///
  /// In fr, this message translates to:
  /// **'Vérifier le code et continuer'**
  String get verifyCodeContinue;

  /// No description provided for @receiveWhatsappCode.
  ///
  /// In fr, this message translates to:
  /// **'Recevoir un code WhatsApp'**
  String get receiveWhatsappCode;

  /// No description provided for @phoneRequired.
  ///
  /// In fr, this message translates to:
  /// **'Saisissez un numéro de téléphone.'**
  String get phoneRequired;

  /// No description provided for @invalidPhone.
  ///
  /// In fr, this message translates to:
  /// **'Entrez un numéro international valide, par exemple +226 70 00 00 00.'**
  String get invalidPhone;

  /// No description provided for @enterReceivedCode.
  ///
  /// In fr, this message translates to:
  /// **'Entrez le code reçu.'**
  String get enterReceivedCode;

  /// No description provided for @verificationSmsFailed.
  ///
  /// In fr, this message translates to:
  /// **'Impossible d’envoyer le SMS de vérification. Vérifiez le numéro et réessayez.'**
  String get verificationSmsFailed;

  /// No description provided for @invalidExpiredCode.
  ///
  /// In fr, this message translates to:
  /// **'Code invalide ou expiré. Demandez un nouveau code.'**
  String get invalidExpiredCode;

  /// No description provided for @whatsappCodeRequestFailed.
  ///
  /// In fr, this message translates to:
  /// **'Impossible de demander un code pour le moment. Vérifiez le numéro et réessayez plus tard.'**
  String get whatsappCodeRequestFailed;

  /// No description provided for @supportTitle.
  ///
  /// In fr, this message translates to:
  /// **'Assistance et Support'**
  String get supportTitle;

  /// No description provided for @supportCanHelp.
  ///
  /// In fr, this message translates to:
  /// **'Nous pouvons vous aider'**
  String get supportCanHelp;

  /// No description provided for @supportReportTechnical.
  ///
  /// In fr, this message translates to:
  /// **'Signaler un problème technique'**
  String get supportReportTechnical;

  /// No description provided for @supportFeaturesHelp.
  ///
  /// In fr, this message translates to:
  /// **'Obtenir de l’aide sur les fonctionnalités'**
  String get supportFeaturesHelp;

  /// No description provided for @supportSubscriptionQuestion.
  ///
  /// In fr, this message translates to:
  /// **'Poser une question sur votre abonnement'**
  String get supportSubscriptionQuestion;

  /// No description provided for @supportUnconfigured.
  ///
  /// In fr, this message translates to:
  /// **'Le service de contact n’est pas configuré dans cette installation.'**
  String get supportUnconfigured;

  /// No description provided for @supportContactUnavailable.
  ///
  /// In fr, this message translates to:
  /// **'Le contact d’assistance est temporairement indisponible ({status}).'**
  String supportContactUnavailable(String status);

  /// No description provided for @supportContactLoadFailed.
  ///
  /// In fr, this message translates to:
  /// **'Impossible de charger les coordonnées d’assistance. Réessayez plus tard.'**
  String get supportContactLoadFailed;

  /// No description provided for @supportAdminNotConfigured.
  ///
  /// In fr, this message translates to:
  /// **'Le numéro WhatsApp du Super Administrateur n’a pas encore été configuré.'**
  String get supportAdminNotConfigured;

  /// No description provided for @businessWhatsappContact.
  ///
  /// In fr, this message translates to:
  /// **'Contact WhatsApp Business : {phone}'**
  String businessWhatsappContact(String phone);

  /// No description provided for @prepareRequest.
  ///
  /// In fr, this message translates to:
  /// **'Préparez votre demande'**
  String get prepareRequest;

  /// No description provided for @businessWorkspace.
  ///
  /// In fr, this message translates to:
  /// **'Entreprise / espace (modifiable)'**
  String get businessWorkspace;

  /// No description provided for @requestSubject.
  ///
  /// In fr, this message translates to:
  /// **'Objet de la demande'**
  String get requestSubject;

  /// No description provided for @supportTopicTechnical.
  ///
  /// In fr, this message translates to:
  /// **'Problème technique'**
  String get supportTopicTechnical;

  /// No description provided for @supportTopicFeatures.
  ///
  /// In fr, this message translates to:
  /// **'Aide sur les fonctionnalités'**
  String get supportTopicFeatures;

  /// No description provided for @supportTopicSubscription.
  ///
  /// In fr, this message translates to:
  /// **'Question sur mon abonnement'**
  String get supportTopicSubscription;

  /// No description provided for @supportTopicOther.
  ///
  /// In fr, this message translates to:
  /// **'Autre demande'**
  String get supportTopicOther;

  /// No description provided for @yourMessage.
  ///
  /// In fr, this message translates to:
  /// **'Votre message'**
  String get yourMessage;

  /// No description provided for @supportMessageSafetyHint.
  ///
  /// In fr, this message translates to:
  /// **'Décrivez votre demande. Ne saisissez aucun mot de passe ni code de vérification.'**
  String get supportMessageSafetyHint;

  /// No description provided for @supportMessageWillNotSend.
  ///
  /// In fr, this message translates to:
  /// **'Le message est préparé et reste modifiable. CIME ne l’envoie pas : WhatsApp s’ouvre seulement après votre action, puis vous choisissez vous-même de l’envoyer.'**
  String get supportMessageWillNotSend;

  /// No description provided for @contactAdminWhatsapp.
  ///
  /// In fr, this message translates to:
  /// **'Contacter le Super Administrateur sur WhatsApp'**
  String get contactAdminWhatsapp;

  /// No description provided for @whatsappOpenFallback.
  ///
  /// In fr, this message translates to:
  /// **'WhatsApp n’a pas pu s’ouvrir. Copiez le message ou réessayez depuis un navigateur compatible.'**
  String get whatsappOpenFallback;

  /// No description provided for @whatsappOpenFailed.
  ///
  /// In fr, this message translates to:
  /// **'Impossible d’ouvrir WhatsApp sur cet appareil.'**
  String get whatsappOpenFailed;

  /// No description provided for @phoneRecoveryGenericError.
  ///
  /// In fr, this message translates to:
  /// **'Une erreur est survenue. Vérifiez les informations et réessayez.'**
  String get phoneRecoveryGenericError;

  /// No description provided for @offlineAccessActive.
  ///
  /// In fr, this message translates to:
  /// **'Accès hors connexion sur cet appareil. Les changements seront envoyés au serveur au retour du réseau; certaines fonctions en ligne restent indisponibles.'**
  String get offlineAccessActive;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) => <String>[
    'de',
    'en',
    'es',
    'fr',
    'it',
    'pt',
  ].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'de':
      return AppLocalizationsDe();
    case 'en':
      return AppLocalizationsEn();
    case 'es':
      return AppLocalizationsEs();
    case 'fr':
      return AppLocalizationsFr();
    case 'it':
      return AppLocalizationsIt();
    case 'pt':
      return AppLocalizationsPt();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
