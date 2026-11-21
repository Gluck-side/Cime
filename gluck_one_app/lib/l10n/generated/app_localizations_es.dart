// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Spanish Castilian (`es`).
class AppLocalizationsEs extends AppLocalizations {
  AppLocalizationsEs([String locale = 'es']) : super(locale);

  @override
  String get tagline => 'Gestión sencilla de tu actividad';

  @override
  String get home => 'Inicio';

  @override
  String get quickEntry => 'VIGIE';

  @override
  String get quickEntryAction => 'Describir o dictar una operación a VIGIE';

  @override
  String get marketplace => 'Mercado';

  @override
  String get industryTools => 'Herramientas para el negocio';

  @override
  String get phoneOrEmail => 'Teléfono o correo electrónico';

  @override
  String get phoneEmailHint => '+226 70 00 00 00 o nombre@ejemplo.es';

  @override
  String get emailAccountHelper =>
      'Usa una dirección de correo personal para crear una cuenta.';

  @override
  String get passwordOrOldPin => 'Contraseña';

  @override
  String get signIn => 'Iniciar sesión';

  @override
  String get signingIn => 'Iniciando sesión…';

  @override
  String get createAccountWithEmail => 'Crear una cuenta';

  @override
  String get createAccount => 'Crear una cuenta';

  @override
  String get creatingAccount => 'Creando cuenta…';

  @override
  String get forgotPassword => '¿Olvidaste tu contraseña?';

  @override
  String get otherOptions => 'Otras opciones';

  @override
  String get chooseRecoveryMethod => 'Elige cómo recuperar tu cuenta.';

  @override
  String get signupWhatsappOtpSent =>
      'Se envió un código de confirmación por WhatsApp.';

  @override
  String get accountCreatedConfirmPhone =>
      'Cuenta creada. Confirma tu número con el código de WhatsApp.';

  @override
  String get recoverByEmail => 'Recuperar por correo electrónico';

  @override
  String get recoverByWhatsApp => 'Recuperar por WhatsApp';

  @override
  String get demoMode => 'Probar el modo de demostración';

  @override
  String get termsPrivacy => 'Términos y privacidad';

  @override
  String get displayAndLanguage => 'Idioma y visualización';

  @override
  String get language => 'Idioma';

  @override
  String get chooseLanguage => 'Elige el idioma de CIME.';

  @override
  String get languageSaveFailed =>
      'El idioma está activo, pero no se pudo guardar en este dispositivo.';

  @override
  String get theme => 'Tema';

  @override
  String get chooseTheme =>
      'Elige el aspecto de CIME. «Sistema» sigue el modo claro u oscuro de tu teléfono u ordenador.';

  @override
  String get themeSystem => 'Según el dispositivo';

  @override
  String get themeSystemDescription =>
      'Sigue el tema configurado en los ajustes de tu dispositivo.';

  @override
  String get themeLight => 'Claro';

  @override
  String get themeLightDescription => 'Usar siempre el tema claro.';

  @override
  String get themeDark => 'Oscuro';

  @override
  String get themeDarkDescription => 'Usar siempre el tema oscuro.';

  @override
  String get themeSaveFailed =>
      'El tema está activo, pero no se pudo guardar en este dispositivo.';

  @override
  String get connectionRetry =>
      'No se pudo conectar. Comprueba la red e inténtalo de nuevo.';

  @override
  String get enterPassword => 'Introduce tu contraseña.';

  @override
  String get passwordMin8 => 'La contraseña debe tener al menos 8 caracteres.';

  @override
  String get accountCreatedConfirmEmail =>
      'Cuenta creada. Confirma tu correo electrónico antes de iniciar sesión.';

  @override
  String get accountCreatedWelcome =>
      'Cuenta creada. Te damos la bienvenida a CIME.';

  @override
  String get products => 'Productos';

  @override
  String get sales => 'Ventas';

  @override
  String get purchases => 'Compras';

  @override
  String get expenses => 'Gastos';

  @override
  String get reports => 'Informes';

  @override
  String get subscription => 'Suscripción';

  @override
  String get team => 'Equipo';

  @override
  String get support => 'Ayuda y soporte';

  @override
  String get profile => 'Mi perfil';

  @override
  String get legalInfo => 'Información legal';

  @override
  String get noAccess => 'No hay funciones disponibles para este rol.';

  @override
  String get dashboardGreeting => 'Buenos días 👋';

  @override
  String get dashboardIntro => 'Estas son las cifras de tu negocio de hoy.';

