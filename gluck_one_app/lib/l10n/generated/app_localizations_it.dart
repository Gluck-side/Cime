// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Italian (`it`).
class AppLocalizationsIt extends AppLocalizations {
  AppLocalizationsIt([String locale = 'it']) : super(locale);

  @override
  String get tagline => 'Gestione semplice della tua attività';

  @override
  String get home => 'Home';

  @override
  String get quickEntry => 'VIGIE';

  @override
  String get quickEntryAction => 'Descrivi o detta un’operazione a VIGIE';

  @override
  String get marketplace => 'Marketplace';

  @override
  String get industryTools => 'Strumenti per l’attività';

  @override
  String get phoneOrEmail => 'Telefono o e-mail';

  @override
  String get phoneEmailHint => '+226 70 00 00 00 o nome@esempio.it';

  @override
  String get emailAccountHelper =>
      'Per creare un account, usa un indirizzo e-mail personale.';

  @override
  String get passwordOrOldPin => 'Password';

  @override
  String get signIn => 'Accedi';

  @override
  String get signingIn => 'Accesso in corso…';

  @override
  String get createAccountWithEmail => 'Crea un account';

  @override
  String get createAccount => 'Crea un account';

  @override
  String get creatingAccount => 'Creazione dell’account…';

  @override
  String get forgotPassword => 'Password dimenticata?';

  @override
  String get otherOptions => 'Altre opzioni';

  @override
  String get chooseRecoveryMethod => 'Scegli come recuperare il tuo account.';

  @override
  String get signupWhatsappOtpSent =>
      'È stato inviato un codice di conferma su WhatsApp.';

  @override
  String get accountCreatedConfirmPhone =>
      'Account creato. Conferma il numero con il codice WhatsApp.';

  @override
  String get recoverByEmail => 'Recupera tramite e-mail';

  @override
  String get recoverByWhatsApp => 'Recupera tramite WhatsApp';

  @override
  String get demoMode => 'Prova la modalità demo';

  @override
  String get termsPrivacy => 'Termini e privacy';

  @override
  String get displayAndLanguage => 'Lingua e visualizzazione';

  @override
  String get language => 'Lingua';

  @override
  String get chooseLanguage => 'Scegli la lingua di CIME.';

  @override
  String get languageSaveFailed =>
      'La lingua è attiva, ma non è stato possibile salvarla su questo dispositivo.';

  @override
  String get theme => 'Tema';

  @override
  String get chooseTheme =>
      'Scegli l’aspetto di CIME. «Sistema» segue la modalità chiara o scura del tuo telefono o computer.';

  @override
  String get themeSystem => 'Come sul dispositivo';

  @override
  String get themeSystemDescription =>
      'Segue il tema impostato nelle preferenze del dispositivo.';

  @override
  String get themeLight => 'Chiaro';

  @override
  String get themeLightDescription => 'Usa sempre il tema chiaro.';

  @override
  String get themeDark => 'Scuro';

  @override
  String get themeDarkDescription => 'Usa sempre il tema scuro.';

  @override
  String get themeSaveFailed =>
      'Il tema è attivo, ma non è stato possibile salvarlo su questo dispositivo.';

  @override
  String get connectionRetry =>
      'Connessione impossibile. Controlla la rete e riprova.';

  @override
  String get enterPassword => 'Inserisci la password.';

  @override
  String get passwordMin8 => 'La password deve contenere almeno 8 caratteri.';

  @override
  String get accountCreatedConfirmEmail =>
      'Account creato. Conferma il tuo indirizzo e-mail prima di accedere.';

  @override
  String get accountCreatedWelcome => 'Account creato. Benvenuto in CIME.';

  @override
  String get products => 'Prodotti';

  @override
  String get sales => 'Vendite';

  @override
  String get purchases => 'Acquisti';

  @override
  String get expenses => 'Spese';

  @override
  String get reports => 'Report';

  @override
  String get subscription => 'Abbonamento';

  @override
  String get team => 'Team';

  @override
  String get support => 'Assistenza e supporto';

  @override
  String get profile => 'Il mio profilo';

  @override
  String get legalInfo => 'Informazioni legali';

  @override
  String get noAccess => 'Nessuna funzione è disponibile per questo ruolo.';

  @override
  String get dashboardGreeting => 'Buongiorno 👋';

  @override
  String get dashboardIntro => 'Ecco i dati della tua attività di oggi.';

  @override
  String get pendingSync => 'Da sincronizzare';

  @override
  String get revenue => 'Fatturato';

  @override
  String get cashReceived => 'Denaro ricevuto';

