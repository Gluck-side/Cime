// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get tagline => 'Simple business management';

  @override
  String get home => 'Home';

  @override
  String get quickEntry => 'VIGIE';

  @override
  String get quickEntryAction => 'Describe or dictate an operation to VIGIE';

  @override
  String get marketplace => 'Marketplace';

  @override
  String get industryTools => 'Business tools';

  @override
  String get phoneOrEmail => 'Phone or email';

  @override
  String get phoneEmailHint => '+226 70 00 00 00 or name@example.com';

  @override
  String get emailAccountHelper =>
      'Use a personal email address to create an account.';

  @override
  String get passwordOrOldPin => 'Password';

  @override
  String get signIn => 'Sign in';

  @override
  String get signingIn => 'Signing in…';

  @override
  String get createAccountWithEmail => 'Create an account';

  @override
  String get createAccount => 'Create an account';

  @override
  String get creatingAccount => 'Creating account…';

  @override
  String get forgotPassword => 'Forgot password?';

  @override
  String get otherOptions => 'Other options';

  @override
  String get chooseRecoveryMethod =>
      'Choose how you want to recover your account.';

  @override
  String get signupWhatsappOtpSent =>
      'A confirmation code was sent on WhatsApp.';

  @override
  String get accountCreatedConfirmPhone =>
      'Account created. Confirm your phone number with the WhatsApp code.';

  @override
  String get recoverByEmail => 'Recover by email';

  @override
  String get recoverByWhatsApp => 'Recover through WhatsApp';

  @override
  String get demoMode => 'Try demo mode';

  @override
  String get termsPrivacy => 'Terms and privacy';

  @override
  String get displayAndLanguage => 'Language and display';

  @override
  String get language => 'Language';

  @override
  String get chooseLanguage => 'Choose the CIME language.';

  @override
  String get languageSaveFailed =>
      'The language is active, but could not be saved on this device.';

  @override
  String get theme => 'Theme';

  @override
  String get chooseTheme =>
      'Choose how CIME looks. “System” follows the light or dark mode set on your phone or computer.';

  @override
  String get themeSystem => 'System default';

  @override
  String get themeSystemDescription =>
      'Follow the theme set in your device settings.';

  @override
  String get themeLight => 'Light';

  @override
  String get themeLightDescription => 'Always use the light theme.';

  @override
  String get themeDark => 'Dark';

  @override
  String get themeDarkDescription => 'Always use the dark theme.';

  @override
  String get themeSaveFailed =>
      'The theme is active, but could not be saved on this device.';

  @override
  String get connectionRetry =>
      'Could not connect. Check your network and try again.';

  @override
  String get enterPassword => 'Enter your password.';

  @override
  String get passwordMin8 => 'The password must contain at least 8 characters.';

  @override
  String get accountCreatedConfirmEmail =>
      'Account created. Confirm your email address before signing in.';

  @override
  String get accountCreatedWelcome => 'Account created. Welcome to CIME.';

  @override
  String get products => 'Products';

  @override
  String get sales => 'Sales';

  @override
  String get purchases => 'Purchases';

  @override
  String get expenses => 'Expenses';

  @override
  String get reports => 'Reports';

  @override
  String get subscription => 'Subscription';

  @override
  String get team => 'Team';

  @override
  String get support => 'Help and support';

  @override
  String get profile => 'My profile';

  @override
  String get legalInfo => 'Legal information';

  @override
  String get noAccess => 'No features are available for this role.';

  @override
  String get dashboardGreeting => 'Hello 👋';

  @override
  String get dashboardIntro => 'Here are your business figures for today.';

  @override
  String get pendingSync => 'To sync';

  @override
  String get revenue => 'Revenue';

  @override
  String get cashReceived => 'Money received';

  @override
  String get receivablesCreated => 'Receivables created';

  @override
  String get grossMargin => 'Estimated gross margin';

  @override
  String get estimatedProfit => 'Estimated profit';

  @override
  String cashFlowToday(String amount) {
    return 'Net cash flow today: $amount';
  }

  @override
  String get cashFlowExplanation =>
      'This is the cash movement recorded today, not the total cash balance.';

  @override
  String get stockProducts => 'Products in stock';

  @override
  String get estimateCosts => 'Estimates depend on the purchase costs entered.';

  @override
  String get productAdd => 'Add a product';

  @override
  String get productName => 'Product name';

  @override
  String get nameRequired => 'Name is required';

  @override
  String get unitWithExample => 'Unit (bag, carton…)';

  @override
  String get purchasePrice => 'Purchase price (FCFA)';

  @override
  String get retailPriceDetail => 'Retail sale price (FCFA)';

  @override
  String get initialStock => 'Opening stock';

  @override
  String get alertThreshold => 'Alert threshold';

  @override
  String get cancel => 'Cancel';

  @override
  String get save => 'Save';

  @override
  String get productEdit => 'Edit product';

  @override
  String get unit => 'Unit';

  @override
  String get unitRequired => 'Unit is required';

  @override
  String get amountInvalid => 'Invalid amount';

  @override
  String get quantityInvalid => 'Invalid quantity';

  @override
  String get quantityPositive => 'Quantity must be positive.';

  @override
  String adjustStockFor(String name) {
    return 'Adjust stock for $name';
  }

  @override
  String get quantityVariation => 'Change (+ stock in, − stock out)';

  @override
  String get quantityExample => 'e.g. 2 or -0.5';

  @override
  String get adjustmentReason => 'Reason for adjustment';

  @override
  String get adjustmentReasonRequired =>
      'Reason is required (at least 3 characters)';

  @override
  String get archiveProduct => 'Archive product?';

  @override
  String archiveProductExplanation(String name) {
    return '$name will no longer be offered for new operations. Its history will be kept.';
  }

  @override
  String get archive => 'Archive';

  @override
  String get noProduct => 'No products.';

  @override
  String get addFirstItem => 'Add your first item.';

  @override
  String get myProducts => 'My products';

  @override
  String get purchaseAmount => 'Purchase';

  @override
  String get saleAmount => 'Sale';

  @override
  String lowStockLabel(String quantity, String unit) {
    return 'Low stock · threshold $quantity $unit';
  }

  @override
  String get productActions => 'Product actions';

  @override
  String get edit => 'Edit';

  @override
  String get adjustStock => 'Adjust stock';

  @override
  String get recentSales => 'Recent sales';

  @override
  String get noSales => 'No sales recorded.';

  @override
  String get paid => 'Paid';

  @override
  String get credit => 'Credit';

  @override
  String saleReceived(String amount) {
    return 'received $amount';
  }

  @override
  String get purchaseHeading => 'Purchases and supplies';

  @override
  String get noPurchases => 'No purchases recorded.';

  @override
  String get supplierUnknown => 'Supplier not specified';

  @override
  String purchaseReceived(String amount) {
    return 'received $amount';
  }

  @override
  String purchaseDebt(String amount) {
    return 'Debt $amount';
  }

  @override
  String get newExpense => 'New expense';

  @override
  String get expenseReason => 'Reason (transport, rent…)';

  @override
  String get amountFCFA => 'Amount in FCFA';

  @override
  String get addExpense => 'Add an expense';

  @override
  String get noExpenses => 'No expenses recorded.';

  @override
  String get reportToday => 'Today';

  @override
  String get reportMonth => 'This month';

  @override
  String get reportCustom => 'Custom period';

  @override
  String get chooseReportPeriod => 'Choose report period';

  @override
  String get apply => 'Apply';

  @override
  String get periodMax => 'The report period cannot exceed one year.';

  @override
  String get pdfShared => 'The PDF report is ready to share.';

  @override
  String get pdfPreview => 'The PDF report preview is open.';

  @override
  String get pdfFailed => 'Unable to prepare the PDF report.';

  @override
  String get reportUnavailable => 'The report for this period is unavailable.';

  @override
  String get retry => 'Retry';

  @override
  String reportDateRange(String end, String period, String start) {
    return '$period · $start to $end UTC';
  }

  @override
  String get preparing => 'Preparing…';

  @override
  String get sharePDF => 'Share PDF';

  @override
  String get printSavePDF => 'Print / save PDF';

  @override
  String get pdfOnly =>
      'The report includes the summary, sales, and expenses. Export is available in PDF format only.';

  @override
  String get reportSales => 'Sales (revenue)';

  @override
  String get reportCashReceived => 'Money actually received';

  @override
  String get reportSoldCost => 'Cost of products sold';

  @override
  String get reportGrossMargin => 'Estimated gross margin';

  @override
  String get reportExpenses => 'Operating expenses';

  @override
  String get reportProfit => 'Estimated profit';

  @override
  String get reportDisclaimer =>
      'Local management summary. Margin and profit amounts are estimates; this document does not replace regulated accounting.';

  @override
  String get weekPeriod => '7 days';

  @override
  String purchasesUnavailable(String error) {
    return 'Purchases unavailable: $error';
  }

  @override
  String get backendNotConfigured => 'CIME is not configured';

  @override
  String get environmentServicesMissing =>
      'The services required for this version are not configured. Install a build prepared for your environment.';

  @override
  String get recoverAccount => 'Recover my account';

  @override
  String get verifiedAccountEmail => 'Verified account email';

  @override
  String get sendRecoveryLink => 'Send link';

  @override
  String get recoveryLinkIfKnown =>
      'If this address is linked to an account, a recovery link will be sent to it.';

  @override
  String get recoveryRequestFailed =>
      'Request failed. Check your connection and try again.';

  @override
  String get resetPasswordTitle => 'Reset password';

  @override
  String get passwordEightHint =>
      'Choose a password with at least 8 characters.';

  @override
  String get newPassword => 'New password';

  @override
  String get confirmPassword => 'Confirm password';

  @override
  String get passwordEightError => 'Use at least 8 characters.';

  @override
  String get passwordMismatch => 'The passwords do not match.';

  @override
  String get passwordUpdated => 'Your password has been updated.';

  @override
  String get passwordUpdateFailed => 'Update failed. Try again.';

  @override
  String get saving => 'Saving…';

  @override
  String get refresh => 'Refresh';

  @override
  String subscriptionStatus(String status) {
    return 'Status: $status';
  }

  @override
  String expiresAt(String date) {
    return 'Expires: $date';
  }

  @override
  String gracePeriod(String days) {
    return 'Grace period: $days days';
  }

  @override
  String get quotaUsed => 'Quotas used';

  @override
  String get quotaProducts => 'Active products';

  @override
  String get quotaOperations => 'Operations this month';

  @override
  String get quotaOpenCredits => 'Open customer credits';

  @override
  String get quotaHistory => 'Visible history (days)';

  @override
  String get quotaTrackingUnavailable => 'Tracking unavailable';

  @override
  String quotaRemaining(String count) {
    return 'Remaining: $count';
  }

  @override
  String get featureTitle => 'Features';

  @override
  String get featureIncluded => 'Available · included';

  @override
  String get featurePartially => 'Partially available';

  @override
  String get featurePlannedUnavailable => 'Planned in plan · not yet available';

  @override
  String get featureNotIncluded => 'Not included';

  @override
  String get paymentSecureTitle => 'Secure PayDunya payment';

  @override
  String get paymentSandboxNotice =>
      'PayDunya is connected to the Sandbox. These tests will not activate real payments or commercial subscriptions. The backend confirms payment status with PayDunya.';

  @override
  String get paySandbox => 'Pay with PayDunya Sandbox';

  @override
  String get requestPaidPlan => 'Request a paid plan';

  @override
  String get manualPaymentInstruction =>
      'Manual payment request: transfer funds only after confirming CIME’s official merchant details, then enter the reference for an administrator to verify.';

  @override
  String get plan => 'Plan';

  @override
  String get billingPeriod => 'Billing period';

  @override
  String get monthlyOne => 'Monthly · 1 monthly payment';

  @override
  String get annualConfigured => 'Annual · configured price';

  @override
  String get annualTenMonths => 'Annual · 10 monthly payments (2 free)';

  @override
  String get annualDiscountInfo =>
      'Annual payment: 10 × the monthly price, giving you 2 months free. The backend calculates the final amount.';

  @override
  String get paymentMethodLabel => 'Payment method';

  @override
  String get transactionReference => 'Transaction reference';

  @override
  String amountToDeclare(String amount) {
    return 'Amount to report: $amount';
  }

  @override
  String get declarePayment => 'Report a payment already made';

  @override
  String get paymentHistory => 'Payment request history';

  @override
  String get noPaymentRequests => 'No requests recorded.';

  @override
  String get verifyPayment => 'Verify';

  @override
  String get paymentConfirmTitle => 'Report payment';

  @override
  String manualPaymentConfirmation(String amount, String months, String plan) {
    return 'Confirm that you paid $amount FCFA for $plan ($months months)? Check CIME’s merchant details before transferring. This request will remain pending verification.';
  }

  @override
  String get sandboxConfirmTitle => 'Open PayDunya payment';

  @override
  String sandboxConfirmation(String amount, String months, String plan) {
    return 'A Sandbox request will be created for $amount FCFA · $plan · $months months. Returning from PayDunya does not activate the subscription; CIME will verify the status on the server.';
  }

  @override
  String get confirm => 'Confirm';

  @override
  String get selectPlanReference =>
      'Choose a plan and enter the reference provided after payment.';

  @override
  String get selectPlan => 'Choose a plan before continuing.';

  @override
  String get paymentPendingStatus =>
      'Payment is pending. Try verifying it again later.';

  @override
  String paymentCheckStatus(String status) {
    return 'Payment is $status. Try verifying it again later.';
  }

  @override
  String get planDiscovery => 'Discovery';

  @override
  String get planBasic => 'Basic';

  @override
  String get planStandard => 'Standard';

  @override
  String get planComplete => 'Complete';

  @override
  String get statusActive => 'Active';

  @override
  String get statusPending => 'Pending';

  @override
  String get statusExpired => 'Expired';

  @override
  String get demoSubscriptionUnavailable =>
      'Subscription data is unavailable in demo mode';

  @override
  String get demoSubscriptionNotice =>
      'This demo shows example prices and limits. It does not create or confirm a subscription or payment.';

  @override
  String get monthUnit => 'month';

  @override
  String get yearUnit => '12 months';

  @override
  String get noExpiration => 'none';

  @override
  String get continueAction => 'Continue';

  @override
  String get plansNotLoaded => 'Live plan data could not be loaded.';

  @override
  String get quotaUnlimited => 'Unlimited';

  @override
  String get quotaAvailable => 'Available';

  @override
  String get quotaLimitReached => 'Limit reached';

  @override
  String get quotaAppliedHistory => 'Applied to sync history';

  @override
  String get paymentCompleted => 'Completed';

  @override
  String get paymentFailed => 'Failed';

  @override
  String get paymentCanceled => 'Canceled';

  @override
  String get phoneRecoveryTitle => 'Recovery phone';

  @override
  String get verifyYourNumber => 'Verify your number';

  @override
  String get addWhatsAppNumber => 'Add a WhatsApp number';

  @override
  String phoneLinkVerifiedSms(String phone) {
    return 'Enter the SMS code sent to $phone. After verification, this number can receive WhatsApp account recovery codes.';
  }

  @override
  String get phoneLinkDescription =>
      'An SMS verifies that you control this number. You can then use it to recover your account through WhatsApp.';

  @override
  String get internationalNumber => 'International phone number';

  @override
  String get smsCodeReceived => 'Code received by SMS';

  @override
  String get verifying => 'Verifying…';

  @override
  String get verifyNumber => 'Verify number';

  @override
  String get sendVerificationSms => 'Send verification SMS';

  @override
  String get whatsappRecoveryTitle => 'WhatsApp recovery';

  @override
  String get enterWhatsappCode => 'Enter the WhatsApp code';

  @override
  String get recoverMyAccount => 'Recover my account';

  @override
  String get ifPhoneAccountCodeSent =>
      'If this number is linked to an account, a code has been sent to WhatsApp.';

  @override
  String get phoneMustBeVerified =>
      'This number must already be verified on your CIME account.';

  @override
  String get verifiedWhatsappNumber => 'Verified WhatsApp number';

  @override
  String get receivedCode => 'Code received';

  @override
  String get verifyCodeContinue => 'Verify code and continue';

  @override
  String get receiveWhatsappCode => 'Receive a WhatsApp code';

  @override
  String get phoneRequired => 'Enter a phone number.';

  @override
  String get invalidPhone =>
      'Enter a valid international number, for example +226 70 00 00 00.';

  @override
  String get enterReceivedCode => 'Enter the code you received.';

  @override
  String get verificationSmsFailed =>
      'Unable to send the verification SMS. Check the number and try again.';

  @override
  String get invalidExpiredCode =>
      'Invalid or expired code. Request a new code.';

  @override
  String get whatsappCodeRequestFailed =>
      'Unable to request a code right now. Check the number and try again later.';

  @override
  String get supportTitle => 'Help and support';

  @override
  String get supportCanHelp => 'We can help you';

  @override
  String get supportReportTechnical => 'Report a technical issue';

  @override
  String get supportFeaturesHelp => 'Get help with features';

  @override
  String get supportSubscriptionQuestion =>
      'Ask a question about your subscription';

  @override
  String get supportUnconfigured =>
      'The contact service is not configured in this installation.';

  @override
  String supportContactUnavailable(String status) {
    return 'Support contact is temporarily unavailable ($status).';
  }

  @override
  String get supportContactLoadFailed =>
      'Unable to load support contact details. Try again later.';

  @override
  String get supportAdminNotConfigured =>
      'The Super Administrator’s WhatsApp number has not been configured yet.';

  @override
  String businessWhatsappContact(String phone) {
    return 'Business WhatsApp contact: $phone';
  }

  @override
  String get prepareRequest => 'Prepare your request';

  @override
  String get businessWorkspace => 'Business / workspace (editable)';

  @override
  String get requestSubject => 'Request topic';

  @override
  String get supportTopicTechnical => 'Technical issue';

  @override
  String get supportTopicFeatures => 'Help with features';

  @override
  String get supportTopicSubscription => 'Subscription question';

  @override
  String get supportTopicOther => 'Other request';

  @override
  String get yourMessage => 'Your message';

  @override
  String get supportMessageSafetyHint =>
      'Describe your request. Do not enter any password or verification code.';

  @override
  String get supportMessageWillNotSend =>
      'The message is prepared and remains editable. CIME does not send it: WhatsApp opens only after you act, and you choose whether to send it.';

  @override
  String get contactAdminWhatsapp =>
      'Contact the Super Administrator on WhatsApp';

  @override
  String get whatsappOpenFallback =>
      'WhatsApp could not open. Copy the message or try again from a compatible browser.';

  @override
  String get whatsappOpenFailed => 'Unable to open WhatsApp on this device.';

  @override
  String get phoneRecoveryGenericError =>
      'Something went wrong. Check the information and try again.';

  @override
  String get offlineAccessActive =>
      'Offline access is active on this device. Changes will be sent to the server when the connection returns; some online features are unavailable.';
}