  @override
  String get pendingSync => 'Por sincronizar';

  @override
  String get revenue => 'Ingresos';

  @override
  String get cashReceived => 'Dinero recibido';

  @override
  String get receivablesCreated => 'Créditos generados';

  @override
  String get grossMargin => 'Margen bruto estimado';

  @override
  String get estimatedProfit => 'Beneficio estimado';

  @override
  String cashFlowToday(String amount) {
    return 'Flujo de caja neto de hoy: $amount';
  }

  @override
  String get cashFlowExplanation =>
      'Este es el movimiento de caja registrado hoy, no el saldo total en caja.';

  @override
  String get stockProducts => 'Productos en stock';

  @override
  String get estimateCosts =>
      'Las estimaciones dependen de los costes de compra introducidos.';

  @override
  String get productAdd => 'Añadir un producto';

  @override
  String get productName => 'Nombre del producto';

  @override
  String get nameRequired => 'El nombre es obligatorio';

  @override
  String get unitWithExample => 'Unidad (saco, caja…)';

  @override
  String get purchasePrice => 'Precio de compra (FCFA)';

  @override
  String get retailPriceDetail => 'Precio de venta al por menor (FCFA)';

  @override
  String get initialStock => 'Stock inicial';

  @override
  String get alertThreshold => 'Umbral de aviso';

  @override
  String get cancel => 'Cancelar';

  @override
  String get save => 'Guardar';

  @override
  String get productEdit => 'Editar producto';

  @override
  String get unit => 'Unidad';

  @override
  String get unitRequired => 'La unidad es obligatoria';

  @override
  String get amountInvalid => 'Importe no válido';

  @override
  String get quantityInvalid => 'Cantidad no válida';

  @override
  String get quantityPositive => 'La cantidad debe ser positiva.';

  @override
  String adjustStockFor(String name) {
    return 'Ajustar el stock de $name';
  }

  @override
  String get quantityVariation => 'Variación (+ entrada, − salida)';

  @override
  String get quantityExample => 'Ej.: 2 o -0,5';

  @override
  String get adjustmentReason => 'Motivo del ajuste';

  @override
  String get adjustmentReasonRequired =>
      'El motivo es obligatorio (al menos 3 caracteres)';

  @override
  String get archiveProduct => '¿Archivar el producto?';

  @override
  String archiveProductExplanation(String name) {
    return '$name dejará de ofrecerse en nuevas operaciones. Se conservará su historial.';
  }

  @override
  String get archive => 'Archivar';

  @override
  String get noProduct => 'No hay productos.';

  @override
  String get addFirstItem => 'Añade tu primer artículo.';

  @override
  String get myProducts => 'Mis productos';

  @override
  String get purchaseAmount => 'Compra';

  @override
  String get saleAmount => 'Venta';

  @override
  String lowStockLabel(String quantity, String unit) {
    return 'Stock bajo · umbral $quantity $unit';
  }

  @override
  String get productActions => 'Acciones del producto';

  @override
  String get edit => 'Editar';

  @override
  String get adjustStock => 'Ajustar stock';

  @override
  String get recentSales => 'Ventas recientes';

  @override
  String get noSales => 'No hay ventas registradas.';

  @override
  String get paid => 'Pagada';

  @override
  String get credit => 'Crédito';

  @override
  String saleReceived(String amount) {
    return 'recibido $amount';
  }

  @override
  String get purchaseHeading => 'Compras y suministros';

  @override
  String get noPurchases => 'No hay compras registradas.';

  @override
  String get supplierUnknown => 'Proveedor no indicado';

  @override
  String purchaseReceived(String amount) {
    return 'recibido $amount';
  }

  @override
  String purchaseDebt(String amount) {
    return 'Deuda $amount';
  }

  @override
  String get newExpense => 'Nuevo gasto';

  @override
  String get expenseReason => 'Motivo (transporte, alquiler…)';

  @override
  String get amountFCFA => 'Importe en FCFA';

  @override
  String get addExpense => 'Añadir un gasto';

  @override
  String get noExpenses => 'No hay gastos registrados.';

  @override
  String get reportToday => 'Hoy';

  @override
  String get reportMonth => 'Este mes';

  @override
  String get reportCustom => 'Periodo personalizado';

  @override
  String get chooseReportPeriod => 'Elegir el periodo del informe';

  @override
  String get apply => 'Aplicar';

  @override
  String get periodMax => 'El periodo del informe no puede superar un año.';

  @override
  String get pdfShared => 'El informe PDF está listo para compartir.';