  @override
  String get receivablesCreated => 'Crediti creati';

  @override
  String get grossMargin => 'Margine lordo stimato';

  @override
  String get estimatedProfit => 'Utile stimato';

  @override
  String cashFlowToday(String amount) {
    return 'Flusso di cassa netto di oggi: $amount';
  }

  @override
  String get cashFlowExplanation =>
      'Questo è il movimento di cassa registrato oggi, non il saldo totale in cassa.';

  @override
  String get stockProducts => 'Prodotti in magazzino';

  @override
  String get estimateCosts =>
      'Le stime dipendono dai costi di acquisto inseriti.';

  @override
  String get productAdd => 'Aggiungi un prodotto';

  @override
  String get productName => 'Nome del prodotto';

  @override
  String get nameRequired => 'Il nome è obbligatorio';

  @override
  String get unitWithExample => 'Unità (sacco, cartone…)';

  @override
  String get purchasePrice => 'Prezzo di acquisto (FCFA)';

  @override
  String get retailPriceDetail => 'Prezzo di vendita al dettaglio (FCFA)';

  @override
  String get initialStock => 'Scorta iniziale';

  @override
  String get alertThreshold => 'Soglia di avviso';

  @override
  String get cancel => 'Annulla';

  @override
  String get save => 'Salva';

  @override
  String get productEdit => 'Modifica prodotto';

  @override
  String get unit => 'Unità';

  @override
  String get unitRequired => 'L’unità è obbligatoria';

  @override
  String get amountInvalid => 'Importo non valido';

  @override
  String get quantityInvalid => 'Quantità non valida';

  @override
  String get quantityPositive => 'La quantità deve essere positiva.';

  @override
  String adjustStockFor(String name) {
    return 'Regola la scorta di $name';
  }

  @override
  String get quantityVariation => 'Variazione (+ carico, − scarico)';

  @override
  String get quantityExample => 'Es. 2 o -0,5';

  @override
  String get adjustmentReason => 'Motivo della rettifica';

  @override
  String get adjustmentReasonRequired =>
      'Motivo obbligatorio (almeno 3 caratteri)';

  @override
  String get archiveProduct => 'Archiviare il prodotto?';

  @override
  String archiveProductExplanation(String name) {
    return '$name non sarà più proposto per le nuove operazioni. La cronologia sarà conservata.';
  }

  @override
  String get archive => 'Archivia';

  @override
  String get noProduct => 'Nessun prodotto.';

  @override
  String get addFirstItem => 'Aggiungi il tuo primo articolo.';

  @override
  String get myProducts => 'I miei prodotti';

  @override
  String get purchaseAmount => 'Acquisto';

  @override
  String get saleAmount => 'Vendita';

  @override
  String lowStockLabel(String quantity, String unit) {
    return 'Scorta bassa · soglia $quantity $unit';
  }

  @override
  String get productActions => 'Azioni prodotto';

  @override
  String get edit => 'Modifica';

  @override
  String get adjustStock => 'Regola la scorta';

  @override
  String get recentSales => 'Vendite recenti';

  @override
  String get noSales => 'Nessuna vendita registrata.';

  @override
  String get paid => 'Pagata';

  @override
  String get credit => 'Credito';

  @override
  String saleReceived(String amount) {
    return 'ricevuto $amount';
  }

  @override
  String get purchaseHeading => 'Acquisti e rifornimenti';

  @override
  String get noPurchases => 'Nessun acquisto registrato.';

  @override
  String get supplierUnknown => 'Fornitore non specificato';

  @override
  String purchaseReceived(String amount) {
    return 'ricevuto $amount';
  }

  @override
  String purchaseDebt(String amount) {
    return 'Debito $amount';
  }

  @override
  String get newExpense => 'Nuova spesa';

  @override
  String get expenseReason => 'Motivo (trasporto, affitto…)';

  @override
  String get amountFCFA => 'Importo in FCFA';

  @override
  String get addExpense => 'Aggiungi una spesa';

  @override
  String get noExpenses => 'Nessuna spesa registrata.';

  @override
  String get reportToday => 'Oggi';

  @override
  String get reportMonth => 'Questo mese';

  @override
  String get reportCustom => 'Periodo personalizzato';

  @override
  String get chooseReportPeriod => 'Scegli il periodo del rapporto';

  @override
  String get apply => 'Applica';

  @override
  String get periodMax => 'Il periodo del rapporto non può superare un anno.';

  @override
  String get pdfShared => 'Il rapporto PDF è pronto per essere condiviso.';

  @override
  String get pdfPreview => 'L’anteprima del rapporto PDF è aperta.';

