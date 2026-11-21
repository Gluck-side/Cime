// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for German (`de`).
class AppLocalizationsDe extends AppLocalizations {
  AppLocalizationsDe([String locale = 'de']) : super(locale);

  @override
  String get tagline => 'Einfache Verwaltung Ihres Geschäfts';

  @override
  String get home => 'Startseite';

  @override
  String get quickEntry => 'VIGIE';

  @override
  String get quickEntryAction =>
      'Beschreiben oder diktieren Sie einen Vorgang an VIGIE';

  @override
  String get marketplace => 'Marktplatz';

  @override
  String get industryTools => 'Geschäftswerkzeuge';

  @override
  String get phoneOrEmail => 'Telefon oder E-Mail';

  @override
  String get phoneEmailHint => '+226 70 00 00 00 oder name@beispiel.de';

  @override
  String get emailAccountHelper =>
      'Verwenden Sie für die Kontoerstellung eine persönliche E-Mail-Adresse.';

  @override
  String get passwordOrOldPin => 'Passwort';

  @override
  String get signIn => 'Anmelden';

  @override
  String get signingIn => 'Anmeldung…';

  @override
  String get createAccountWithEmail => 'Konto erstellen';

  @override
  String get createAccount => 'Konto erstellen';

  @override
  String get creatingAccount => 'Konto wird erstellt…';

  @override
  String get forgotPassword => 'Passwort vergessen?';

  @override
  String get otherOptions => 'Weitere Optionen';

  @override
  String get chooseRecoveryMethod =>
      'Wählen Sie, wie Sie Ihr Konto wiederherstellen möchten.';

  @override
  String get signupWhatsappOtpSent =>
      'Ein Bestätigungscode wurde per WhatsApp gesendet.';

  @override
  String get accountCreatedConfirmPhone =>
      'Konto erstellt. Bestätigen Sie Ihre Telefonnummer mit dem WhatsApp-Code.';

  @override
  String get recoverByEmail => 'Per E-Mail wiederherstellen';

  @override
  String get recoverByWhatsApp => 'Über WhatsApp wiederherstellen';

  @override
  String get demoMode => 'Demomodus ausprobieren';

  @override
  String get termsPrivacy => 'Nutzungsbedingungen und Datenschutz';

  @override
  String get displayAndLanguage => 'Sprache und Darstellung';

  @override
  String get language => 'Sprache';

  @override
  String get chooseLanguage => 'Wählen Sie die Sprache von CIME.';

  @override
  String get languageSaveFailed =>
      'Die Sprache ist aktiv, konnte aber nicht auf diesem Gerät gespeichert werden.';

  @override
  String get theme => 'Design';

  @override
  String get chooseTheme =>
      'Wählen Sie das Erscheinungsbild von CIME. „System“ folgt dem hellen oder dunklen Modus Ihres Geräts.';

  @override
  String get themeSystem => 'Wie auf dem Gerät';

  @override
  String get themeSystemDescription =>
      'Verwendet das in den Geräteeinstellungen festgelegte Design.';

  @override
  String get themeLight => 'Hell';

  @override
  String get themeLightDescription => 'Verwendet immer das helle Design.';

  @override
  String get themeDark => 'Dunkel';

  @override
  String get themeDarkDescription => 'Verwendet immer das dunkle Design.';

  @override
  String get themeSaveFailed =>
      'Das Design ist aktiv, konnte aber nicht auf diesem Gerät gespeichert werden.';

  @override
  String get connectionRetry =>
      'Verbindung fehlgeschlagen. Prüfen Sie das Netzwerk und versuchen Sie es erneut.';

  @override
  String get enterPassword => 'Geben Sie Ihr Passwort ein.';

  @override
  String get passwordMin8 =>
      'Das Passwort muss mindestens 8 Zeichen enthalten.';

  @override
  String get accountCreatedConfirmEmail =>
      'Konto erstellt. Bestätigen Sie Ihre E-Mail-Adresse, bevor Sie sich anmelden.';

  @override
  String get accountCreatedWelcome => 'Konto erstellt. Willkommen bei CIME.';

  @override
  String get products => 'Produkte';

  @override
  String get sales => 'Verkäufe';

  @override
  String get purchases => 'Einkäufe';

