// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Portuguese (`pt`).
class AppLocalizationsPt extends AppLocalizations {
  AppLocalizationsPt([String locale = 'pt']) : super(locale);

  @override
  String get tagline => 'Gestão simples da sua atividade';

  @override
  String get home => 'Início';

  @override
  String get quickEntry => 'VIGIE';

  @override
  String get quickEntryAction => 'Descreva ou dite uma operação para VIGIE';

  @override
  String get marketplace => 'Mercado';

  @override
  String get industryTools => 'Ferramentas do negócio';

  @override
  String get phoneOrEmail => 'Telefone ou e-mail';

  @override
  String get phoneEmailHint => '+226 70 00 00 00 ou nome@exemplo.pt';

  @override
  String get emailAccountHelper =>
      'Use um endereço de e-mail pessoal para criar uma conta.';

  @override
  String get passwordOrOldPin => 'Senha';

  @override
  String get signIn => 'Entrar';

  @override
  String get signingIn => 'Entrando…';

  @override
  String get createAccountWithEmail => 'Criar uma conta';

  @override
  String get createAccount => 'Criar uma conta';

  @override
  String get creatingAccount => 'Criando conta…';

  @override
  String get forgotPassword => 'Esqueceu a senha?';

  @override
  String get otherOptions => 'Outras opções';

  @override
  String get chooseRecoveryMethod => 'Escolha como recuperar sua conta.';

  @override
  String get signupWhatsappOtpSent =>
      'Um código de confirmação foi enviado pelo WhatsApp.';

  @override
  String get accountCreatedConfirmPhone =>
      'Conta criada. Confirme seu telefone com o código do WhatsApp.';

  @override
  String get recoverByEmail => 'Recuperar por e-mail';

  @override
  String get recoverByWhatsApp => 'Recuperar pelo WhatsApp';

  @override
  String get demoMode => 'Experimentar o modo de demonstração';

  @override
  String get termsPrivacy => 'Termos e privacidade';

  @override
  String get displayAndLanguage => 'Idioma e visualização';

  @override
  String get language => 'Idioma';

  @override
  String get chooseLanguage => 'Escolha o idioma do CIME.';

  @override
  String get languageSaveFailed =>
      'O idioma está ativo, mas não foi possível salvá-lo neste dispositivo.';

  @override
  String get theme => 'Tema';

  @override
  String get chooseTheme =>
      'Escolha a aparência do CIME. “Sistema” segue o modo claro ou escuro do seu telefone ou computador.';

  @override
  String get themeSystem => 'Conforme o dispositivo';

  @override
  String get themeSystemDescription =>
      'Segue o tema definido nas configurações do dispositivo.';

  @override
  String get themeLight => 'Claro';

  @override
  String get themeLightDescription => 'Usar sempre o tema claro.';

  @override
  String get themeDark => 'Escuro';

  @override
  String get themeDarkDescription => 'Usar sempre o tema escuro.';

  @override
  String get themeSaveFailed =>
      'O tema está ativo, mas não foi possível salvá-lo neste dispositivo.';

  @override
  String get connectionRetry =>
      'Não foi possível conectar. Verifique a rede e tente novamente.';

  @override
  String get enterPassword => 'Digite sua senha.';

  @override
  String get passwordMin8 => 'A senha deve ter pelo menos 8 caracteres.';

  @override
  String get accountCreatedConfirmEmail =>
      'Conta criada. Confirme seu e-mail antes de entrar.';

  @override
  String get accountCreatedWelcome => 'Conta criada. Boas-vindas ao CIME.';

  @override
  String get products => 'Produtos';

  @override
  String get sales => 'Vendas';

  @override
  String get purchases => 'Compras';

  @override
  String get expenses => 'Despesas';

  @override
  String get reports => 'Relatórios';

  @override
  String get subscription => 'Assinatura';

  @override
  String get team => 'Equipe';

  @override
  String get support => 'Ajuda e suporte';

  @override
  String get profile => 'Meu perfil';

  @override
  String get legalInfo => 'Informações legais';

  @override
  String get noAccess => 'Nenhum recurso está disponível para esta função.';

  @override
  String get dashboardGreeting => 'Bom dia 👋';

  @override
  String get dashboardIntro => 'Veja os números do seu negócio hoje.';

  @override
  String get pendingSync => 'Por sincronizar';

  @override
  String get revenue => 'Faturamento';

  @override
  String get cashReceived => 'Dinheiro recebido';