  @override
  String get pdfFailed => 'Impossibile preparare il rapporto PDF.';

  @override
  String get reportUnavailable =>
      'Il rapporto per questo periodo non è disponibile.';

  @override
  String get retry => 'Riprova';

  @override
  String reportDateRange(String end, String period, String start) {
    return '$period · dal $start al $end UTC';
  }

  @override
  String get preparing => 'Preparazione…';

  @override
  String get sharePDF => 'Condividi PDF';

  @override
  String get printSavePDF => 'Stampa / salva PDF';

  @override
  String get pdfOnly =>
      'Il rapporto include il riepilogo, le vendite e le spese. L’esportazione è disponibile solo in formato PDF.';

  @override
  String get reportSales => 'Vendite (fatturato)';

  @override
  String get reportCashReceived => 'Denaro effettivamente ricevuto';

  @override
  String get reportSoldCost => 'Costo dei prodotti venduti';

  @override
  String get reportGrossMargin => 'Margine lordo stimato';

  @override
  String get reportExpenses => 'Spese correnti';

  @override
  String get reportProfit => 'Utile stimato';

  @override
  String get reportDisclaimer =>
      'Riepilogo gestionale locale. I margini e gli utili sono stimati; questo documento non sostituisce una contabilità regolamentare.';

  @override
  String get weekPeriod => '7 giorni';

  @override
  String purchasesUnavailable(String error) {
    return 'Acquisti non disponibili: $error';
  }

  @override
  String get backendNotConfigured => 'CIME non è configurato';

  @override
  String get environmentServicesMissing =>
      'I servizi necessari per questa versione non sono configurati. Installa una versione preparata per il tuo ambiente.';

  @override
  String get recoverAccount => 'Recupera il mio account';

  @override
  String get verifiedAccountEmail => 'E-mail verificata dell’account';

  @override
  String get sendRecoveryLink => 'Invia il link';

  @override
  String get recoveryLinkIfKnown =>
      'Se questo indirizzo è associato a un account, verrà inviato un link di recupero.';

  @override
  String get recoveryRequestFailed =>
      'Richiesta non riuscita. Controlla la connessione e riprova.';

  @override
  String get resetPasswordTitle => 'Reimposta la password';

  @override
  String get passwordEightHint => 'Scegli una password di almeno 8 caratteri.';

  @override
  String get newPassword => 'Nuova password';

  @override
  String get confirmPassword => 'Conferma la password';

  @override
  String get passwordEightError => 'Usa almeno 8 caratteri.';

  @override
  String get passwordMismatch => 'Le password non corrispondono.';

  @override
  String get passwordUpdated => 'La password è stata aggiornata.';

  @override
  String get passwordUpdateFailed => 'Aggiornamento non riuscito. Riprova.';

  @override
  String get saving => 'Salvataggio…';

  @override
  String get refresh => 'Aggiorna';

  @override
  String subscriptionStatus(String status) {
    return 'Stato: $status';
  }

  @override
  String expiresAt(String date) {
    return 'Scadenza: $date';
  }

  @override
  String gracePeriod(String days) {
    return 'Periodo di tolleranza: $days giorni';
  }

  @override
  String get quotaUsed => 'Quote utilizzate';

  @override
  String get quotaProducts => 'Prodotti attivi';

  @override
  String get quotaOperations => 'Operazioni questo mese';

  @override
  String get quotaOpenCredits => 'Crediti clienti aperti';

  @override
  String get quotaHistory => 'Cronologia visibile (giorni)';

  @override
  String get quotaTrackingUnavailable => 'Monitoraggio non disponibile';

  @override
  String quotaRemaining(String count) {
    return 'Rimanenti: $count';
  }

  @override
  String get featureTitle => 'Funzionalità';

  @override
  String get featureIncluded => 'Disponibile · inclusa';

  @override
  String get featurePartially => 'Parzialmente disponibile';

  @override
  String get featurePlannedUnavailable =>
      'Prevista nel piano · non ancora disponibile';

  @override
  String get featureNotIncluded => 'Non inclusa';

  @override
  String get paymentSecureTitle => 'Pagamento sicuro PayDunya';

  @override
  String get paymentSandboxNotice =>
      'PayDunya è collegato al Sandbox. Questi test non attivano pagamenti reali né abbonamenti commerciali. Il backend conferma lo stato del pagamento con PayDunya.';

  @override
  String get paySandbox => 'Paga con PayDunya Sandbox';

  @override
  String get requestPaidPlan => 'Richiedi un piano a pagamento';