  @override
  String get expenses => 'Ausgaben';

  @override
  String get reports => 'Berichte';

  @override
  String get subscription => 'Abonnement';

  @override
  String get team => 'Team';

  @override
  String get support => 'Hilfe und Support';

  @override
  String get profile => 'Mein Profil';

  @override
  String get legalInfo => 'Rechtliche Informationen';

  @override
  String get noAccess => 'Für diese Rolle sind keine Funktionen verfügbar.';

  @override
  String get dashboardGreeting => 'Guten Tag 👋';

  @override
  String get dashboardIntro => 'Hier sehen Sie die heutigen Geschäftszahlen.';

  @override
  String get pendingSync => 'Zu synchronisieren';

  @override
  String get revenue => 'Umsatz';

  @override
  String get cashReceived => 'Eingenommenes Geld';

  @override
  String get receivablesCreated => 'Neue Forderungen';

  @override
  String get grossMargin => 'Geschätzte Bruttomarge';

  @override
  String get estimatedProfit => 'Geschätzter Gewinn';

  @override
  String cashFlowToday(String amount) {
    return 'Netto-Cashflow heute: $amount';
  }

  @override
  String get cashFlowExplanation =>
      'Dies sind die heute erfassten Geldbewegungen, nicht der gesamte Kassenbestand.';

  @override
  String get stockProducts => 'Lagerprodukte';

  @override
  String get estimateCosts =>
      'Die Schätzungen hängen von den eingegebenen Einkaufskosten ab.';

  @override
  String get productAdd => 'Produkt hinzufügen';

  @override
  String get productName => 'Produktname';

  @override
  String get nameRequired => 'Name erforderlich';

  @override
  String get unitWithExample => 'Einheit (Sack, Karton …)';

  @override
  String get purchasePrice => 'Einkaufspreis (FCFA)';

  @override
  String get retailPriceDetail => 'Einzelverkaufspreis (FCFA)';

  @override
  String get initialStock => 'Anfangsbestand';

  @override
  String get alertThreshold => 'Warnschwelle';

  @override
  String get cancel => 'Abbrechen';

  @override
  String get save => 'Speichern';

  @override
  String get productEdit => 'Produkt bearbeiten';

  @override
  String get unit => 'Einheit';

  @override
  String get unitRequired => 'Einheit erforderlich';

  @override
  String get amountInvalid => 'Ungültiger Betrag';

  @override
  String get quantityInvalid => 'Ungültige Menge';

  @override
  String get quantityPositive => 'Die Menge muss positiv sein.';

  @override
  String adjustStockFor(String name) {
    return 'Bestand anpassen: $name';
  }

  @override
  String get quantityVariation => 'Änderung (+ Zugang, − Abgang)';

  @override
  String get quantityExample => 'z. B. 2 oder -0,5';

  @override
  String get adjustmentReason => 'Grund der Anpassung';

  @override
  String get adjustmentReasonRequired =>
      'Grund erforderlich (mindestens 3 Zeichen)';

  @override
  String get archiveProduct => 'Produkt archivieren?';

  @override
  String archiveProductExplanation(String name) {
    return '$name wird bei neuen Vorgängen nicht mehr angeboten. Der Verlauf bleibt erhalten.';
  }

  @override
  String get archive => 'Archivieren';

  @override
  String get noProduct => 'Keine Produkte.';

  @override
  String get addFirstItem => 'Fügen Sie Ihren ersten Artikel hinzu.';

  @override
  String get myProducts => 'Meine Produkte';

  @override
  String get purchaseAmount => 'Einkauf';

  @override
  String get saleAmount => 'Verkauf';

  @override
  String lowStockLabel(String quantity, String unit) {
    return 'Niedriger Bestand · Schwelle $quantity $unit';
  }

  @override
  String get productActions => 'Produktaktionen';

  @override
  String get edit => 'Bearbeiten';

  @override
  String get adjustStock => 'Bestand anpassen';

  @override
  String get recentSales => 'Letzte Verkäufe';

  @override
  String get noSales => 'Keine Verkäufe erfasst.';

  @override
  String get paid => 'Bezahlt';

  @override
  String get credit => 'Kredit';