  @override
  String get receivablesCreated => 'Créditos gerados';

  @override
  String get grossMargin => 'Margem bruta estimada';

  @override
  String get estimatedProfit => 'Lucro estimado';

  @override
  String cashFlowToday(String amount) {
    return 'Fluxo de caixa líquido de hoje: $amount';
  }

  @override
  String get cashFlowExplanation =>
      'Este é o movimento de caixa registrado hoje, não o saldo total em caixa.';

  @override
  String get stockProducts => 'Produtos em estoque';

  @override
  String get estimateCosts =>
      'As estimativas dependem dos custos de compra informados.';

  @override
  String get productAdd => 'Adicionar um produto';

  @override
  String get productName => 'Nome do produto';

  @override
  String get nameRequired => 'O nome é obrigatório';

  @override
  String get unitWithExample => 'Unidade (saco, caixa…)';

  @override
  String get purchasePrice => 'Preço de compra (FCFA)';

  @override
  String get retailPriceDetail => 'Preço de venda a retalho (FCFA)';

  @override
  String get initialStock => 'Estoque inicial';

  @override
  String get alertThreshold => 'Limite de alerta';

  @override
  String get cancel => 'Cancelar';

  @override
  String get save => 'Salvar';

  @override
  String get productEdit => 'Editar produto';

  @override
  String get unit => 'Unidade';

  @override
  String get unitRequired => 'A unidade é obrigatória';

  @override
  String get amountInvalid => 'Valor inválido';

  @override
  String get quantityInvalid => 'Quantidade inválida';

  @override
  String get quantityPositive => 'A quantidade deve ser positiva.';

  @override
  String adjustStockFor(String name) {
    return 'Ajustar estoque de $name';
  }

  @override
  String get quantityVariation => 'Variação (+ entrada, − saída)';

  @override
  String get quantityExample => 'Ex.: 2 ou -0,5';

  @override
  String get adjustmentReason => 'Motivo do ajuste';

  @override
  String get adjustmentReasonRequired =>
      'O motivo é obrigatório (mínimo de 3 caracteres)';

  @override
  String get archiveProduct => 'Arquivar o produto?';

  @override
  String archiveProductExplanation(String name) {
    return '$name deixará de ser oferecido em novas operações. O histórico será mantido.';
  }

  @override
  String get archive => 'Arquivar';

  @override
  String get noProduct => 'Nenhum produto.';

  @override
  String get addFirstItem => 'Adicione seu primeiro artigo.';

  @override
  String get myProducts => 'Meus produtos';

  @override
  String get purchaseAmount => 'Compra';

  @override
  String get saleAmount => 'Venda';

  @override
  String lowStockLabel(String quantity, String unit) {
    return 'Estoque baixo · limite $quantity $unit';
  }

  @override
  String get productActions => 'Ações do produto';

  @override
  String get edit => 'Editar';

  @override
  String get adjustStock => 'Ajustar estoque';

  @override
  String get recentSales => 'Vendas recentes';

  @override
  String get noSales => 'Nenhuma venda registrada.';

  @override
  String get paid => 'Paga';

  @override
  String get credit => 'Crédito';

  @override
  String saleReceived(String amount) {
    return 'recebido $amount';
  }

  @override
  String get purchaseHeading => 'Compras e abastecimento';

  @override
  String get noPurchases => 'Nenhuma compra registrada.';

  @override
  String get supplierUnknown => 'Fornecedor não informado';

  @override
  String purchaseReceived(String amount) {
    return 'recebido $amount';
  }

  @override
  String purchaseDebt(String amount) {
    return 'Dívida $amount';
  }

  @override
  String get newExpense => 'Nova despesa';

  @override
  String get expenseReason => 'Motivo (transporte, aluguel…)';

  @override
  String get amountFCFA => 'Valor em FCFA';

  @override
  String get addExpense => 'Adicionar uma despesa';

  @override
  String get noExpenses => 'Nenhuma despesa registrada.';

  @override
  String get reportToday => 'Hoje';

  @override
  String get reportMonth => 'Este mês';

  @override
  String get reportCustom => 'Período personalizado';

  @override
  String get chooseReportPeriod => 'Escolher o período do relatório';

  @override
  String get apply => 'Aplicar';

  @override
  String get periodMax => 'O período do relatório não pode ultrapassar um ano.';

  @override
  String get pdfShared => 'O relatório PDF está pronto para compartilhar.';

  @override
  String get pdfPreview => 'A pré-visualização do relatório PDF está aberta.';