  @override
  String get manualPaymentInstruction =>
      'Richiesta di pagamento manuale: effettua il trasferimento solo dopo aver verificato i dati ufficiali del commerciante CIME, poi inserisci il riferimento per la verifica dell’amministratore.';

  @override
  String get plan => 'Piano';

  @override
  String get billingPeriod => 'Periodicità';

  @override
  String get monthlyOne => 'Mensile · 1 rata';

  @override
  String get annualConfigured => 'Annuale · prezzo configurato';

  @override
  String get annualTenMonths => 'Annuale · 10 rate mensili (2 gratuite)';

  @override
  String get annualDiscountInfo =>
      'Pagamento annuale: 10 × il prezzo mensile, con 2 mesi gratuiti. L’importo finale è calcolato dal backend.';

  @override
  String get paymentMethodLabel => 'Metodo di pagamento';

  @override
  String get transactionReference => 'Riferimento della transazione';

  @override
  String amountToDeclare(String amount) {
    return 'Importo da dichiarare: $amount';
  }

  @override
  String get declarePayment => 'Dichiara un pagamento già effettuato';

  @override
  String get paymentHistory => 'Storico delle richieste';

  @override
  String get noPaymentRequests => 'Nessuna richiesta registrata.';

  @override
  String get verifyPayment => 'Verifica';

  @override
  String get paymentConfirmTitle => 'Dichiara il pagamento';

  @override
  String manualPaymentConfirmation(String amount, String months, String plan) {
    return 'Confermi di aver pagato $amount FCFA per $plan ($months mesi)? Verifica i dati del commerciante CIME prima del trasferimento. La richiesta resterà in attesa di verifica.';
  }

  @override
  String get sandboxConfirmTitle => 'Apri il pagamento PayDunya';

  @override
  String sandboxConfirmation(String amount, String months, String plan) {
    return 'Verrà creata una richiesta Sandbox di $amount FCFA · $plan · $months mesi. Il ritorno da PayDunya non attiva l’abbonamento; CIME verificherà lo stato sul server.';
  }

  @override
  String get confirm => 'Conferma';

  @override
  String get selectPlanReference =>
      'Scegli un piano e inserisci il riferimento fornito dopo il pagamento.';

  @override
  String get selectPlan => 'Scegli un piano prima di continuare.';

  @override
  String get paymentPendingStatus =>
      'Il pagamento è in attesa. Riprova la verifica più tardi.';

  @override
  String paymentCheckStatus(String status) {
    return 'Il pagamento è $status. Riprova la verifica più tardi.';
  }

  @override
  String get planDiscovery => 'Scoperta';

  @override
  String get planBasic => 'Base';

  @override
  String get planStandard => 'Standard';

  @override
  String get planComplete => 'Completo';

  @override
  String get statusActive => 'Attivo';

  @override
  String get statusPending => 'In attesa';

  @override
  String get statusExpired => 'Scaduto';

  @override
  String get demoSubscriptionUnavailable =>
      'Dati dell’abbonamento non disponibili in modalità demo';

  @override
  String get demoSubscriptionNotice =>
      'Questa demo mostra prezzi e limiti d’esempio. Non crea né conferma abbonamenti o pagamenti.';

  @override
  String get monthUnit => 'mese';

  @override
  String get yearUnit => '12 mesi';

  @override
  String get noExpiration => 'nessuna';

  @override
  String get continueAction => 'Continua';

  @override
  String get plansNotLoaded =>
      'Impossibile caricare i dati aggiornati dei piani.';

  @override
  String get quotaUnlimited => 'Illimitato';

  @override
  String get quotaAvailable => 'Disponibile';

  @override
  String get quotaLimitReached => 'Limite raggiunto';

  @override
  String get quotaAppliedHistory =>
      'Applicato alla cronologia di sincronizzazione';

  @override
  String get paymentCompleted => 'Completato';

  @override
  String get paymentFailed => 'Non riuscito';

  @override
  String get paymentCanceled => 'Annullato';

  @override
  String get phoneRecoveryTitle => 'Telefono di recupero';

  @override
  String get verifyYourNumber => 'Verifica il tuo numero';

  @override
  String get addWhatsAppNumber => 'Aggiungi un numero WhatsApp';

  @override
  String phoneLinkVerifiedSms(String phone) {
    return 'Inserisci il codice SMS inviato al numero $phone. Dopo la verifica, questo numero potrà ricevere i codici di recupero WhatsApp.';
  }

  @override
  String get phoneLinkDescription =>
      'Un SMS verifica che controlli questo numero. Poi potrai usarlo per recuperare l’account tramite WhatsApp.';