  @override
  String saleReceived(String amount) {
    return 'erhalten $amount';
  }

  @override
  String get purchaseHeading => 'Einkäufe und Warenbeschaffung';

  @override
  String get noPurchases => 'Keine Einkäufe erfasst.';

  @override
  String get supplierUnknown => 'Lieferant nicht angegeben';

  @override
  String purchaseReceived(String amount) {
    return 'erhalten $amount';
  }

  @override
  String purchaseDebt(String amount) {
    return 'Schuld $amount';
  }

  @override
  String get newExpense => 'Neue Ausgabe';

  @override
  String get expenseReason => 'Grund (Transport, Miete …)';

  @override
  String get amountFCFA => 'Betrag in FCFA';

  @override
  String get addExpense => 'Ausgabe hinzufügen';

  @override
  String get noExpenses => 'Keine Ausgaben erfasst.';

  @override
  String get reportToday => 'Heute';

  @override
  String get reportMonth => 'Dieser Monat';

  @override
  String get reportCustom => 'Benutzerdefinierter Zeitraum';

  @override
  String get chooseReportPeriod => 'Berichtszeitraum auswählen';

  @override
  String get apply => 'Anwenden';

  @override
  String get periodMax =>
      'Der Berichtszeitraum darf ein Jahr nicht überschreiten.';

  @override
  String get pdfShared => 'Der PDF-Bericht kann jetzt geteilt werden.';

  @override
  String get pdfPreview => 'Die PDF-Berichtsvorschau ist geöffnet.';

  @override
  String get pdfFailed => 'Der PDF-Bericht konnte nicht erstellt werden.';

  @override
  String get reportUnavailable =>
      'Der Bericht für diesen Zeitraum ist nicht verfügbar.';

  @override
  String get retry => 'Erneut versuchen';

  @override
  String reportDateRange(String end, String period, String start) {
    return '$period · vom $start bis $end UTC';
  }

  @override
  String get preparing => 'Wird vorbereitet …';

  @override
  String get sharePDF => 'PDF teilen';

  @override
  String get printSavePDF => 'Drucken / als PDF speichern';

  @override
  String get pdfOnly =>
      'Der Bericht enthält die Übersicht, Verkäufe und Ausgaben. Der Export ist nur als PDF verfügbar.';

  @override
  String get reportSales => 'Verkäufe (Umsatz)';

  @override
  String get reportCashReceived => 'Tatsächlich erhaltenes Geld';

  @override
  String get reportSoldCost => 'Kosten der verkauften Produkte';

  @override
  String get reportGrossMargin => 'Geschätzte Bruttomarge';

  @override
  String get reportExpenses => 'Laufende Ausgaben';

  @override
  String get reportProfit => 'Geschätzter Gewinn';

  @override
  String get reportDisclaimer =>
      'Lokale Verwaltungsübersicht. Margen und Gewinne sind Schätzungen; dieses Dokument ersetzt keine gesetzlich vorgeschriebene Buchhaltung.';

  @override
  String get weekPeriod => '7 Tage';

  @override
  String purchasesUnavailable(String error) {
    return 'Einkäufe nicht verfügbar: $error';
  }

  @override
  String get backendNotConfigured => 'CIME ist nicht konfiguriert';

  @override
  String get environmentServicesMissing =>
      'Die für diese Version erforderlichen Dienste sind nicht konfiguriert. Installieren Sie eine für Ihre Umgebung vorbereitete Version.';

  @override
  String get recoverAccount => 'Konto wiederherstellen';

  @override
  String get verifiedAccountEmail => 'Bestätigte Konto-E-Mail';

  @override
  String get sendRecoveryLink => 'Link senden';

  @override
  String get recoveryLinkIfKnown =>
      'Wenn diese Adresse mit einem Konto verknüpft ist, wird ein Wiederherstellungslink gesendet.';

  @override
  String get recoveryRequestFailed =>
      'Anfrage fehlgeschlagen. Prüfen Sie die Verbindung und versuchen Sie es erneut.';

  @override
  String get resetPasswordTitle => 'Passwort zurücksetzen';

  @override
  String get passwordEightHint =>
      'Wählen Sie ein Passwort mit mindestens 8 Zeichen.';

  @override
  String get newPassword => 'Neues Passwort';