  @override
  String get pdfPreview => 'La vista previa del informe PDF está abierta.';

  @override
  String get pdfFailed => 'No se pudo preparar el informe PDF.';

  @override
  String get reportUnavailable =>
      'El informe de este periodo no está disponible.';

  @override
  String get retry => 'Reintentar';

  @override
  String reportDateRange(String end, String period, String start) {
    return '$period · del $start al $end UTC';
  }

  @override
  String get preparing => 'Preparando…';

  @override
  String get sharePDF => 'Compartir PDF';

  @override
  String get printSavePDF => 'Imprimir / guardar PDF';

  @override
  String get pdfOnly =>
      'El informe incluye el resumen, las ventas y los gastos. Solo se puede exportar en formato PDF.';

  @override
  String get reportSales => 'Ventas (ingresos)';

  @override
  String get reportCashReceived => 'Dinero realmente recibido';

  @override
  String get reportSoldCost => 'Coste de los productos vendidos';

  @override
  String get reportGrossMargin => 'Margen bruto estimado';

  @override
  String get reportExpenses => 'Gastos corrientes';

  @override
  String get reportProfit => 'Beneficio estimado';

  @override
  String get reportDisclaimer =>
      'Resumen local de gestión. Los márgenes y beneficios son estimados; este documento no sustituye a la contabilidad reglamentaria.';

  @override
  String get weekPeriod => '7 días';

  @override
  String purchasesUnavailable(String error) {
    return 'Compras no disponibles: $error';
  }

  @override
  String get backendNotConfigured => 'CIME no está configurado';

  @override
  String get environmentServicesMissing =>
      'Los servicios necesarios para esta versión no están configurados. Instala una versión preparada para tu entorno.';

  @override
  String get recoverAccount => 'Recuperar mi cuenta';

  @override
  String get verifiedAccountEmail =>
      'Correo electrónico verificado de la cuenta';

  @override
  String get sendRecoveryLink => 'Enviar enlace';

  @override
  String get recoveryLinkIfKnown =>
      'Si esta dirección está asociada a una cuenta, se le enviará un enlace de recuperación.';

  @override
  String get recoveryRequestFailed =>
      'No se pudo completar la solicitud. Comprueba la conexión e inténtalo de nuevo.';

  @override
  String get resetPasswordTitle => 'Restablecer contraseña';

  @override
  String get passwordEightHint =>
      'Elige una contraseña de al menos 8 caracteres.';

  @override
  String get newPassword => 'Nueva contraseña';

  @override
  String get confirmPassword => 'Confirmar contraseña';

  @override
  String get passwordEightError => 'Usa al menos 8 caracteres.';

  @override
  String get passwordMismatch => 'Las contraseñas no coinciden.';

  @override
  String get passwordUpdated => 'Se ha actualizado tu contraseña.';

  @override
  String get passwordUpdateFailed =>
      'No se pudo actualizar. Inténtalo de nuevo.';

  @override
  String get saving => 'Guardando…';

  @override
  String get refresh => 'Actualizar';

  @override
  String subscriptionStatus(String status) {
    return 'Estado: $status';
  }

  @override
  String expiresAt(String date) {
    return 'Vence: $date';
  }

  @override
  String gracePeriod(String days) {
    return 'Periodo de gracia: $days días';
  }

  @override
  String get quotaUsed => 'Cuotas utilizadas';

  @override
  String get quotaProducts => 'Productos activos';

  @override
  String get quotaOperations => 'Operaciones este mes';

  @override
  String get quotaOpenCredits => 'Créditos de clientes abiertos';

  @override
  String get quotaHistory => 'Historial visible (días)';

  @override
  String get quotaTrackingUnavailable => 'Seguimiento no disponible';

  @override
  String quotaRemaining(String count) {
    return 'Restante: $count';
  }

  @override
  String get featureTitle => 'Funciones';

  @override
  String get featureIncluded => 'Disponible · incluida';

  @override
  String get featurePartially => 'Disponible parcialmente';

  @override
  String get featurePlannedUnavailable =>
      'Incluida en el plan · aún no disponible';

  @override
  String get featureNotIncluded => 'No incluida';

  @override
  String get paymentSecureTitle => 'Pago seguro con PayDunya';

  @override
  String get paymentSandboxNotice =>
      'PayDunya está conectado al Sandbox. Estas pruebas no activarán pagos reales ni suscripciones comerciales. El backend confirma el estado del pago con PayDunya.';

  @override
  String get paySandbox => 'Pagar con PayDunya Sandbox';