  @override
  String get pdfFailed => 'Não foi possível preparar o relatório PDF.';

  @override
  String get reportUnavailable =>
      'O relatório deste período está indisponível.';

  @override
  String get retry => 'Tentar novamente';

  @override
  String reportDateRange(String end, String period, String start) {
    return '$period · de $start a $end UTC';
  }

  @override
  String get preparing => 'Preparando…';

  @override
  String get sharePDF => 'Compartilhar PDF';

  @override
  String get printSavePDF => 'Imprimir / salvar PDF';

  @override
  String get pdfOnly =>
      'O relatório inclui o resumo, as vendas e as despesas. A exportação está disponível somente em PDF.';

  @override
  String get reportSales => 'Vendas (faturamento)';

  @override
  String get reportCashReceived => 'Dinheiro efetivamente recebido';

  @override
  String get reportSoldCost => 'Custo dos produtos vendidos';

  @override
  String get reportGrossMargin => 'Margem bruta estimada';

  @override
  String get reportExpenses => 'Despesas correntes';

  @override
  String get reportProfit => 'Lucro estimado';

  @override
  String get reportDisclaimer =>
      'Resumo local de gestão. As margens e os lucros são estimativas; este documento não substitui a contabilidade regulamentada.';

  @override
  String get weekPeriod => '7 dias';

  @override
  String purchasesUnavailable(String error) {
    return 'Compras indisponíveis: $error';
  }

  @override
  String get backendNotConfigured => 'CIME não está configurado';

  @override
  String get environmentServicesMissing =>
      'Os serviços necessários para esta versão não estão configurados. Instale uma versão preparada para o seu ambiente.';

  @override
  String get recoverAccount => 'Recuperar minha conta';

  @override
  String get verifiedAccountEmail => 'E-mail verificado da conta';

  @override
  String get sendRecoveryLink => 'Enviar link';

  @override
  String get recoveryLinkIfKnown =>
      'Se este endereço estiver associado a uma conta, será enviado um link de recuperação.';

  @override
  String get recoveryRequestFailed =>
      'Não foi possível concluir a solicitação. Verifique a conexão e tente novamente.';

  @override
  String get resetPasswordTitle => 'Redefinir senha';

  @override
  String get passwordEightHint =>
      'Escolha uma senha com pelo menos 8 caracteres.';

  @override
  String get newPassword => 'Nova senha';

  @override
  String get confirmPassword => 'Confirmar senha';

  @override
  String get passwordEightError => 'Use pelo menos 8 caracteres.';

  @override
  String get passwordMismatch => 'As senhas não correspondem.';

  @override
  String get passwordUpdated => 'Sua senha foi atualizada.';

  @override
  String get passwordUpdateFailed =>
      'Não foi possível atualizar. Tente novamente.';

  @override
  String get saving => 'Salvando…';

  @override
  String get refresh => 'Atualizar';

  @override
  String subscriptionStatus(String status) {
    return 'Estado: $status';
  }

  @override
  String expiresAt(String date) {
    return 'Vencimento: $date';
  }

  @override
  String gracePeriod(String days) {
    return 'Período de carência: $days dias';
  }

  @override
  String get quotaUsed => 'Cotas utilizadas';

  @override
  String get quotaProducts => 'Produtos ativos';

  @override
  String get quotaOperations => 'Operações neste mês';

  @override
  String get quotaOpenCredits => 'Créditos de clientes em aberto';

  @override
  String get quotaHistory => 'Histórico visível (dias)';

  @override
  String get quotaTrackingUnavailable => 'Acompanhamento indisponível';

  @override
  String quotaRemaining(String count) {
    return 'Restante: $count';
  }

  @override
  String get featureTitle => 'Funcionalidades';

  @override
  String get featureIncluded => 'Disponível · incluída';

  @override
  String get featurePartially => 'Parcialmente disponível';

  @override
  String get featurePlannedUnavailable =>
      'Prevista no plano · ainda indisponível';

  @override
  String get featureNotIncluded => 'Não incluída';

  @override
  String get paymentSecureTitle => 'Pagamento seguro PayDunya';

  @override
  String get paymentSandboxNotice =>
      'O PayDunya está conectado ao Sandbox. Estes testes não ativam pagamentos reais nem assinaturas comerciais. O backend confirma o estado do pagamento com o PayDunya.';

  @override
  String get paySandbox => 'Pagar com PayDunya Sandbox';

  @override
  String get requestPaidPlan => 'Solicitar um plano pago';