  @override
  String get confirmPassword => 'Passwort bestätigen';

  @override
  String get passwordEightError => 'Verwenden Sie mindestens 8 Zeichen.';

  @override
  String get passwordMismatch => 'Die Passwörter stimmen nicht überein.';

  @override
  String get passwordUpdated => 'Ihr Passwort wurde aktualisiert.';

  @override
  String get passwordUpdateFailed =>
      'Aktualisierung fehlgeschlagen. Versuchen Sie es erneut.';

  @override
  String get saving => 'Wird gespeichert …';

  @override
  String get refresh => 'Aktualisieren';

  @override
  String subscriptionStatus(String status) {
    return 'Status: $status';
  }

  @override
  String expiresAt(String date) {
    return 'Läuft ab: $date';
  }

  @override
  String gracePeriod(String days) {
    return 'Kulanzzeit: $days Tage';
  }

  @override
  String get quotaUsed => 'Verwendete Kontingente';

  @override
  String get quotaProducts => 'Aktive Produkte';

  @override
  String get quotaOperations => 'Vorgänge in diesem Monat';

  @override
  String get quotaOpenCredits => 'Offene Kundenkredite';

  @override
  String get quotaHistory => 'Sichtbarer Verlauf (Tage)';

  @override
  String get quotaTrackingUnavailable => 'Erfassung nicht verfügbar';

  @override
  String quotaRemaining(String count) {
    return 'Übrig: $count';
  }

  @override
  String get featureTitle => 'Funktionen';

  @override
  String get featureIncluded => 'Verfügbar · enthalten';

  @override
  String get featurePartially => 'Teilweise verfügbar';

  @override
  String get featurePlannedUnavailable =>
      'Im Tarif vorgesehen · noch nicht verfügbar';

  @override
  String get featureNotIncluded => 'Nicht enthalten';

  @override
  String get paymentSecureTitle => 'Sichere PayDunya-Zahlung';

  @override
  String get paymentSandboxNotice =>
      'PayDunya ist mit der Sandbox verbunden. Diese Tests aktivieren weder echte Zahlungen noch kommerzielle Abonnements. Das Backend bestätigt den Zahlungsstatus bei PayDunya.';

  @override
  String get paySandbox => 'Mit PayDunya Sandbox bezahlen';

  @override
  String get requestPaidPlan => 'Kostenpflichtigen Tarif anfragen';

  @override
  String get manualPaymentInstruction =>
      'Manuelle Zahlungsanfrage: Überweisen Sie erst, nachdem Sie die offiziellen CIME-Händlerdaten bestätigt haben. Geben Sie anschließend die Referenz zur Prüfung durch einen Administrator ein.';

  @override
  String get plan => 'Tarif';

  @override
  String get billingPeriod => 'Abrechnungszeitraum';

  @override
  String get monthlyOne => 'Monatlich · 1 Monatsrate';

  @override
  String get annualConfigured => 'Jährlich · konfigurierter Preis';

  @override
  String get annualTenMonths => 'Jährlich · 10 Monatsraten (2 gratis)';

  @override
  String get annualDiscountInfo =>
      'Jährliche Zahlung: 10 × Monatspreis, also 2 Monate gratis. Den Endbetrag berechnet das Backend.';

  @override
  String get paymentMethodLabel => 'Zahlungsart';

  @override
  String get transactionReference => 'Transaktionsreferenz';

  @override
  String amountToDeclare(String amount) {
    return 'Zu meldender Betrag: $amount';
  }

  @override
  String get declarePayment => 'Bereits erfolgte Zahlung melden';

  @override
  String get paymentHistory => 'Verlauf der Zahlungsanfragen';

  @override
  String get noPaymentRequests => 'Keine Anfragen erfasst.';

  @override
  String get verifyPayment => 'Prüfen';

  @override
  String get paymentConfirmTitle => 'Zahlung melden';

  @override
  String manualPaymentConfirmation(String amount, String months, String plan) {
    return 'Bestätigen Sie die Zahlung von $amount FCFA für $plan ($months Monate)? Prüfen Sie vor der Überweisung die Händlerdaten von CIME. Diese Anfrage muss noch bestätigt werden.';
  }