  @override
  String get requestPaidPlan => 'Solicitar un plan de pago';

  @override
  String get manualPaymentInstruction =>
      'Solicitud de pago manual: realiza la transferencia solo después de confirmar los datos oficiales del comercio CIME. Después, introduce la referencia para que la verifique un administrador.';

  @override
  String get plan => 'Plan';

  @override
  String get billingPeriod => 'Periodicidad';

  @override
  String get monthlyOne => 'Mensual · 1 mensualidad';

  @override
  String get annualConfigured => 'Anual · precio configurado';

  @override
  String get annualTenMonths => 'Anual · 10 mensualidades (2 gratis)';

  @override
  String get annualDiscountInfo =>
      'Pago anual: 10 × el precio mensual, con 2 meses gratis. El backend calcula el importe final.';

  @override
  String get paymentMethodLabel => 'Método de pago';

  @override
  String get transactionReference => 'Referencia de transacción';

  @override
  String amountToDeclare(String amount) {
    return 'Importe que declarar: $amount';
  }

  @override
  String get declarePayment => 'Declarar un pago ya realizado';

  @override
  String get paymentHistory => 'Historial de solicitudes';

  @override
  String get noPaymentRequests => 'No hay solicitudes registradas.';

  @override
  String get verifyPayment => 'Verificar';

  @override
  String get paymentConfirmTitle => 'Declarar el pago';

  @override
  String manualPaymentConfirmation(String amount, String months, String plan) {
    return '¿Confirmas que pagaste $amount FCFA por $plan ($months meses)? Comprueba los datos del comercio CIME antes de transferir. La solicitud quedará pendiente de verificación.';
  }

  @override
  String get sandboxConfirmTitle => 'Abrir el pago de PayDunya';

  @override
  String sandboxConfirmation(String amount, String months, String plan) {
    return 'Se creará una solicitud Sandbox por $amount FCFA · $plan · $months meses. Volver de PayDunya no activa la suscripción; CIME verificará el estado en el servidor.';
  }

  @override
  String get confirm => 'Confirmar';

  @override
  String get selectPlanReference =>
      'Elige un plan e introduce la referencia proporcionada después del pago.';

  @override
  String get selectPlan => 'Elige un plan antes de continuar.';

  @override
  String get paymentPendingStatus =>
      'El pago está pendiente. Vuelve a verificarlo más tarde.';

  @override
  String paymentCheckStatus(String status) {
    return 'El pago está $status. Vuelve a verificarlo más tarde.';
  }

  @override
  String get planDiscovery => 'Descubrimiento';

  @override
  String get planBasic => 'Básico';

  @override
  String get planStandard => 'Estándar';

  @override
  String get planComplete => 'Completo';

  @override
  String get statusActive => 'Activo';

  @override
  String get statusPending => 'Pendiente';

  @override
  String get statusExpired => 'Caducado';

  @override
  String get demoSubscriptionUnavailable =>
      'Los datos de suscripción no están disponibles en modo de demostración';

  @override
  String get demoSubscriptionNotice =>
      'Esta demostración muestra precios y límites de ejemplo. No crea ni confirma suscripciones ni pagos.';

  @override
  String get monthUnit => 'mes';

  @override
  String get yearUnit => '12 meses';

  @override
  String get noExpiration => 'ninguno';

  @override
  String get continueAction => 'Continuar';

  @override
  String get plansNotLoaded =>
      'No se pudieron cargar los datos actuales del plan.';

  @override
  String get quotaUnlimited => 'Ilimitado';

  @override
  String get quotaAvailable => 'Disponible';

  @override
  String get quotaLimitReached => 'Límite alcanzado';

  @override
  String get quotaAppliedHistory => 'Aplicado al historial de sincronización';

  @override
  String get paymentCompleted => 'Completado';

  @override
  String get paymentFailed => 'Error';

  @override
  String get paymentCanceled => 'Cancelado';

  @override
  String get phoneRecoveryTitle => 'Teléfono de recuperación';

  @override
  String get verifyYourNumber => 'Verifica tu número';

  @override
  String get addWhatsAppNumber => 'Añadir un número de WhatsApp';

  @override
  String phoneLinkVerifiedSms(String phone) {
    return 'Introduce el código SMS enviado al número $phone. Tras verificarlo, este número podrá recibir códigos de recuperación de WhatsApp.';
  }

  @override
  String get phoneLinkDescription =>
      'Un SMS comprueba que controlas este número. Después podrás usarlo para recuperar tu cuenta por WhatsApp.';