  @override
  String get manualPaymentInstruction =>
      'Solicitação de pagamento manual: transfira somente após confirmar os dados oficiais do comerciante CIME. Depois, informe a referência para verificação do administrador.';

  @override
  String get plan => 'Plano';

  @override
  String get billingPeriod => 'Periodicidade';

  @override
  String get monthlyOne => 'Mensal · 1 mensalidade';

  @override
  String get annualConfigured => 'Anual · preço configurado';

  @override
  String get annualTenMonths => 'Anual · 10 mensalidades (2 grátis)';

  @override
  String get annualDiscountInfo =>
      'Pagamento anual: 10 × o preço mensal, com 2 meses grátis. O backend calcula o valor final.';

  @override
  String get paymentMethodLabel => 'Forma de pagamento';

  @override
  String get transactionReference => 'Referência da transação';

  @override
  String amountToDeclare(String amount) {
    return 'Valor a declarar: $amount';
  }

  @override
  String get declarePayment => 'Declarar um pagamento já realizado';

  @override
  String get paymentHistory => 'Histórico de solicitações';

  @override
  String get noPaymentRequests => 'Nenhuma solicitação registrada.';

  @override
  String get verifyPayment => 'Verificar';

  @override
  String get paymentConfirmTitle => 'Declarar pagamento';

  @override
  String manualPaymentConfirmation(String amount, String months, String plan) {
    return 'Confirma o pagamento de $amount FCFA por $plan ($months meses)? Confira os dados do comerciante CIME antes de transferir. A solicitação ficará aguardando verificação.';
  }

  @override
  String get sandboxConfirmTitle => 'Abrir pagamento PayDunya';

  @override
  String sandboxConfirmation(String amount, String months, String plan) {
    return 'Será criada uma solicitação Sandbox de $amount FCFA · $plan · $months meses. Voltar do PayDunya não ativa a assinatura; o CIME verificará o estado no servidor.';
  }

  @override
  String get confirm => 'Confirmar';

  @override
  String get selectPlanReference =>
      'Escolha um plano e informe a referência fornecida após o pagamento.';

  @override
  String get selectPlan => 'Escolha um plano antes de continuar.';

  @override
  String get paymentPendingStatus =>
      'O pagamento está pendente. Tente verificar novamente mais tarde.';

  @override
  String paymentCheckStatus(String status) {
    return 'O pagamento está $status. Tente verificar novamente mais tarde.';
  }

  @override
  String get planDiscovery => 'Descoberta';

  @override
  String get planBasic => 'Básico';

  @override
  String get planStandard => 'Padrão';

  @override
  String get planComplete => 'Completo';

  @override
  String get statusActive => 'Ativo';

  @override
  String get statusPending => 'Pendente';

  @override
  String get statusExpired => 'Expirado';

  @override
  String get demoSubscriptionUnavailable =>
      'Dados de assinatura indisponíveis no modo de demonstração';

  @override
  String get demoSubscriptionNotice =>
      'Esta demonstração apresenta preços e limites de exemplo. Não cria nem confirma assinaturas ou pagamentos.';

  @override
  String get monthUnit => 'mês';

  @override
  String get yearUnit => '12 meses';

  @override
  String get noExpiration => 'nenhum';

  @override
  String get continueAction => 'Continuar';

  @override
  String get plansNotLoaded =>
      'Não foi possível carregar os dados atuais do plano.';

  @override
  String get quotaUnlimited => 'Ilimitado';

  @override
  String get quotaAvailable => 'Disponível';

  @override
  String get quotaLimitReached => 'Limite atingido';

  @override
  String get quotaAppliedHistory => 'Aplicado ao histórico de sincronização';

  @override
  String get paymentCompleted => 'Concluído';

  @override
  String get paymentFailed => 'Falhou';

  @override
  String get paymentCanceled => 'Cancelado';

  @override
  String get phoneRecoveryTitle => 'Telefone de recuperação';

  @override
  String get verifyYourNumber => 'Verifique seu número';

  @override
  String get addWhatsAppNumber => 'Adicionar um número do WhatsApp';

  @override
  String phoneLinkVerifiedSms(String phone) {
    return 'Digite o código SMS enviado para $phone. Após a verificação, este número poderá receber códigos de recuperação pelo WhatsApp.';
  }

  @override
  String get phoneLinkDescription =>
      'Um SMS confirma que você controla este número. Depois, poderá usá-lo para recuperar sua conta pelo WhatsApp.';