  @override
  String get sandboxConfirmTitle => 'PayDunya-Zahlung öffnen';

  @override
  String sandboxConfirmation(String amount, String months, String plan) {
    return 'Eine Sandbox-Anfrage über $amount FCFA · $plan · $months Monate wird erstellt. Die Rückkehr von PayDunya aktiviert das Abo nicht; CIME prüft den Status auf dem Server.';
  }

  @override
  String get confirm => 'Bestätigen';

  @override
  String get selectPlanReference =>
      'Wählen Sie einen Tarif und geben Sie die nach der Zahlung angezeigte Referenz ein.';

  @override
  String get selectPlan => 'Wählen Sie zuerst einen Tarif.';

  @override
  String get paymentPendingStatus =>
      'Die Zahlung ist noch offen. Prüfen Sie den Status später erneut.';

  @override
  String paymentCheckStatus(String status) {
    return 'Die Zahlung ist $status. Prüfen Sie den Status später erneut.';
  }

  @override
  String get planDiscovery => 'Entdecken';

  @override
  String get planBasic => 'Basis';

  @override
  String get planStandard => 'Standard';

  @override
  String get planComplete => 'Komplett';

  @override
  String get statusActive => 'Aktiv';

  @override
  String get statusPending => 'Ausstehend';

  @override
  String get statusExpired => 'Abgelaufen';

  @override
  String get demoSubscriptionUnavailable =>
      'Abonnementdaten sind im Demomodus nicht verfügbar';

  @override
  String get demoSubscriptionNotice =>
      'Diese Demo zeigt Beispielpreise und Limits. Sie erstellt oder bestätigt kein Abonnement und keine Zahlung.';

  @override
  String get monthUnit => 'Monat';

  @override
  String get yearUnit => '12 Monate';

  @override
  String get noExpiration => 'keine';

  @override
  String get continueAction => 'Weiter';

  @override
  String get plansNotLoaded =>
      'Aktuelle Tarifdaten konnten nicht geladen werden.';

  @override
  String get quotaUnlimited => 'Unbegrenzt';

  @override
  String get quotaAvailable => 'Verfügbar';

  @override
  String get quotaLimitReached => 'Limit erreicht';

  @override
  String get quotaAppliedHistory => 'Auf Synchronisierungsverlauf angewendet';

  @override
  String get paymentCompleted => 'Abgeschlossen';

  @override
  String get paymentFailed => 'Fehlgeschlagen';

  @override
  String get paymentCanceled => 'Abgebrochen';

  @override
  String get phoneRecoveryTitle => 'Wiederherstellungstelefon';

  @override
  String get verifyYourNumber => 'Nummer bestätigen';

  @override
  String get addWhatsAppNumber => 'WhatsApp-Nummer hinzufügen';

  @override
  String phoneLinkVerifiedSms(String phone) {
    return 'Geben Sie den SMS-Code ein, der an $phone gesendet wurde. Nach der Bestätigung kann diese Nummer WhatsApp-Codes zur Kontowiederherstellung empfangen.';
  }

  @override
  String get phoneLinkDescription =>
      'Eine SMS bestätigt, dass Sie diese Nummer kontrollieren. Danach können Sie damit Ihr Konto über WhatsApp wiederherstellen.';

  @override
  String get internationalNumber => 'Internationale Telefonnummer';

  @override
  String get smsCodeReceived => 'Per SMS empfangener Code';

  @override
  String get verifying => 'Wird überprüft …';

  @override
  String get verifyNumber => 'Nummer bestätigen';

  @override
  String get sendVerificationSms => 'Bestätigungs-SMS senden';

  @override
  String get whatsappRecoveryTitle => 'WhatsApp-Kontowiederherstellung';

  @override
  String get enterWhatsappCode => 'WhatsApp-Code eingeben';

  @override
  String get recoverMyAccount => 'Mein Konto wiederherstellen';

  @override
  String get ifPhoneAccountCodeSent =>
      'Wenn diese Nummer mit einem Konto verknüpft ist, wurde ein Code per WhatsApp gesendet.';

  @override
  String get phoneMustBeVerified =>
      'Diese Nummer muss bereits in Ihrem CIME-Konto bestätigt sein.';