  @override
  String get internationalNumber => 'Número internacional';

  @override
  String get smsCodeReceived => 'Código recibido por SMS';

  @override
  String get verifying => 'Verificando…';

  @override
  String get verifyNumber => 'Verificar número';

  @override
  String get sendVerificationSms => 'Enviar SMS de verificación';

  @override
  String get whatsappRecoveryTitle => 'Recuperación por WhatsApp';

  @override
  String get enterWhatsappCode => 'Introduce el código de WhatsApp';

  @override
  String get recoverMyAccount => 'Recuperar mi cuenta';

  @override
  String get ifPhoneAccountCodeSent =>
      'Si este número está asociado a una cuenta, se ha enviado un código por WhatsApp.';

  @override
  String get phoneMustBeVerified =>
      'El número ya debe estar verificado en tu cuenta de CIME.';

  @override
  String get verifiedWhatsappNumber => 'Número de WhatsApp verificado';

  @override
  String get receivedCode => 'Código recibido';

  @override
  String get verifyCodeContinue => 'Verificar el código y continuar';

  @override
  String get receiveWhatsappCode => 'Recibir un código de WhatsApp';

  @override
  String get phoneRequired => 'Introduce un número de teléfono.';

  @override
  String get invalidPhone =>
      'Introduce un número internacional válido, por ejemplo +226 70 00 00 00.';

  @override
  String get enterReceivedCode => 'Introduce el código recibido.';

  @override
  String get verificationSmsFailed =>
      'No se pudo enviar el SMS de verificación. Comprueba el número e inténtalo de nuevo.';

  @override
  String get invalidExpiredCode =>
      'Código no válido o caducado. Solicita uno nuevo.';

  @override
  String get whatsappCodeRequestFailed =>
      'No se puede solicitar un código ahora. Comprueba el número e inténtalo más tarde.';

  @override
  String get supportTitle => 'Ayuda y soporte';

  @override
  String get supportCanHelp => 'Podemos ayudarte';

  @override
  String get supportReportTechnical => 'Informar de un problema técnico';

  @override
  String get supportFeaturesHelp => 'Obtener ayuda con las funciones';

  @override
  String get supportSubscriptionQuestion =>
      'Hacer una pregunta sobre la suscripción';

  @override
  String get supportUnconfigured =>
      'El servicio de contacto no está configurado en esta instalación.';

  @override
  String supportContactUnavailable(String status) {
    return 'El contacto de soporte no está disponible temporalmente ($status).';
  }

  @override
  String get supportContactLoadFailed =>
      'No se pudieron cargar los datos de contacto del soporte. Inténtalo más tarde.';

  @override
  String get supportAdminNotConfigured =>
      'Aún no se ha configurado el número de WhatsApp del Superadministrador.';

  @override
  String businessWhatsappContact(String phone) {
    return 'Contacto de WhatsApp Business: $phone';
  }

  @override
  String get prepareRequest => 'Prepara tu solicitud';

  @override
  String get businessWorkspace => 'Empresa / espacio (editable)';

  @override
  String get requestSubject => 'Asunto de la solicitud';

  @override
  String get supportTopicTechnical => 'Problema técnico';

  @override
  String get supportTopicFeatures => 'Ayuda con las funciones';

  @override
  String get supportTopicSubscription => 'Pregunta sobre la suscripción';

  @override
  String get supportTopicOther => 'Otra solicitud';

  @override
  String get yourMessage => 'Tu mensaje';

  @override
  String get supportMessageSafetyHint =>
      'Describe tu solicitud. No introduzcas contraseñas ni códigos de verificación.';

  @override
  String get supportMessageWillNotSend =>
      'El mensaje se prepara y sigue siendo editable. CIME no lo envía: WhatsApp solo se abre tras tu acción y tú decides si lo envías.';

  @override
  String get contactAdminWhatsapp =>
      'Contactar con el Superadministrador por WhatsApp';

  @override
  String get whatsappOpenFallback =>
      'No se pudo abrir WhatsApp. Copia el mensaje o inténtalo desde un navegador compatible.';

  @override
  String get whatsappOpenFailed =>
      'No se pudo abrir WhatsApp en este dispositivo.';

  @override
  String get phoneRecoveryGenericError =>
      'Se ha producido un error. Comprueba los datos e inténtalo de nuevo.';

  @override
  String get offlineAccessActive =>
      'El acceso sin conexión está activo en este dispositivo. Los cambios se enviarán al servidor cuando vuelva la conexión; algunas funciones en línea no están disponibles.';
}