  @override
  String get internationalNumber => 'Numero internazionale';

  @override
  String get smsCodeReceived => 'Codice ricevuto via SMS';

  @override
  String get verifying => 'Verifica in corso…';

  @override
  String get verifyNumber => 'Verifica numero';

  @override
  String get sendVerificationSms => 'Invia SMS di verifica';

  @override
  String get whatsappRecoveryTitle => 'Recupero tramite WhatsApp';

  @override
  String get enterWhatsappCode => 'Inserisci il codice WhatsApp';

  @override
  String get recoverMyAccount => 'Recupera il mio account';

  @override
  String get ifPhoneAccountCodeSent =>
      'Se questo numero è associato a un account, è stato inviato un codice su WhatsApp.';

  @override
  String get phoneMustBeVerified =>
      'Il numero deve essere già verificato nel tuo account CIME.';

  @override
  String get verifiedWhatsappNumber => 'Numero WhatsApp verificato';

  @override
  String get receivedCode => 'Codice ricevuto';

  @override
  String get verifyCodeContinue => 'Verifica il codice e continua';

  @override
  String get receiveWhatsappCode => 'Ricevi un codice WhatsApp';

  @override
  String get phoneRequired => 'Inserisci un numero di telefono.';

  @override
  String get invalidPhone =>
      'Inserisci un numero internazionale valido, ad esempio +226 70 00 00 00.';

  @override
  String get enterReceivedCode => 'Inserisci il codice ricevuto.';

  @override
  String get verificationSmsFailed =>
      'Impossibile inviare l’SMS di verifica. Controlla il numero e riprova.';

  @override
  String get invalidExpiredCode =>
      'Codice non valido o scaduto. Richiedi un nuovo codice.';

  @override
  String get whatsappCodeRequestFailed =>
      'Impossibile richiedere un codice al momento. Controlla il numero e riprova più tardi.';

  @override
  String get supportTitle => 'Assistenza e supporto';

  @override
  String get supportCanHelp => 'Possiamo aiutarti';

  @override
  String get supportReportTechnical => 'Segnala un problema tecnico';

  @override
  String get supportFeaturesHelp => 'Ricevi assistenza sulle funzionalità';

  @override
  String get supportSubscriptionQuestion =>
      'Fai una domanda sul tuo abbonamento';

  @override
  String get supportUnconfigured =>
      'Il servizio di contatto non è configurato in questa installazione.';

  @override
  String supportContactUnavailable(String status) {
    return 'Il contatto di assistenza è temporaneamente non disponibile ($status).';
  }

  @override
  String get supportContactLoadFailed =>
      'Impossibile caricare i contatti dell’assistenza. Riprova più tardi.';

  @override
  String get supportAdminNotConfigured =>
      'Il numero WhatsApp del Super Amministratore non è ancora stato configurato.';

  @override
  String businessWhatsappContact(String phone) {
    return 'Contatto WhatsApp Business: $phone';
  }

  @override
  String get prepareRequest => 'Prepara la tua richiesta';

  @override
  String get businessWorkspace => 'Attività / spazio (modificabile)';

  @override
  String get requestSubject => 'Oggetto della richiesta';

  @override
  String get supportTopicTechnical => 'Problema tecnico';

  @override
  String get supportTopicFeatures => 'Aiuto sulle funzionalità';

  @override
  String get supportTopicSubscription => 'Domanda sull’abbonamento';

  @override
  String get supportTopicOther => 'Altra richiesta';

  @override
  String get yourMessage => 'Il tuo messaggio';

  @override
  String get supportMessageSafetyHint =>
      'Descrivi la richiesta. Non inserire password o codici di verifica.';

  @override
  String get supportMessageWillNotSend =>
      'Il messaggio viene preparato e resta modificabile. CIME non lo invia: WhatsApp si apre solo dopo la tua azione e sarai tu a decidere se inviarlo.';

  @override
  String get contactAdminWhatsapp =>
      'Contatta il Super Amministratore su WhatsApp';

  @override
  String get whatsappOpenFallback =>
      'Impossibile aprire WhatsApp. Copia il messaggio o riprova da un browser compatibile.';

  @override
  String get whatsappOpenFailed =>
      'Impossibile aprire WhatsApp su questo dispositivo.';

  @override
  String get phoneRecoveryGenericError =>
      'Si è verificato un errore. Controlla i dati e riprova.';

  @override
  String get offlineAccessActive =>
      'L’accesso offline è attivo su questo dispositivo. Le modifiche verranno inviate al server quando la connessione sarà ripristinata; alcune funzioni online non sono disponibili.';
}