  @override
  String get verifiedWhatsappNumber => 'Bestätigte WhatsApp-Nummer';

  @override
  String get receivedCode => 'Empfangener Code';

  @override
  String get verifyCodeContinue => 'Code bestätigen und fortfahren';

  @override
  String get receiveWhatsappCode => 'WhatsApp-Code erhalten';

  @override
  String get phoneRequired => 'Geben Sie eine Telefonnummer ein.';

  @override
  String get invalidPhone =>
      'Geben Sie eine gültige internationale Nummer ein, zum Beispiel +226 70 00 00 00.';

  @override
  String get enterReceivedCode => 'Geben Sie den empfangenen Code ein.';

  @override
  String get verificationSmsFailed =>
      'Die Bestätigungs-SMS konnte nicht gesendet werden. Prüfen Sie die Nummer und versuchen Sie es erneut.';

  @override
  String get invalidExpiredCode =>
      'Ungültiger oder abgelaufener Code. Fordern Sie einen neuen an.';

  @override
  String get whatsappCodeRequestFailed =>
      'Der Code kann momentan nicht angefordert werden. Prüfen Sie die Nummer und versuchen Sie es später erneut.';

  @override
  String get supportTitle => 'Hilfe und Support';

  @override
  String get supportCanHelp => 'Wir helfen Ihnen gern';

  @override
  String get supportReportTechnical => 'Technisches Problem melden';

  @override
  String get supportFeaturesHelp => 'Hilfe zu Funktionen erhalten';

  @override
  String get supportSubscriptionQuestion => 'Frage zum Abonnement stellen';

  @override
  String get supportUnconfigured =>
      'Der Kontaktdienst ist in dieser Installation nicht eingerichtet.';

  @override
  String supportContactUnavailable(String status) {
    return 'Der Supportkontakt ist vorübergehend nicht verfügbar ($status).';
  }

  @override
  String get supportContactLoadFailed =>
      'Die Support-Kontaktdaten konnten nicht geladen werden. Versuchen Sie es später erneut.';

  @override
  String get supportAdminNotConfigured =>
      'Die WhatsApp-Nummer des Superadministrators wurde noch nicht eingerichtet.';

  @override
  String businessWhatsappContact(String phone) {
    return 'Geschäftliche WhatsApp-Kontakt: $phone';
  }

  @override
  String get prepareRequest => 'Anfrage vorbereiten';

  @override
  String get businessWorkspace => 'Unternehmen / Arbeitsbereich (bearbeitbar)';

  @override
  String get requestSubject => 'Anliegen';

  @override
  String get supportTopicTechnical => 'Technisches Problem';

  @override
  String get supportTopicFeatures => 'Hilfe zu Funktionen';

  @override
  String get supportTopicSubscription => 'Frage zum Abonnement';

  @override
  String get supportTopicOther => 'Sonstige Anfrage';

  @override
  String get yourMessage => 'Ihre Nachricht';

  @override
  String get supportMessageSafetyHint =>
      'Beschreiben Sie Ihr Anliegen. Geben Sie kein Passwort und keinen Bestätigungscode ein.';

  @override
  String get supportMessageWillNotSend =>
      'Die Nachricht wird vorbereitet und bleibt bearbeitbar. CIME sendet sie nicht: WhatsApp wird erst nach Ihrer Aktion geöffnet; Sie entscheiden selbst, ob Sie sie senden.';

  @override
  String get contactAdminWhatsapp =>
      'Superadministrator über WhatsApp kontaktieren';

  @override
  String get whatsappOpenFallback =>
      'WhatsApp konnte nicht geöffnet werden. Kopieren Sie die Nachricht oder versuchen Sie es in einem kompatiblen Browser erneut.';

  @override
  String get whatsappOpenFailed =>
      'WhatsApp kann auf diesem Gerät nicht geöffnet werden.';

  @override
  String get phoneRecoveryGenericError =>
      'Ein Fehler ist aufgetreten. Prüfen Sie die Angaben und versuchen Sie es erneut.';

  @override
  String get offlineAccessActive =>
      'Offlinezugriff ist auf diesem Gerät aktiv. Änderungen werden bei wiederhergestellter Verbindung an den Server gesendet; einige Onlinefunktionen sind nicht verfügbar.';
}