  @override
  String get internationalNumber => 'Número internacional';

  @override
  String get smsCodeReceived => 'Código recebido por SMS';

  @override
  String get verifying => 'Verificando…';

  @override
  String get verifyNumber => 'Verificar número';

  @override
  String get sendVerificationSms => 'Enviar SMS de verificação';

  @override
  String get whatsappRecoveryTitle => 'Recuperação pelo WhatsApp';

  @override
  String get enterWhatsappCode => 'Digite o código do WhatsApp';

  @override
  String get recoverMyAccount => 'Recuperar minha conta';

  @override
  String get ifPhoneAccountCodeSent =>
      'Se este número estiver associado a uma conta, um código foi enviado pelo WhatsApp.';

  @override
  String get phoneMustBeVerified =>
      'O número já precisa estar verificado na sua conta CIME.';

  @override
  String get verifiedWhatsappNumber => 'Número do WhatsApp verificado';

  @override
  String get receivedCode => 'Código recebido';

  @override
  String get verifyCodeContinue => 'Verificar código e continuar';

  @override
  String get receiveWhatsappCode => 'Receber um código do WhatsApp';

  @override
  String get phoneRequired => 'Digite um número de telefone.';

  @override
  String get invalidPhone =>
      'Digite um número internacional válido, por exemplo, +226 70 00 00 00.';

  @override
  String get enterReceivedCode => 'Digite o código recebido.';

  @override
  String get verificationSmsFailed =>
      'Não foi possível enviar o SMS de verificação. Confira o número e tente novamente.';

  @override
  String get invalidExpiredCode =>
      'Código inválido ou expirado. Solicite um novo código.';

  @override
  String get whatsappCodeRequestFailed =>
      'Não foi possível solicitar um código agora. Confira o número e tente novamente mais tarde.';

  @override
  String get supportTitle => 'Ajuda e suporte';

  @override
  String get supportCanHelp => 'Podemos ajudar você';

  @override
  String get supportReportTechnical => 'Relatar um problema técnico';

  @override
  String get supportFeaturesHelp => 'Obter ajuda sobre as funcionalidades';

  @override
  String get supportSubscriptionQuestion =>
      'Fazer uma pergunta sobre a assinatura';

  @override
  String get supportUnconfigured =>
      'O serviço de contato não está configurado nesta instalação.';

  @override
  String supportContactUnavailable(String status) {
    return 'O contato de suporte está temporariamente indisponível ($status).';
  }

  @override
  String get supportContactLoadFailed =>
      'Não foi possível carregar os dados do suporte. Tente novamente mais tarde.';

  @override
  String get supportAdminNotConfigured =>
      'O número do WhatsApp do Superadministrador ainda não foi configurado.';

  @override
  String businessWhatsappContact(String phone) {
    return 'Contato comercial do WhatsApp: $phone';
  }

  @override
  String get prepareRequest => 'Prepare sua solicitação';

  @override
  String get businessWorkspace => 'Empresa / espaço (editável)';

  @override
  String get requestSubject => 'Assunto da solicitação';

  @override
  String get supportTopicTechnical => 'Problema técnico';

  @override
  String get supportTopicFeatures => 'Ajuda com funcionalidades';

  @override
  String get supportTopicSubscription => 'Pergunta sobre assinatura';

  @override
  String get supportTopicOther => 'Outra solicitação';

  @override
  String get yourMessage => 'Sua mensagem';

  @override
  String get supportMessageSafetyHint =>
      'Descreva sua solicitação. Não informe senhas nem códigos de verificação.';

  @override
  String get supportMessageWillNotSend =>
      'A mensagem é preparada e continua editável. O CIME não a envia: o WhatsApp só abre após sua ação e você escolhe se deseja enviá-la.';

  @override
  String get contactAdminWhatsapp =>
      'Falar com o Superadministrador pelo WhatsApp';

  @override
  String get whatsappOpenFallback =>
      'Não foi possível abrir o WhatsApp. Copie a mensagem ou tente novamente em um navegador compatível.';

  @override
  String get whatsappOpenFailed =>
      'Não foi possível abrir o WhatsApp neste dispositivo.';

  @override
  String get phoneRecoveryGenericError =>
      'Ocorreu um erro. Confira os dados e tente novamente.';

  @override
  String get offlineAccessActive =>
      'O acesso offline está ativo neste dispositivo. As alterações serão enviadas ao servidor quando a ligação voltar; algumas funções online não estão disponíveis.';
}
