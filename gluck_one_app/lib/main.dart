import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart' show kReleaseMode;
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:printing/printing.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'push_device_registration.dart';
import 'secure_auth_storage.dart';
import 'auth_session_api.dart';

import 'package:url_launcher/url_launcher.dart';
import 'package:uuid/uuid.dart';

import 'auth_identity.dart';
import 'domain_tools_page.dart';
import 'app_configuration.dart';
import 'display_settings.dart';
import 'account_security.dart';
import 'marketplace_page.dart';
import 'quick_entry_page.dart';
import 'report_pdf.dart';
import 'responsive_dialog_body.dart';
import 'subscription_pricing.dart';
import 'support_page.dart';
import 'legal_documents.dart';
import 'phone_recovery.dart';
import 'workspace_cache.dart';
import 'offline_account_access.dart';
import 'language_settings.dart';
import 'demo_industry_catalog.dart';
import 'demo_vigie_page.dart';
import 'launch_scope.dart';
import 'l10n/generated/app_localizations.dart';

const _brandGreen = Color(0xFF064C3D);
const _growthGreen = Color(0xFF3BAE22);
const _brandGold = Color(0xFFFFB900);
const _orange = Color(0xFFFF7A00);
const _uuid = Uuid();
const _supabaseUrl = String.fromEnvironment('SUPABASE_URL');
const _supabaseKey = String.fromEnvironment('SUPABASE_ANON_KEY');
const _authDomain = String.fromEnvironment(
  'AUTH_EMAIL_DOMAIN',
  defaultValue: defaultAuthEmailDomain,
);
const _authRedirect = 'com.gluckone.gluckone://auth-callback';
const _apiBase = String.fromEnvironment('API_BASE_URL');

/// Convert a quantity stored in thousandths into an integer FCFA line total.
int calculateLineTotal(int quantityMilli, int unitPrice) =>
    quantityMilli * unitPrice ~/ 1000;

int calculateRemainingSaleBalance(int total, int paid) =>
    (total - paid).clamp(0, total).toInt();

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (Platform.isWindows) {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  }
  if (_supabaseUrl.isNotEmpty && _supabaseKey.isNotEmpty) {
    final projectRef = Uri.parse(_supabaseUrl).host.split('.').first;
    await Supabase.initialize(
      url: _supabaseUrl,
      publishableKey: _supabaseKey,
      authOptions: FlutterAuthClientOptions(
        localStorage: CimeSecureSessionStorage(projectRef: projectRef),
        pkceAsyncStorage: CimeSecurePkceStorage(projectRef: projectRef),
      ),
    );
  }
  DisplaySettingsController displaySettings;
  LanguageSettingsController languageSettings;
  try {
    displaySettings = await DisplaySettingsController.load();
  } catch (_) {
    displaySettings = DisplaySettingsController.memory();
  }
  try {
    languageSettings = await LanguageSettingsController.load();
  } catch (_) {
    languageSettings = LanguageSettingsController.memory();
  }
  runApp(
    GluckApp(
      displaySettings: displaySettings,
      languageSettings: languageSettings,
    ),
  );
}

class GluckApp extends StatelessWidget {
  const GluckApp({
    required this.displaySettings,
    required this.languageSettings,
    this.home,
    super.key,
  });

  final DisplaySettingsController displaySettings;
  final LanguageSettingsController languageSettings;
  final Widget? home;

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: Listenable.merge([displaySettings, languageSettings]),
    builder: (context, _) => MaterialApp(
      title: 'CIME',
      debugShowCheckedModeBanner: false,
      locale: languageSettings.locale,
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      theme: _lightTheme,
      darkTheme: _darkTheme,
      themeMode: displaySettings.themeMode,
      home:
          home ??
          AuthGate(
            displaySettings: displaySettings,
            languageSettings: languageSettings,
          ),
    ),
  );

  static final ThemeData _lightTheme = ThemeData(
    colorScheme: ColorScheme.fromSeed(
      seedColor: _brandGreen,
      brightness: Brightness.light,
    ).copyWith(primary: _brandGreen, secondary: _brandGold),
    scaffoldBackgroundColor: const Color(0xFFF5F7F5),
    appBarTheme: const AppBarTheme(
      backgroundColor: Colors.white,
      foregroundColor: _brandGreen,
    ),
    cardTheme: CardThemeData(
      color: Colors.white,
      elevation: 1,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
    ),
    useMaterial3: true,
  );

  static final ThemeData _darkTheme = ThemeData(
    colorScheme: ColorScheme.fromSeed(
      seedColor: _brandGreen,
      brightness: Brightness.dark,
    ).copyWith(primary: const Color(0xFF7ED9B8), secondary: _brandGold),
    scaffoldBackgroundColor: const Color(0xFF0E1713),
    appBarTheme: const AppBarTheme(
      backgroundColor: Color(0xFF14211B),
      foregroundColor: Color(0xFFE9F2ED),
      surfaceTintColor: Colors.transparent,
    ),
    cardTheme: CardThemeData(
      color: const Color(0xFF17251F),
      elevation: 1,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
    ),
    inputDecorationTheme: const InputDecorationTheme(
      filled: true,
      fillColor: Color(0xFF16231E),
    ),
    dividerTheme: const DividerThemeData(color: Color(0xFF304139)),
    dialogTheme: const DialogThemeData(backgroundColor: Color(0xFF17251F)),
    useMaterial3: true,
  );
}

class AuthGate extends StatefulWidget {
  const AuthGate({
    required this.displaySettings,
    required this.languageSettings,
    super.key,
  });

  final DisplaySettingsController displaySettings;
  final LanguageSettingsController languageSettings;
  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> {
  bool _demo = false;
  bool _passwordRecovery = false;
  bool _phoneRecoveryPending = false;
  bool _checkingAccountStatus = false;
  bool _mustChangePin = false;
  bool _offlineAccess = false;
  String? _accountStatusError;
  int _accountStatusRequest = 0;
  final _accountSecurityApi = AccountSecurityApi();
  final _authSessionApi = AuthSessionApi();
  late final _offlineAccountAccess = OfflineAccountAccessStore(
    projectRef: _supabaseUrl.isEmpty
        ? 'unconfigured'
        : Uri.parse(_supabaseUrl).host.split('.').first,
  );
  StreamSubscription<AuthState>? _authSubscription;
  final bool _configured = hasRequiredClientConfiguration(
    supabaseUrl: _supabaseUrl,
    supabaseAnonKey: _supabaseKey,
    apiBaseUrl: _apiBase,
  );

  @override
  void initState() {
    super.initState();
    if (_configured) {
      _authSubscription = Supabase.instance.client.auth.onAuthStateChange
          .listen(_handleAuthState);
      final session = Supabase.instance.client.auth.currentSession;
      if (session != null) {
        unawaited(_refreshAccountStatus(session.accessToken));
      }
    }
  }

  void _handleAuthState(AuthState state) {
    if (!mounted) return;
    final phoneRecoveryLogin =
        _phoneRecoveryPending &&
        state.event == AuthChangeEvent.signedIn &&
        state.session != null;
    if (state.event == AuthChangeEvent.passwordRecovery || phoneRecoveryLogin) {
      setState(() {
        _passwordRecovery = true;
        if (phoneRecoveryLogin) _phoneRecoveryPending = false;
      });
    }
    final session = state.session;
    if (session == null) {
      _accountStatusRequest++;
      setState(() {
        _checkingAccountStatus = false;
        _mustChangePin = false;
        _offlineAccess = false;
        _accountStatusError = null;
      });
      return;
    }
    unawaited(_refreshAccountStatus(session.accessToken));
  }

  Future<void> _refreshAccountStatus(String accessToken) async {
    final request = ++_accountStatusRequest;
    final userId = Supabase.instance.client.auth.currentUser?.id;
    if (mounted) {
      setState(() {
        _checkingAccountStatus = true;
        _accountStatusError = null;
      });
    }
    try {
      final mustChange = await _accountSecurityApi.mustChangeTemporaryPassword(
        apiBaseUrl: _apiBase,
        accessToken: accessToken,
      );
      if (userId != null) {
        try {
          await _offlineAccountAccess.remember(
            userId: userId,
            mustChangePassword: mustChange,
          );
        } catch (_) {
          // Online access must remain available if the local vault is locked.
        }
      }
      if (!mounted || request != _accountStatusRequest) return;
      setState(() {
        _checkingAccountStatus = false;
        _mustChangePin = mustChange;
        _offlineAccess = false;
        _accountStatusError = null;
      });
    } on AccountSecurityUnavailableException catch (error) {
      OfflineAccountGrant? grant;
      if (userId != null) {
        try {
          grant = await _offlineAccountAccess.read(userId);
        } catch (_) {
          grant = null;
        }
      }
      final canUnlock =
          userId != null &&
          (grant?.canUnlock(userId: userId, now: DateTime.now().toUtc()) ??
              false);
      if (!mounted || request != _accountStatusRequest) return;
      setState(() {
        _checkingAccountStatus = false;
        _offlineAccess = canUnlock;
        _mustChangePin = false;
        _accountStatusError = canUnlock ? null : error.message;
      });
    } on AccountSecurityException catch (error) {
      if (!mounted || request != _accountStatusRequest) return;
      setState(() {
        _checkingAccountStatus = false;
        _offlineAccess = false;
        _accountStatusError = error.message;
      });
    }
  }

  @override
  void dispose() {
    _authSubscription?.cancel();
    _accountSecurityApi.close();
    _authSessionApi.close();
    super.dispose();
  }

  Future<bool> _revokeAndSignOut() async {
    final session = Supabase.instance.client.auth.currentSession;
    final userId = session?.user.id;
    await PushDeviceRegistration.deactivateCurrentDevice(apiBaseUrl: _apiBase);
    final revoked =
        session != null &&
        await _authSessionApi.revokeCurrentSession(
          apiBaseUrl: _apiBase,
          accessToken: session.accessToken,
        );
    var remoteSignOut = true;
    try {
      await Supabase.instance.client.auth.signOut();
    } catch (_) {
      await Supabase.instance.client.auth.signOut(scope: SignOutScope.local);
      remoteSignOut = false;
    }
    if (userId != null) {
      try {
        await _offlineAccountAccess.clear(userId);
      } catch (_) {
        // Local logout must not be prevented by a platform vault error.
      }
    }
    return remoteSignOut || revoked;
  }

  @override
  Widget build(BuildContext context) {
    if (shouldBlockClientFallback(
      isReleaseMode: kReleaseMode,
      isConfigured: _configured,
    )) {
      return const BackendConfigurationPage();
    }
    if (_passwordRecovery && _configured) {
      return PasswordRecoveryPage(
        changePassword: (password) async {
          await Supabase.instance.client.auth.updateUser(
            UserAttributes(password: password),
          );
        },
        onComplete: () {
          if (mounted) setState(() => _passwordRecovery = false);
        },
      );
    }
    if (_demo || !_configured) {
      return HomePage(
        demo: true,
        displaySettings: widget.displaySettings,
        languageSettings: widget.languageSettings,
        onSignOut: () {
          DemoIndustryAccess.instance.reset();
          setState(() => _demo = false);
        },
      );
    }
    final session = Supabase.instance.client.auth.currentSession;
    if (session != null) {
      if (_checkingAccountStatus) {
        return const Scaffold(body: Center(child: CircularProgressIndicator()));
      }
      if (_accountStatusError != null) {
        return AccountStatusPage(
          onRetry: () => _refreshAccountStatus(session.accessToken),
        );
      }
      if (_mustChangePin) {
        return TemporaryPasswordChangePage(
          api: _accountSecurityApi,
          apiBaseUrl: _apiBase,
          accessToken: session.accessToken,
          onComplete: () async {
            final complete = await _revokeAndSignOut();
            if (!context.mounted) return;
            if (!complete) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text(
                    'Déconnexion locale effectuée; la révocation serveur n’a pas pu être confirmée.',
                  ),
                ),
              );
            }
          },
        );
      }
      return HomePage(
        demo: false,
        offlineAccess: _offlineAccess,
        displaySettings: widget.displaySettings,
        languageSettings: widget.languageSettings,
        onSignOut: () async {
          final complete = await _revokeAndSignOut();
          if (!context.mounted) return;
          if (!complete) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text(
                  'Déconnexion locale effectuée; la révocation serveur n’a pas pu être confirmée.',
                ),
              ),
            );
          }
          setState(() {});
        },
      );
    }
    return LoginPage(
      displaySettings: widget.displaySettings,
      languageSettings: widget.languageSettings,
      showDemo: !commercialLaunchEdition,
      onDemo: () => setState(() => _demo = true),
      onPhoneRecoveryPending: (pending) {
        if (mounted) setState(() => _phoneRecoveryPending = pending);
      },
      onPhoneRecoveryAuthenticated: () {
        if (mounted) {
          setState(() {
            _phoneRecoveryPending = false;
            _passwordRecovery = true;
          });
        }
      },
    );
  }
}

class BackendConfigurationPage extends StatelessWidget {
  const BackendConfigurationPage({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return Scaffold(
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.cloud_off_outlined,
                  size: 56,
                  color: Theme.of(context).colorScheme.primary,
                ),
                const SizedBox(height: 20),
                Text(
                  l10n.backendNotConfigured,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                const SizedBox(height: 12),
                Text(
                  l10n.environmentServicesMissing,
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class LoginPage extends StatefulWidget {
  const LoginPage({
    required this.onDemo,
    required this.displaySettings,
    required this.languageSettings,
    required this.onPhoneRecoveryPending,
    required this.onPhoneRecoveryAuthenticated,
    this.showDemo = true,
    super.key,
  });

  final VoidCallback onDemo;
  final bool showDemo;
  final DisplaySettingsController displaySettings;
  final LanguageSettingsController languageSettings;
  final ValueChanged<bool> onPhoneRecoveryPending;
  final VoidCallback onPhoneRecoveryAuthenticated;
  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final _phone = TextEditingController();
  final _pin = TextEditingController();
  bool _busy = false;
  String? _error;

  Future<void> _submitLogin() async {
    final l10n = AppLocalizations.of(context)!;
    if (_pin.text.isEmpty) {
      setState(() => _error = l10n.enterPassword);
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final identifier = _phone.text.trim();
      if (identifier.contains('@')) {
        final email = resolveAuthEmail(
          identifier: identifier,
          creatingAccount: false,
          authEmailDomain: _authDomain,
        );
        await Supabase.instance.client.auth.signInWithPassword(
          email: email,
          password: _pin.text,
        );
      } else {
        final phone = PhoneRecoveryService.normalizePhone(identifier);
        try {
          await Supabase.instance.client.auth.signInWithPassword(
            phone: phone,
            password: _pin.text,
          );
        } on AuthException {
          // Existing CIME accounts used a deterministic email alias for phone login.
          final legacyEmail = resolveAuthEmail(
            identifier: identifier,
            creatingAccount: false,
            authEmailDomain: _authDomain,
          );
          await Supabase.instance.client.auth.signInWithPassword(
            email: legacyEmail,
            password: _pin.text,
          );
        }
      }
      if (mounted) setState(() {});
    } on FormatException catch (e) {
      setState(() => _error = e.message);
    } on AuthException catch (e) {
      setState(() => _error = e.message);
    } catch (_) {
      setState(() => _error = l10n.connectionRetry);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _showRecoveryOptions() async {
    final l10n = AppLocalizations.of(context)!;
    final method = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(l10n.forgotPassword),
        content: Text(l10n.chooseRecoveryMethod),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: Text(l10n.cancel),
          ),
          TextButton.icon(
            onPressed: () => Navigator.pop(dialogContext, false),
            icon: const Icon(Icons.email_outlined),
            label: Text(l10n.recoverByEmail),
          ),
          TextButton.icon(
            onPressed: () => Navigator.pop(dialogContext, true),
            icon: const Icon(Icons.chat_outlined),
            label: Text(l10n.recoverByWhatsApp),
          ),
        ],
      ),
    );
    if (!mounted || method == null) return;
    if (method) {
      _openWhatsAppRecovery();
    } else {
      await _requestPasswordReset();
    }
  }

  Future<void> _requestPasswordReset() async {
    final l10n = AppLocalizations.of(context)!;
    final email = TextEditingController(
      text: _phone.text.trim().contains('@') ? _phone.text.trim() : '',
    );
    final address = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.recoverAccount),
        content: TextField(
          controller: email,
          keyboardType: TextInputType.emailAddress,
          decoration: InputDecoration(labelText: l10n.verifiedAccountEmail),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, email.text.trim()),
            child: Text(l10n.sendRecoveryLink),
          ),
        ],
      ),
    );
    email.dispose();
    if (address == null || address.isEmpty || !mounted) return;
    try {
      await Supabase.instance.client.auth.resetPasswordForEmail(
        address,
        redirectTo: _authRedirect,
      );
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(l10n.recoveryLinkIfKnown)));
      }
    } on AuthException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } catch (_) {
      if (mounted) {
        setState(() => _error = l10n.recoveryRequestFailed);
      }
    }
  }

  void _openWhatsAppRecovery() {
    Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => WhatsAppPasswordRecoveryPage(
          service: PhoneRecoveryService.supabase(),
          onPendingChanged: widget.onPhoneRecoveryPending,
          onRecoveryAuthenticated: widget.onPhoneRecoveryAuthenticated,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return Scaffold(
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) => SingleChildScrollView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: constraints.maxHeight),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 460),
                  child: Card(
                    margin: const EdgeInsets.all(20),
                    child: Padding(
                      padding: const EdgeInsets.all(26),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Image.asset('assets/logo.png', height: 130),
                          const SizedBox(height: 8),
                          Text(
                            l10n.tagline,
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w700,
                              color: Theme.of(context).colorScheme.primary,
                            ),
                          ),
                          const SizedBox(height: 22),
                          TextField(
                            controller: _phone,
                            keyboardType: TextInputType.text,
                            decoration: InputDecoration(
                              labelText: l10n.phoneOrEmail,
                              hintText: l10n.phoneEmailHint,
                              border: OutlineInputBorder(),
                            ),
                          ),
                          const SizedBox(height: 12),
                          TextField(
                            controller: _pin,
                            obscureText: true,
                            onSubmitted: (_) => _busy ? null : _submitLogin(),
                            decoration: InputDecoration(
                              labelText: l10n.passwordOrOldPin,
                              border: OutlineInputBorder(),
                            ),
                          ),
                          Align(
                            alignment: Alignment.centerRight,
                            child: TextButton(
                              onPressed: _busy ? null : _showRecoveryOptions,
                              child: Text(l10n.forgotPassword),
                            ),
                          ),
                          if (_error != null)
                            Text(
                              _error!,
                              style: TextStyle(
                                color: Theme.of(context).colorScheme.error,
                              ),
                            ),
                          const SizedBox(height: 10),
                          SizedBox(
                            width: double.infinity,
                            child: FilledButton(
                              onPressed: _busy ? null : _submitLogin,
                              child: Text(_busy ? l10n.signingIn : l10n.signIn),
                            ),
                          ),
                          TextButton(
                            onPressed: _busy
                                ? null
                                : () => Navigator.of(context).push<void>(
                                    MaterialPageRoute<void>(
                                      builder: (_) => const CreateAccountPage(),
                                    ),
                                  ),
                            child: Text(l10n.createAccount),
                          ),
                          const SizedBox(height: 8),
                          ExpansionTile(
                            tilePadding: EdgeInsets.zero,
                            childrenPadding: EdgeInsets.zero,
                            title: Text(l10n.otherOptions),
                            children: [
                              if (widget.showDemo)
                                TextButton(
                                  onPressed: widget.onDemo,
                                  child: Text(l10n.demoMode),
                                ),
                              TextButton.icon(
                                onPressed: () => Navigator.of(context).push(
                                  MaterialPageRoute<void>(
                                    builder: (_) => DisplaySettingsPage(
                                      settings: widget.displaySettings,
                                      languageSettings: widget.languageSettings,
                                    ),
                                  ),
                                ),
                                icon: const Icon(Icons.contrast),
                                label: Text(l10n.displayAndLanguage),
                              ),
                              TextButton.icon(
                                onPressed: () => Navigator.of(context).push(
                                  MaterialPageRoute<void>(
                                    builder: (_) => const LegalDocumentsPage(
                                      apiBase: _apiBase,
                                    ),
                                  ),
                                ),
                                icon: const Icon(Icons.privacy_tip_outlined),
                                label: Text(l10n.termsPrivacy),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class CreateAccountPage extends StatefulWidget {
  const CreateAccountPage({super.key});

  @override
  State<CreateAccountPage> createState() => _CreateAccountPageState();
}

class _CreateAccountPageState extends State<CreateAccountPage> {
  final _identifier = TextEditingController();
  final _password = TextEditingController();
  final _confirmPassword = TextEditingController();
  bool _busy = false;
  bool _showPassword = false;
  String? _error;

  @override
  void dispose() {
    _identifier.dispose();
    _password.dispose();
    _confirmPassword.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final l10n = AppLocalizations.of(context)!;
    final identifier = _identifier.text.trim();
    final password = _password.text;
    if (password.length < 8) {
      setState(() => _error = l10n.passwordMin8);
      return;
    }
    if (password != _confirmPassword.text) {
      setState(() => _error = l10n.passwordMismatch);
      return;
    }

    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final auth = Supabase.instance.client.auth;
      if (identifier.contains('@')) {
        final email = resolveAuthEmail(
          identifier: identifier,
          creatingAccount: true,
          authEmailDomain: _authDomain,
        );
        final response = await auth.signUp(
          email: email,
          password: password,
          emailRedirectTo: _authRedirect,
        );
        if (response.session == null) {
          if (!mounted) return;
          Navigator.of(context).pop();
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(l10n.accountCreatedConfirmEmail)),
          );
          return;
        }
      } else {
        final phone = PhoneRecoveryService.normalizePhone(identifier);
        final response = await auth.signUp(
          phone: phone,
          password: password,
          channel: OtpChannel.whatsapp,
        );
        if (response.session == null) {
          if (!mounted) return;
          Navigator.of(context).push<void>(
            MaterialPageRoute<void>(
              builder: (_) => PhoneSignupVerificationPage(phone: phone),
            ),
          );
          return;
        }
      }
      if (mounted) {
        Navigator.of(context).pop();
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(l10n.accountCreatedWelcome)));
      }
    } on FormatException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } on AuthException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } catch (_) {
      if (mounted) setState(() => _error = l10n.connectionRetry);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.createAccount)),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) => SingleChildScrollView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            padding: const EdgeInsets.all(20),
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: constraints.maxHeight),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 460),
                  child: Card(
                    child: Padding(
                      padding: const EdgeInsets.all(26),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            l10n.createAccount,
                            textAlign: TextAlign.center,
                            style: Theme.of(context).textTheme.headlineSmall,
                          ),
                          const SizedBox(height: 22),
                          TextField(
                            controller: _identifier,
                            keyboardType: TextInputType.text,
                            autofillHints: const [
                              AutofillHints.email,
                              AutofillHints.telephoneNumber,
                            ],
                            decoration: InputDecoration(
                              labelText: l10n.phoneOrEmail,
                              hintText: l10n.phoneEmailHint,
                              border: const OutlineInputBorder(),
                            ),
                          ),
                          const SizedBox(height: 12),
                          TextField(
                            controller: _password,
                            obscureText: !_showPassword,
                            autofillHints: const [AutofillHints.newPassword],
                            decoration: InputDecoration(
                              labelText: l10n.passwordOrOldPin,
                              border: const OutlineInputBorder(),
                              suffixIcon: IconButton(
                                onPressed: () => setState(
                                  () => _showPassword = !_showPassword,
                                ),
                                icon: Icon(
                                  _showPassword
                                      ? Icons.visibility_off_outlined
                                      : Icons.visibility_outlined,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 12),
                          TextField(
                            controller: _confirmPassword,
                            obscureText: !_showPassword,
                            autofillHints: const [AutofillHints.newPassword],
                            onSubmitted: (_) => _busy ? null : _submit(),
                            decoration: InputDecoration(
                              labelText: l10n.confirmPassword,
                              border: const OutlineInputBorder(),
                            ),
                          ),
                          if (_error != null) ...[
                            const SizedBox(height: 12),
                            Text(
                              _error!,
                              style: TextStyle(
                                color: Theme.of(context).colorScheme.error,
                              ),
                            ),
                          ],
                          const SizedBox(height: 18),
                          FilledButton(
                            onPressed: _busy ? null : _submit,
                            child: Text(
                              _busy ? l10n.creatingAccount : l10n.createAccount,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class PhoneSignupVerificationPage extends StatefulWidget {
  const PhoneSignupVerificationPage({required this.phone, super.key});

  final String phone;

  @override
  State<PhoneSignupVerificationPage> createState() =>
      _PhoneSignupVerificationPageState();
}

class _PhoneSignupVerificationPageState
    extends State<PhoneSignupVerificationPage> {
  final _code = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  Future<void> _verify() async {
    final l10n = AppLocalizations.of(context)!;
    final code = _code.text.trim();
    if (!RegExp(r'^\d{4,8}$').hasMatch(code)) {
      setState(() => _error = l10n.enterReceivedCode);
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final response = await Supabase.instance.client.auth.verifyOTP(
        phone: widget.phone,
        token: code,
        type: OtpType.sms,
      );
      if (response.session == null) {
        throw const AuthException('Le code n’a pas ouvert de session.');
      }
      if (mounted) {
        Navigator.of(context).popUntil((route) => route.isFirst);
      }
    } on AuthException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } catch (_) {
      if (mounted) setState(() => _error = l10n.connectionRetry);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.verifyYourNumber)),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Icon(Icons.chat_outlined, size: 42),
                      const SizedBox(height: 14),
                      Text(
                        l10n.signupWhatsappOtpSent,
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: 8),
                      Text(widget.phone, textAlign: TextAlign.center),
                      const SizedBox(height: 20),
                      TextField(
                        controller: _code,
                        keyboardType: TextInputType.number,
                        autofillHints: const [AutofillHints.oneTimeCode],
                        onSubmitted: (_) => _busy ? null : _verify(),
                        decoration: InputDecoration(
                          labelText: l10n.enterWhatsappCode,
                          border: const OutlineInputBorder(),
                        ),
                      ),
                      if (_error != null) ...[
                        const SizedBox(height: 12),
                        Text(
                          _error!,
                          style: TextStyle(
                            color: Theme.of(context).colorScheme.error,
                          ),
                        ),
                      ],
                      const SizedBox(height: 18),
                      FilledButton(
                        onPressed: _busy ? null : _verify,
                        child: Text(
                          _busy ? l10n.verifying : l10n.verifyCodeContinue,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class PasswordRecoveryPage extends StatefulWidget {
  const PasswordRecoveryPage({
    required this.changePassword,
    required this.onComplete,
    super.key,
  });

  final Future<void> Function(String password) changePassword;
  final VoidCallback onComplete;

  @override
  State<PasswordRecoveryPage> createState() => _PasswordRecoveryPageState();
}

class _PasswordRecoveryPageState extends State<PasswordRecoveryPage> {
  final _password = TextEditingController();
  final _confirmation = TextEditingController();
  bool _busy = false;
  String? _error;

  Future<void> _save() async {
    final l10n = AppLocalizations.of(context)!;
    if (_password.text.length < 8) {
      setState(() => _error = l10n.passwordEightError);
      return;
    }
    if (_password.text != _confirmation.text) {
      setState(() => _error = l10n.passwordMismatch);
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.changePassword(_password.text);
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(l10n.passwordUpdated)));
        widget.onComplete();
      }
    } on AuthException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } catch (_) {
      if (mounted) {
        setState(() => _error = l10n.passwordUpdateFailed);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  void dispose() {
    _password.dispose();
    _confirmation.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.resetPasswordTitle)),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 460),
          child: Card(
            margin: const EdgeInsets.all(20),
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(l10n.passwordEightHint),
                  const SizedBox(height: 16),
                  TextField(
                    controller: _password,
                    obscureText: true,
                    decoration: InputDecoration(labelText: l10n.newPassword),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _confirmation,
                    obscureText: true,
                    decoration: InputDecoration(
                      labelText: l10n.confirmPassword,
                    ),
                  ),
                  if (_error != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 12),
                      child: Text(
                        _error!,
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.error,
                        ),
                      ),
                    ),
                  const SizedBox(height: 16),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      onPressed: _busy ? null : _save,
                      child: Text(_busy ? l10n.saving : l10n.save),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class LocalStore implements VigieConversationHistory {
  LocalStore._();
  static final instance = LocalStore._();
  Database? _db;
  String? _scope;
  String? _workspaceId;
  Database get db => _db!;

  Future<void> open({
    String scope = 'demo',
    String? workspaceId,
    Directory? rootOverride,
  }) async {
    if (_db != null && _scope == scope && _workspaceId == workspaceId) return;
    await _db?.close();
    final root = rootOverride ?? await getApplicationSupportDirectory();
    final safeScope = scope.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');
    _db = await openDatabase(
      p.join(root.path, 'gluck_one_$safeScope.sqlite'),
      version: 5,
      onCreate: (db, _) async {
        await db.execute(
          '''CREATE TABLE products(id TEXT PRIMARY KEY, name TEXT NOT NULL, sku TEXT, category TEXT, unit TEXT NOT NULL, purchase_price INTEGER NOT NULL, average_cost INTEGER NOT NULL, retail_price INTEGER NOT NULL, wholesale_price INTEGER, stock_milli INTEGER NOT NULL, alert_milli INTEGER NOT NULL, archived INTEGER NOT NULL DEFAULT 0, updated_at TEXT NOT NULL)''',
        );
        await db.execute(
          '''CREATE TABLE sales(id TEXT PRIMARY KEY, operation_id TEXT UNIQUE NOT NULL, occurred_at TEXT NOT NULL, total INTEGER NOT NULL, paid INTEGER NOT NULL, payment_method TEXT NOT NULL, customer TEXT, due_date TEXT, cancelled_at TEXT)''',
        );
        await db.execute(
          '''CREATE TABLE sale_items(id INTEGER PRIMARY KEY AUTOINCREMENT, sale_id TEXT NOT NULL, product_id TEXT NOT NULL, product_name TEXT NOT NULL, quantity_milli INTEGER NOT NULL, unit_price INTEGER NOT NULL, unit_cost INTEGER NOT NULL)''',
        );
        await db.execute(
          '''CREATE TABLE expenses(id TEXT PRIMARY KEY, operation_id TEXT UNIQUE NOT NULL, label TEXT NOT NULL, category TEXT NOT NULL, amount INTEGER NOT NULL, occurred_at TEXT NOT NULL)''',
        );
        await db.execute(
          '''CREATE TABLE purchases(id TEXT PRIMARY KEY, operation_id TEXT UNIQUE NOT NULL, occurred_at TEXT NOT NULL, total INTEGER NOT NULL, paid INTEGER NOT NULL, supplier TEXT, cancelled_at TEXT)''',
        );
        await db.execute(
          '''CREATE TABLE operation_cancellations(id INTEGER PRIMARY KEY AUTOINCREMENT, operation_kind TEXT NOT NULL, operation_id TEXT NOT NULL, refund_amount INTEGER NOT NULL, created_at TEXT NOT NULL)''',
        );
        await db.execute(
          '''CREATE TABLE purchase_items(id INTEGER PRIMARY KEY AUTOINCREMENT, purchase_id TEXT NOT NULL, product_id TEXT NOT NULL, product_name TEXT NOT NULL, quantity_milli INTEGER NOT NULL, unit_cost INTEGER NOT NULL)''',
        );
        await db.execute(
          '''CREATE TABLE outbox(operation_id TEXT PRIMARY KEY, type TEXT NOT NULL, created_at TEXT NOT NULL, payload TEXT NOT NULL, synced INTEGER NOT NULL DEFAULT 0)''',
        );
        await db.execute(
          '''CREATE TABLE sync_state(key TEXT PRIMARY KEY, value TEXT NOT NULL)''',
        );
        await db.execute(
          '''CREATE TABLE sync_conflicts(operation_id TEXT PRIMARY KEY, entity_type TEXT NOT NULL, reason TEXT NOT NULL, status TEXT NOT NULL)''',
        );
        await db.execute(
          '''CREATE TABLE vigie_conversations(id TEXT PRIMARY KEY, title TEXT NOT NULL, created_at TEXT NOT NULL, updated_at TEXT NOT NULL)''',
        );
        await db.execute(
          '''CREATE TABLE vigie_messages(id TEXT PRIMARY KEY, conversation_id TEXT NOT NULL, role TEXT NOT NULL, content TEXT NOT NULL, metadata_json TEXT, status TEXT NOT NULL, created_at TEXT NOT NULL, FOREIGN KEY(conversation_id) REFERENCES vigie_conversations(id))''',
        );
        await db.execute(
          '''CREATE TABLE tracked_orders(id TEXT PRIMARY KEY, order_type TEXT NOT NULL, display_name TEXT NOT NULL, expected_delivery_at TEXT, total_amount INTEGER NOT NULL, amount_paid INTEGER NOT NULL DEFAULT 0, status TEXT NOT NULL DEFAULT 'pending', details_json TEXT NOT NULL, synced INTEGER NOT NULL DEFAULT 0, updated_at TEXT NOT NULL)''',
        );
      },
      onUpgrade: (db, oldVersion, newVersion) async {
        if (oldVersion < 2) {
          await db.execute('ALTER TABLE products ADD COLUMN sku TEXT');
          await db.execute('ALTER TABLE products ADD COLUMN category TEXT');
          await db.execute(
            'ALTER TABLE products ADD COLUMN archived INTEGER NOT NULL DEFAULT 0',
          );
          await db.execute(
            '''CREATE TABLE purchases(id TEXT PRIMARY KEY, operation_id TEXT UNIQUE NOT NULL, occurred_at TEXT NOT NULL, total INTEGER NOT NULL, paid INTEGER NOT NULL, supplier TEXT)''',
          );
          await db.execute(
            '''CREATE TABLE purchase_items(id INTEGER PRIMARY KEY AUTOINCREMENT, purchase_id TEXT NOT NULL, product_id TEXT NOT NULL, product_name TEXT NOT NULL, quantity_milli INTEGER NOT NULL, unit_cost INTEGER NOT NULL)''',
          );
          await db.execute(
            '''CREATE TABLE sync_state(key TEXT PRIMARY KEY, value TEXT NOT NULL)''',
          );
          await db.execute(
            '''CREATE TABLE sync_conflicts(operation_id TEXT PRIMARY KEY, entity_type TEXT NOT NULL, reason TEXT NOT NULL, status TEXT NOT NULL)''',
          );
        }
        if (oldVersion < 3) {
          await db.execute('ALTER TABLE sales ADD COLUMN cancelled_at TEXT');
          await db.execute(
            'ALTER TABLE purchases ADD COLUMN cancelled_at TEXT',
          );
          await db.execute(
            '''CREATE TABLE operation_cancellations(id INTEGER PRIMARY KEY AUTOINCREMENT, operation_kind TEXT NOT NULL, operation_id TEXT NOT NULL, refund_amount INTEGER NOT NULL, created_at TEXT NOT NULL)''',
          );
        }
        if (oldVersion < 4) {
          await db.execute(
            '''CREATE TABLE vigie_conversations(id TEXT PRIMARY KEY, title TEXT NOT NULL, created_at TEXT NOT NULL, updated_at TEXT NOT NULL)''',
          );
          await db.execute(
            '''CREATE TABLE vigie_messages(id TEXT PRIMARY KEY, conversation_id TEXT NOT NULL, role TEXT NOT NULL, content TEXT NOT NULL, metadata_json TEXT, status TEXT NOT NULL, created_at TEXT NOT NULL, FOREIGN KEY(conversation_id) REFERENCES vigie_conversations(id))''',
          );
        }
        if (oldVersion < 5) {
          await db.execute(
            '''CREATE TABLE tracked_orders(id TEXT PRIMARY KEY, order_type TEXT NOT NULL, display_name TEXT NOT NULL, expected_delivery_at TEXT, total_amount INTEGER NOT NULL, amount_paid INTEGER NOT NULL DEFAULT 0, status TEXT NOT NULL DEFAULT 'pending', details_json TEXT NOT NULL, synced INTEGER NOT NULL DEFAULT 0, updated_at TEXT NOT NULL)''',
          );
        }
      },
    );
    _scope = scope;
    _workspaceId = workspaceId;
  }

  static int toMilli(String raw) {
    final value = raw.trim().replaceAll(',', '.');
    if (!RegExp(r'^\d+(\.\d{1,3})?$').hasMatch(value)) {
      throw const FormatException(
        'Quantité invalide. Maximum trois décimales.',
      );
    }
    final parts = value.split('.');
    final fraction = parts.length == 1
        ? 0
        : int.parse(parts[1].padRight(3, '0'));
    return int.parse(parts[0]) * 1000 + fraction;
  }

  static String fromMilli(int value) {
    final whole = value ~/ 1000;
    final fraction = (value % 1000)
        .toString()
        .padLeft(3, '0')
        .replaceFirst(RegExp(r'0+$'), '');
    return fraction.isEmpty ? '$whole' : '$whole,$fraction';
  }

  static String toApiDecimal(int value) {
    final magnitude = value.abs();
    final whole = magnitude ~/ 1000;
    final fraction = (magnitude % 1000)
        .toString()
        .padLeft(3, '0')
        .replaceFirst(RegExp(r'0+$'), '');
    final sign = value.isNegative ? '-' : '';
    return '$sign$whole${fraction.isEmpty ? '' : '.$fraction'}';
  }

  Future<List<Map<String, Object?>>> products() async =>
      db.query('products', where: 'archived = 0', orderBy: 'name');

  Future<List<Map<String, Object?>>> vigieConversations() async =>
      db.query('vigie_conversations', orderBy: 'updated_at DESC', limit: 50);

  @override
  Future<List<Map<String, Object?>>> listConversations() =>
      vigieConversations();

  Future<List<Map<String, Object?>>> vigieMessages(
    String conversationId,
  ) async => db.query(
    'vigie_messages',
    where: 'conversation_id = ?',
    whereArgs: [conversationId],
    orderBy: 'created_at ASC',
  );

  @override
  Future<List<Map<String, Object?>>> listMessages(String conversationId) =>
      vigieMessages(conversationId);

  Future<void> createVigieConversation({
    required String id,
    required String title,
    required String createdAt,
  }) async {
    await db.insert('vigie_conversations', {
      'id': id,
      'title': title,
      'created_at': createdAt,
      'updated_at': createdAt,
    });
  }

  @override
  Future<void> createConversation({
    required String id,
    required String title,
    required String createdAt,
  }) => createVigieConversation(id: id, title: title, createdAt: createdAt);

  Future<void> touchVigieConversation({
    required String id,
    required String updatedAt,
  }) async {
    await db.update(
      'vigie_conversations',
      {'updated_at': updatedAt},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  @override
  Future<void> touchConversation({
    required String id,
    required String updatedAt,
  }) => touchVigieConversation(id: id, updatedAt: updatedAt);

  Future<void> addVigieMessage({
    required String id,
    required String conversationId,
    required String role,
    required String content,
    String? metadataJson,
    required String status,
    required String createdAt,
  }) async {
    await db.insert('vigie_messages', {
      'id': id,
      'conversation_id': conversationId,
      'role': role,
      'content': content,
      'metadata_json': metadataJson,
      'status': status,
      'created_at': createdAt,
    });
  }

  @override
  Future<void> addMessage({
    required String id,
    required String conversationId,
    required String role,
    required String content,
    String? metadataJson,
    required String status,
    required String createdAt,
  }) => addVigieMessage(
    id: id,
    conversationId: conversationId,
    role: role,
    content: content,
    metadataJson: metadataJson,
    status: status,
    createdAt: createdAt,
  );

  Future<void> updateVigieMessage({
    required String id,
    required String status,
    String? metadataJson,
  }) async {
    await db.update(
      'vigie_messages',
      {
        'status': status,
        if (metadataJson != null) 'metadata_json': metadataJson,
      },
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  @override
  Future<void> updateMessage({
    required String id,
    required String status,
    String? metadataJson,
  }) => updateVigieMessage(id: id, status: status, metadataJson: metadataJson);
  Future<List<Map<String, Object?>>> sales() async =>
      db.rawQuery('''SELECT s.*, c.refund_amount AS refund_amount
        FROM sales s LEFT JOIN operation_cancellations c
          ON c.operation_kind = 'sale' AND c.operation_id = s.operation_id
        ORDER BY s.occurred_at DESC LIMIT 50''');

  Future<void> markCancelled({
    required String kind,
    required String id,
    required String cancelledAt,
    required int refundAmount,
  }) async {
    final table = kind == 'sale' ? 'sales' : 'purchases';
    await db.transaction((txn) async {
      await txn.update(
        table,
        {'cancelled_at': cancelledAt},
        where: 'id = ? OR operation_id = ?',
        whereArgs: [id, id],
      );
      await txn.insert('operation_cancellations', {
        'operation_kind': kind,
        'operation_id': id,
        'refund_amount': refundAmount,
        'created_at': cancelledAt,
      });
    });
  }

  Future<List<Map<String, Object?>>> purchases() async =>
      db.rawQuery('''SELECT p.*, c.refund_amount AS refund_amount
        FROM purchases p LEFT JOIN operation_cancellations c
          ON c.operation_kind = 'purchase' AND c.operation_id = p.operation_id
        ORDER BY p.occurred_at DESC LIMIT 100''');

  /// Seeds only the isolated local showcase database. These rows are synthetic
  /// and deliberately bypass the outbox so they can never sync to a server.
  Future<void> seedDemoDataIfEmpty() async {
    final existing = await db.query('products', columns: ['id'], limit: 1);
    if (existing.isNotEmpty) return;

    final now = DateTime.now().toUtc();
    String atDay(int daysAgo, {int hour = 10}) => DateTime.utc(
      now.year,
      now.month,
      now.day - daysAgo,
      hour,
    ).toIso8601String();
    const products = [
      {
        'id': 'demo-riz-local',
        'name': 'Riz local · sac 25 kg',
        'sku': 'CIME-DEMO-001',
        'category': 'Céréales',
        'unit': 'sac',
        'purchase_price': 18000,
        'average_cost': 18000,
        'retail_price': 25000,
        'wholesale_price': 23500,
        'stock_milli': 12000,
        'alert_milli': 2000,
      },
      {
        'id': 'demo-huile-20l',
        'name': 'Huile végétale · bidon 20 L',
        'sku': 'CIME-DEMO-002',
        'category': 'Épicerie',
        'unit': 'bidon',
        'purchase_price': 20000,
        'average_cost': 20000,
        'retail_price': 25000,
        'wholesale_price': 24000,
        'stock_milli': 8_000,
        'alert_milli': 1_000,
      },
      {
        'id': 'demo-sucre-kg',
        'name': 'Sucre en poudre',
        'sku': 'CIME-DEMO-003',
        'category': 'Épicerie',
        'unit': 'kg',
        'purchase_price': 650,
        'average_cost': 650,
        'retail_price': 800,
        'wholesale_price': 750,
        'stock_milli': 35_000,
        'alert_milli': 5_000,
      },
      {
        'id': 'demo-savon',
        'name': 'Savon de ménage',
        'sku': 'CIME-DEMO-004',
        'category': 'Entretien',
        'unit': 'pièce',
        'purchase_price': 400,
        'average_cost': 400,
        'retail_price': 600,
        'wholesale_price': 550,
        'stock_milli': 24_000,
        'alert_milli': 3_000,
      },
    ];
    await db.transaction((txn) async {
      for (final product in products) {
        await txn.insert('products', {
          ...product,
          'archived': 0,
          'updated_at': atDay(0),
        });
      }

      const sales = [
        {
          'id': 'demo-sale-today',
          'product_id': 'demo-riz-local',
          'product_name': 'Riz local · sac 25 kg',
          'quantity_milli': 1_000,
          'unit_price': 25_000,
          'unit_cost': 18_000,
          'days_ago': 0,
          'total': 25_000,
        },
        {
          'id': 'demo-sale-yesterday',
          'product_id': 'demo-huile-20l',
          'product_name': 'Huile végétale · bidon 20 L',
          'quantity_milli': 1_000,
          'unit_price': 25_000,
          'unit_cost': 20_000,
          'days_ago': 1,
          'total': 25_000,
        },
        {
          'id': 'demo-sale-three-days',
          'product_id': 'demo-sucre-kg',
          'product_name': 'Sucre en poudre',
          'quantity_milli': 5_000,
          'unit_price': 800,
          'unit_cost': 650,
          'days_ago': 3,
          'total': 4_000,
        },
      ];
      for (final sale in sales) {
        final id = sale['id']! as String;
        final occurredAt = atDay(sale['days_ago']! as int);
        await txn.insert('sales', {
          'id': id,
          'operation_id': id,
          'occurred_at': occurredAt,
          'total': sale['total'],
          'paid': sale['total'],
          'payment_method': 'cash',
          'customer': null,
          'due_date': null,
        });
        await txn.insert('sale_items', {
          'sale_id': id,
          'product_id': sale['product_id'],
          'product_name': sale['product_name'],
          'quantity_milli': sale['quantity_milli'],
          'unit_price': sale['unit_price'],
          'unit_cost': sale['unit_cost'],
        });
      }

      for (final purchase in [
        (
          id: 'demo-purchase-rice',
          productId: 'demo-riz-local',
          productName: 'Riz local · sac 25 kg',
          quantityMilli: 5_000,
          unitCost: 18_000,
          daysAgo: 5,
          supplier: 'Grossiste de démonstration',
        ),
        (
          id: 'demo-purchase-oil',
          productId: 'demo-huile-20l',
          productName: 'Huile végétale · bidon 20 L',
          quantityMilli: 3_000,
          unitCost: 20_000,
          daysAgo: 2,
          supplier: 'Dépôt fictif CIME',
        ),
      ]) {
        final occurredAt = atDay(purchase.daysAgo);
        final total = purchase.quantityMilli * purchase.unitCost ~/ 1000;
        await txn.insert('purchases', {
          'id': purchase.id,
          'operation_id': purchase.id,
          'occurred_at': occurredAt,
          'total': total,
          'paid': total,
          'supplier': purchase.supplier,
        });
        await txn.insert('purchase_items', {
          'purchase_id': purchase.id,
          'product_id': purchase.productId,
          'product_name': purchase.productName,
          'quantity_milli': purchase.quantityMilli,
          'unit_cost': purchase.unitCost,
        });
      }

      for (final expense in [
        (
          id: 'demo-expense-transport',
          label: 'Transport du stock',
          category: 'Transport',
          amount: 3_500,
          daysAgo: 0,
        ),
        (
          id: 'demo-expense-packaging',
          label: 'Emballages',
          category: 'Fournitures',
          amount: 1_500,
          daysAgo: 2,
        ),
      ]) {
        await txn.insert('expenses', {
          'id': expense.id,
          'operation_id': expense.id,
          'label': expense.label,
          'category': expense.category,
          'amount': expense.amount,
          'occurred_at': atDay(expense.daysAgo),
        });
      }
    });
  }

  Future<void> addPurchase({
    required String productId,
    required int quantity,
    required int unitCost,
    required int paid,
    String? supplier,
  }) async {
    final id = _uuid.v4();
    final now = DateTime.now().toUtc().toIso8601String();
    await db.transaction((txn) async {
      final rows = await txn.query(
        'products',
        where: 'id = ?',
        whereArgs: [productId],
        limit: 1,
      );
      if (rows.isEmpty) throw StateError('Produit introuvable.');
      final product = rows.first;
      if (product['archived'] == 1) {
        throw StateError('Ce produit est archivé.');
      }
      if (quantity <= 0) throw StateError('La quantité doit être positive.');
      if (unitCost < 0) {
        throw StateError('Le coût unitaire ne peut pas être négatif.');
      }
      final total = calculateLineTotal(quantity, unitCost);
      if (paid < 0 || paid > total) {
        throw StateError('Le montant payé dépasse le montant de l’achat.');
      }

      final oldStock = product['stock_milli'] as int;
      final newStock = oldStock + quantity;
      final oldAverageCost = product['average_cost'] as int;
      final newAverageCost = newStock == 0
          ? unitCost
          : (oldStock * oldAverageCost + quantity * unitCost) ~/ newStock;
      final purchasePayload = {
        'operation_id': id,
        'occurred_at': now,
        'items': [
          {
            'product_id': productId,
            'quantity': toApiDecimal(quantity),
            'unit_cost': unitCost,
          },
        ],
        'amount_paid': paid,
        'supplier_name': supplier?.trim().isEmpty == true
            ? null
            : supplier?.trim(),
      };

      await txn.insert('purchases', {
        'id': id,
        'operation_id': id,
        'occurred_at': now,
        'total': total,
        'paid': paid,
        'supplier': purchasePayload['supplier_name'],
      });
      await txn.insert('purchase_items', {
        'purchase_id': id,
        'product_id': productId,
        'product_name': product['name'],
        'quantity_milli': quantity,
        'unit_cost': unitCost,
      });
      await txn.update(
        'products',
        {
          'stock_milli': newStock,
          'average_cost': newAverageCost,
          'purchase_price': unitCost,
          'updated_at': now,
        },
        where: 'id = ?',
        whereArgs: [productId],
      );
      await txn.insert('outbox', {
        'operation_id': id,
        'type': 'purchase.create',
        'created_at': now,
        'payload': jsonEncode(purchasePayload),
      });
    });
  }

  Future<String?> get lastPullAt async {
    final rows = await db.query(
      'sync_state',
      columns: ['value'],
      where: 'key = ?',
      whereArgs: ['last_pull_at'],
      limit: 1,
    );
    return rows.isEmpty ? null : rows.first['value'] as String;
  }

  static int _number(dynamic value) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    throw const FormatException('Nombre reçu du serveur invalide.');
  }

  Future<bool> applyRemoteChanges(Map<String, dynamic> changes) async {
    final serverTime = changes['server_time'];
    if (serverTime is! String) {
      throw const FormatException('Horodatage serveur absent.');
    }
    DateTime.parse(serverTime);
    List<Map<String, dynamic>> rows(String key) {
      final value = changes[key];
      if (value is! List) throw FormatException('Liste $key absente.');
      return value.map((row) {
        if (row is! Map) throw FormatException('Élément $key invalide.');
        return Map<String, dynamic>.from(row);
      }).toList();
    }

    final products = rows('products');
    final sales = rows('sales');
    final purchases = rows('purchases');
    final expenses = rows('expenses');
    final conflicts = rows('conflicts');
    final rawHasMore = changes['has_more'];
    if (rawHasMore is! Map<String, dynamic> ||
        ![
          'products',
          'sales',
          'purchases',
          'expenses',
          'conflicts',
        ].every((key) => rawHasMore[key] is bool)) {
      throw const FormatException(
        'Indicateurs de pagination serveur absents ou invalides.',
      );
    }
    final hasMore = rawHasMore.values.any((value) => value == true);

    await db.transaction((txn) async {
      for (final product in products) {
        await txn.insert('products', {
          'id': product['id'],
          'name': product['name'],
          'sku': product['sku'],
          'category': product['category'],
          'unit': product['unit'],
          'purchase_price': _number(product['purchase_price']),
          'average_cost': _number(
            product['average_cost'] ?? product['purchase_price'],
          ),
          'retail_price': _number(product['retail_price']),
          'wholesale_price': product['wholesale_price'] == null
              ? null
              : _number(product['wholesale_price']),
          'stock_milli': toMilli(product['stock_quantity'].toString()),
          'alert_milli': toMilli(
            (product['alert_threshold'] ?? '0').toString(),
          ),
          'archived': product['archived'] == true ? 1 : 0,
          'updated_at': product['updated_at'],
        }, conflictAlgorithm: ConflictAlgorithm.replace);
      }

      for (final sale in sales) {
        final operationId = sale['operation_id'] as String;
        await txn.insert('sales', {
          'id': operationId,
          'operation_id': operationId,
          'occurred_at': sale['occurred_at'],
          'total': _number(sale['total_amount']),
          'paid': _number(sale['amount_paid']),
          'payment_method': sale['payment_method'],
          'customer': sale['customer_name'],
          'due_date': sale['due_date'],
        }, conflictAlgorithm: ConflictAlgorithm.replace);
        await txn.delete(
          'sale_items',
          where: 'sale_id = ?',
          whereArgs: [operationId],
        );
        for (final rawItem in sale['items'] as List) {
          final item = Map<String, dynamic>.from(rawItem as Map);
          await txn.insert('sale_items', {
            'sale_id': operationId,
            'product_id': item['product_id'],
            'product_name': item['product_name'],
            'quantity_milli': toMilli(item['quantity'].toString()),
            'unit_price': _number(item['unit_price']),
            'unit_cost': _number(item['unit_cost']),
          });
        }
      }

      for (final purchase in purchases) {
        final operationId = purchase['operation_id'] as String;
        await txn.insert('purchases', {
          'id': operationId,
          'operation_id': operationId,
          'occurred_at': purchase['occurred_at'],
          'total': _number(purchase['total_amount']),
          'paid': _number(purchase['amount_paid']),
          'supplier': purchase['supplier_name'],
        }, conflictAlgorithm: ConflictAlgorithm.replace);
        await txn.delete(
          'purchase_items',
          where: 'purchase_id = ?',
          whereArgs: [operationId],
        );
        for (final rawItem in purchase['items'] as List) {
          final item = Map<String, dynamic>.from(rawItem as Map);
          await txn.insert('purchase_items', {
            'purchase_id': operationId,
            'product_id': item['product_id'],
            'product_name': item['product_name'],
            'quantity_milli': toMilli(item['quantity'].toString()),
            'unit_cost': _number(item['unit_cost']),
          });
        }
      }

      for (final expense in expenses) {
        await txn.insert('expenses', {
          'id': expense['operation_id'],
          'operation_id': expense['operation_id'],
          'label': expense['label'],
          'category': expense['category'],
          'amount': _number(expense['amount']),
          'occurred_at': expense['occurred_at'],
        }, conflictAlgorithm: ConflictAlgorithm.replace);
      }

      for (final conflict in conflicts) {
        await txn.insert('sync_conflicts', {
          'operation_id': conflict['operation_id'],
          'entity_type': conflict['entity_type'],
          'reason': conflict['reason'],
          'status': conflict['status'],
        }, conflictAlgorithm: ConflictAlgorithm.replace);
      }
      if (!hasMore) {
        await txn.insert('sync_state', {
          'key': 'last_pull_at',
          'value': serverTime,
        }, conflictAlgorithm: ConflictAlgorithm.replace);
      }
    });
    return hasMore;
  }

  Future<void> close() async {
    await _db?.close();
    _db = null;
    _scope = null;
  }

  Future<void> addProduct({
    required String name,
    required String unit,
    required int cost,
    required int price,
    required int stock,
    required int alert,
  }) async {
    final id = _uuid.v4();
    final now = DateTime.now().toUtc().toIso8601String();
    final payload = {
      'id': id,
      'name': name.trim(),
      'unit': unit.trim(),
      'purchase_price': cost,
      'retail_price': price,
      'wholesale_price': null,
      'stock_quantity': toApiDecimal(stock),
      'alert_threshold': toApiDecimal(alert),
    };
    await db.transaction((txn) async {
      await txn.insert('products', {
        'id': id,
        'name': name.trim(),
        'unit': unit.trim(),
        'purchase_price': cost,
        'average_cost': cost,
        'retail_price': price,
        'wholesale_price': null,
        'stock_milli': stock,
        'alert_milli': alert,
        'updated_at': now,
      });
      await txn.insert('outbox', {
        'operation_id': id,
        'type': 'product.create',
        'created_at': now,
        'payload': jsonEncode(payload),
      });
    });
  }

  Future<void> updateProduct({
    required String productId,
    required String name,
    required String unit,
    required int cost,
    required int price,
    required int alert,
    bool? archived,
  }) async {
    final operationId = _uuid.v4();
    final now = DateTime.now().toUtc().toIso8601String();
    final payload = <String, Object?>{
      'product_id': productId,
      'name': name.trim(),
      'unit': unit.trim(),
      'purchase_price': cost,
      'retail_price': price,
      'alert_threshold': toApiDecimal(alert),
      if (archived != null) 'archived': archived,
    };
    await db.transaction((txn) async {
      final rows = await txn.query(
        'products',
        where: 'id = ?',
        whereArgs: [productId],
        limit: 1,
      );
      if (rows.isEmpty) throw StateError('Produit introuvable.');
      await txn.update(
        'products',
        {
          'name': name.trim(),
          'unit': unit.trim(),
          'purchase_price': cost,
          'retail_price': price,
          'alert_milli': alert,
          if (archived != null) 'archived': archived ? 1 : 0,
          'updated_at': now,
        },
        where: 'id = ?',
        whereArgs: [productId],
      );
      await txn.insert('outbox', {
        'operation_id': operationId,
        'type': 'product.update',
        'created_at': now,
        'payload': jsonEncode(payload),
      });
    });
  }

  Future<void> adjustStock({
    required String productId,
    required int quantityDelta,
    required String note,
  }) async {
    if (quantityDelta == 0) {
      throw StateError('La variation de stock ne peut pas être nulle.');
    }
    if (note.trim().length < 3) {
      throw StateError('Indiquez un motif d’au moins trois caractères.');
    }
    final operationId = _uuid.v4();
    final now = DateTime.now().toUtc().toIso8601String();
    await db.transaction((txn) async {
      final rows = await txn.query(
        'products',
        where: 'id = ?',
        whereArgs: [productId],
        limit: 1,
      );
      if (rows.isEmpty) throw StateError('Produit introuvable.');
      final product = rows.first;
      if (product['archived'] == 1) {
        throw StateError('Ce produit est archivé.');
      }
      final updatedStock = (product['stock_milli'] as int) + quantityDelta;
      if (updatedStock < 0) {
        throw StateError('Le stock ne peut pas devenir négatif.');
      }
      await txn.update(
        'products',
        {'stock_milli': updatedStock, 'updated_at': now},
        where: 'id = ?',
        whereArgs: [productId],
      );
      await txn.insert('outbox', {
        'operation_id': operationId,
        'type': 'stock.adjust',
        'created_at': now,
        'payload': jsonEncode({
          'product_id': productId,
          'quantity_delta': toApiDecimal(quantityDelta),
          'note': note.trim(),
        }),
      });
    });
  }

  Future<void> addExpense({
    required String label,
    required String category,
    required int amount,
  }) async {
    final id = _uuid.v4();
    final now = DateTime.now().toUtc().toIso8601String();
    final payload = {
      'operation_id': id,
      'label': label,
      'category': category,
      'amount': amount,
      'occurred_at': now,
    };
    await db.transaction((txn) async {
      await txn.insert('expenses', {
        'id': id,
        'operation_id': id,
        'label': label,
        'category': category,
        'amount': amount,
        'occurred_at': now,
      });
      await txn.insert('outbox', {
        'operation_id': id,
        'type': 'expense.create',
        'created_at': now,
        'payload': jsonEncode(payload),
      });
    });
  }

  Future<void> addSale({
    required String productId,
    required int quantity,
    required int unitPrice,
    required int paid,
    required String paymentMethod,
    String? customer,
    String? dueDate,
  }) async {
    final id = _uuid.v4();
    final now = DateTime.now().toUtc().toIso8601String();
    await db.transaction((txn) async {
      final rows = await txn.query(
        'products',
        where: 'id = ?',
        whereArgs: [productId],
        limit: 1,
      );
      if (rows.isEmpty) throw StateError('Produit introuvable.');
      final product = rows.first;
      final stock = product['stock_milli'] as int;
      if (product['archived'] == 1) throw StateError('Ce produit est archivé.');
      if (quantity <= 0 || quantity > stock) {
        throw StateError('Le stock disponible est insuffisant.');
      }
      final total = quantity * unitPrice ~/ 1000;
      if (paid > total) throw StateError('Le montant reçu dépasse le total.');
      if (paid < total &&
          (customer == null || customer.trim().isEmpty || dueDate == null)) {
        throw StateError(
          'Pour une vente à crédit, indiquez le client et l’échéance.',
        );
      }
      final payload = {
        'operation_id': id,
        'occurred_at': now,
        'items': [
          {
            'product_id': productId,
            'quantity': toApiDecimal(quantity),
            'unit_price': unitPrice,
          },
        ],
        'amount_paid': paid,
        'payment_method': paymentMethod,
        'customer_name': customer,
        'due_date': dueDate,
      };
      await txn.insert('sales', {
        'id': id,
        'operation_id': id,
        'occurred_at': now,
        'total': total,
        'paid': paid,
        'payment_method': paymentMethod,
        'customer': customer,
        'due_date': dueDate,
      });
      await txn.insert('sale_items', {
        'sale_id': id,
        'product_id': productId,
        'product_name': product['name'],
        'quantity_milli': quantity,
        'unit_price': unitPrice,
        'unit_cost': product['average_cost'],
      });
      await txn.update(
        'products',
        {'stock_milli': stock - quantity, 'updated_at': now},
        where: 'id = ?',
        whereArgs: [productId],
      );
      await txn.insert('outbox', {
        'operation_id': id,
        'type': 'sale.create',
        'created_at': now,
        'payload': jsonEncode(payload),
      });
    });
  }

  Future<Map<String, int>> dailySummary({DateTime? now}) async {
    final date = now ?? DateTime.now().toUtc();
    return (await periodReport(startDate: date, endDate: date)).summary;
  }

  Future<ReportPeriodData> periodReport({
    required DateTime startDate,
    required DateTime endDate,
  }) async {
    final start = DateTime.utc(startDate.year, startDate.month, startDate.day);
    final inclusiveEnd = DateTime.utc(endDate.year, endDate.month, endDate.day);
    if (inclusiveEnd.isBefore(start)) {
      throw ArgumentError('La date de fin doit suivre la date de début.');
    }
    if (inclusiveEnd.difference(start).inDays > 365) {
      throw ArgumentError('La période du rapport ne peut pas dépasser un an.');
    }
    final exclusiveEnd = inclusiveEnd.add(const Duration(days: 1));
    final startIso = start.toIso8601String();
    final endIso = exclusiveEnd.toIso8601String();
    final allSales = await db.query(
      'sales',
      where: 'occurred_at >= ? AND occurred_at < ?',
      whereArgs: [startIso, endIso],
      orderBy: 'occurred_at ASC',
    );
    final sales = allSales
        .where((sale) => sale['cancelled_at'] == null)
        .toList();
    final cancellations = await db.query(
      'operation_cancellations',
      where: "operation_kind = 'sale' AND created_at >= ? AND created_at < ?",
      whereArgs: [startIso, endIso],
    );
    final expenses = await db.query(
      'expenses',
      where: 'occurred_at >= ? AND occurred_at < ?',
      whereArgs: [startIso, endIso],
      orderBy: 'occurred_at ASC',
    );
    final saleCosts = sales.isEmpty
        ? <Map<String, Object?>>[]
        : await db.rawQuery(
            '''SELECT i.quantity_milli, i.unit_cost
               FROM sale_items i
               JOIN sales s ON s.id = i.sale_id
               WHERE s.cancelled_at IS NULL AND s.occurred_at >= ? AND s.occurred_at < ?''',
            [startIso, endIso],
          );

    var revenue = 0;
    var cash = 0;
    var costs = 0;
    var expenseTotal = 0;
    for (final sale in allSales) {
      cash += sale['paid'] as int;
    }
    for (final sale in sales) {
      revenue += sale['total'] as int;
    }
    for (final cancellation in cancellations) {
      cash -= cancellation['refund_amount'] as int;
    }
    for (final item in saleCosts) {
      costs +=
          ((item['quantity_milli'] as int) * (item['unit_cost'] as int)) ~/
          1000;
    }
    for (final expense in expenses) {
      expenseTotal += expense['amount'] as int;
    }
    final gross = revenue - costs;
    return ReportPeriodData(
      startDate: start,
      endDate: inclusiveEnd,
      summary: {
        'revenue': revenue,
        'cash_received': cash,
        'receivables': revenue - cash,
        'expenses': expenseTotal,
        'gross_profit': gross,
        'estimated_profit': gross - expenseTotal,
        'cash_net_flow': cash - expenseTotal,
        'sales_count': sales.length,
      },
      sales: [
        for (final sale in sales)
          ReportPdfSale(
            occurredAt: DateTime.parse(sale['occurred_at'] as String),
            total: sale['total'] as int,
            paid: sale['paid'] as int,
            paymentMethod: sale['payment_method'] as String,
            customer: sale['customer'] as String?,
          ),
      ],
      expenses: [
        for (final expense in expenses)
          ReportPdfExpense(
            occurredAt: DateTime.parse(expense['occurred_at'] as String),
            label: expense['label'] as String,
            category: expense['category'] as String,
            amount: expense['amount'] as int,
          ),
      ],
    );
  }

  Future<int> pendingCount() async {
    final result = await db.rawQuery(
      'SELECT COUNT(*) AS count FROM outbox WHERE synced = 0',
    );
    return result.first['count'] as int;
  }

  Future<List<Map<String, Object?>>> trackedOrders(String type) => db.query(
    'tracked_orders',
    where: 'order_type = ?',
    whereArgs: [type],
    orderBy: 'updated_at DESC',
  );

  Future<void> cacheServerOrders(String type, List<dynamic> orders) async {
    await db.transaction((txn) async {
      for (final raw in orders) {
        if (raw is! Map) continue;
        final order = Map<String, dynamic>.from(raw);
        final id = order['id'] as String?;
        if (id == null) continue;
        final local = await txn.query(
          'tracked_orders',
          where: 'id = ?',
          whereArgs: [id],
          limit: 1,
        );
        final pendingLocal = local.isNotEmpty && local.first['synced'] == 0;
        if (pendingLocal) continue;
        await txn.insert('tracked_orders', {
          'id': id,
          'order_type': type,
          'display_name':
              order[type == 'supplier' ? 'supplier_name' : 'customer_name'] ??
              'Commande',
          'expected_delivery_at': order['expected_delivery_at'],
          'total_amount': _number(order['total_amount'] ?? 0),
          'amount_paid': _number(
            order[type == 'supplier' ? 'deposit_amount' : 'amount_paid'] ?? 0,
          ),
          'status': order['status'] ?? 'pending',
          'details_json': jsonEncode(order),
          'synced': 1,
          'updated_at':
              order['updated_at'] ??
              order['created_at'] ??
              DateTime.now().toUtc().toIso8601String(),
        }, conflictAlgorithm: ConflictAlgorithm.replace);
      }
    });
  }

  Future<void> queueTrackedOrder({
    required String type,
    required String eventType,
    required String operationId,
    required Map<String, dynamic> payload,
    required String displayName,
    required String? expectedDeliveryAt,
    required int totalAmount,
    required int amountPaid,
    required String status,
    required Map<String, dynamic> details,
  }) async {
    final now = DateTime.now().toUtc().toIso8601String();
    await db.transaction((txn) async {
      await txn.insert('tracked_orders', {
        'id': payload['order_id'] ?? operationId,
        'order_type': type,
        'display_name': displayName,
        'expected_delivery_at': expectedDeliveryAt,
        'total_amount': totalAmount,
        'amount_paid': amountPaid,
        'status': status,
        'details_json': jsonEncode(details),
        'synced': 0,
        'updated_at': now,
      }, conflictAlgorithm: ConflictAlgorithm.replace);
      await txn.insert('outbox', {
        'operation_id': operationId,
        'type': eventType,
        'created_at': now,
        'payload': jsonEncode(payload),
      }, conflictAlgorithm: ConflictAlgorithm.replace);
    });
  }

  Future<void> queueTrackedOrderAction({
    required String orderId,
    required String type,
    required String eventType,
    required Map<String, dynamic> payload,
    required String status,
    Map<String, dynamic>? details,
    int? amountPaid,
  }) async {
    final operationId = _uuid.v4();
    final now = DateTime.now().toUtc().toIso8601String();
    await db.transaction((txn) async {
      final rows = await txn.query(
        'tracked_orders',
        where: 'id = ?',
        whereArgs: [orderId],
        limit: 1,
      );
      if (rows.isNotEmpty) {
        await txn.update(
          'tracked_orders',
          {
            'status': status,
            'synced': 0,
            'updated_at': now,
            if (details != null) 'details_json': jsonEncode(details),
            if (amountPaid != null) 'amount_paid': amountPaid,
            if (details != null)
              'display_name':
                  details[type == 'supplier'
                      ? 'supplier_name'
                      : 'customer_name'] ??
                  rows.first['display_name'],
            if (details != null)
              'expected_delivery_at': details['expected_delivery_at'],
            if (details != null && details['total_amount'] is int)
              'total_amount': details['total_amount'],
            if (details != null && details['amount_paid'] is int)
              'amount_paid': details['amount_paid'],
            if (details != null && details['deposit_amount'] is int)
              'amount_paid': details['deposit_amount'],
          },
          where: 'id = ?',
          whereArgs: [orderId],
        );
      }
      await txn.insert('outbox', {
        'operation_id': operationId,
        'type': eventType,
        'created_at': now,
        'payload': jsonEncode({...payload, 'order_id': orderId}),
      });
      final orderRows = await txn.query(
        'tracked_orders',
        where: 'id = ?',
        whereArgs: [orderId],
        limit: 1,
      );
      if (orderRows.isNotEmpty &&
          (eventType == 'supplier_order.receive' ||
              eventType == 'customer_order.deliver')) {
        final rawDetails = jsonDecode(
          orderRows.first['details_json'] as String,
        );
        if (rawDetails is Map && rawDetails['items'] is List) {
          for (final rawLine in rawDetails['items'] as List) {
            if (rawLine is! Map) continue;
            final line = Map<String, dynamic>.from(rawLine);
            final productId = line['product_id'] as String?;
            if (productId == null) continue;
            final products = await txn.query(
              'products',
              where: 'id = ?',
              whereArgs: [productId],
              limit: 1,
            );
            if (products.isEmpty) continue;
            final product = products.first;
            final quantity = toMilli(line['quantity'].toString());
            final oldStock = product['stock_milli'] as int;
            final isReceipt = eventType == 'supplier_order.receive';
            final updatedStock = oldStock + (isReceipt ? quantity : -quantity);
            if (updatedStock < 0) {
              throw StateError(
                'Stock insuffisant pour livrer ${product['name']}.',
              );
            }
            final oldCost = product['average_cost'] as int;
            final lineCost = _number(line['unit_cost'] ?? oldCost);
            final averageCost = isReceipt && updatedStock > 0
                ? (oldStock * oldCost + quantity * lineCost) ~/ updatedStock
                : oldCost;
            await txn.update(
              'products',
              {
                'stock_milli': updatedStock,
                'average_cost': averageCost,
                'purchase_price': isReceipt
                    ? lineCost
                    : product['purchase_price'],
                'updated_at': now,
              },
              where: 'id = ?',
              whereArgs: [productId],
            );
          }
        }
      }
    });
  }

  Future<void> syncQueue() async {
    if (_apiBase.isEmpty || _supabaseUrl.isEmpty || _supabaseKey.isEmpty) {
      throw StateError('Configurez le backend et Supabase pour synchroniser.');
    }
    final token = Supabase.instance.client.auth.currentSession?.accessToken;
    if (token == null) {
      throw StateError('Connectez-vous avant de synchroniser.');
    }
    await syncWithTransport(
      apiBase: _apiBase,
      accessToken: token,
      workspaceId: _workspaceId,
    );
  }

  Future<void> syncWithTransport({
    required String apiBase,
    required String accessToken,
    String? workspaceId,
    http.Client? transport,
  }) async {
    final client = transport ?? http.Client();
    final base = apiBase.replaceFirst(RegExp(r'/+$'), '');
    try {
      while (true) {
        final queue = await db.query(
          'outbox',
          where: 'synced = 0',
          orderBy: 'created_at, rowid',
          limit: 100,
        );
        if (queue.isEmpty) break;
        final operations = queue
            .map(
              (row) => {
                'operation_id': row['operation_id'],
                'type': row['type'],
                'created_at': row['created_at'],
                'payload': jsonDecode(row['payload'] as String),
              },
            )
            .toList();
        final response = await client.post(
          Uri.parse('$base/api/v1/sync/push'),
          headers: {
            'Authorization': 'Bearer $accessToken',
            if (workspaceId != null) 'X-Workspace-ID': workspaceId,
            'Content-Type': 'application/json',
          },
          body: jsonEncode({'operations': operations}),
        );
        if (response.statusCode != 200) {
          final statusCode = response.statusCode;
          throw StateError('Synchronisation refusée ($statusCode).');
        }
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        final results = data['results'] as List;
        final accepted = results
            .where((result) => result['acknowledged'] == true)
            .map((result) => result['operation_id'] as String)
            .toSet();
        await db.transaction((txn) async {
          for (final id in accepted) {
            final acceptedEvent = queue.firstWhere(
              (row) => row['operation_id'] == id,
            );
            final eventType = acceptedEvent['type'] as String;
            if (eventType.startsWith('supplier_order.') ||
                eventType.startsWith('customer_order.')) {
              final payload = jsonDecode(acceptedEvent['payload'] as String);
              final orderId = payload is Map
                  ? (payload['order_id'] ?? payload['operation_id'])
                  : null;
              if (orderId is String) {
                await txn.update(
                  'tracked_orders',
                  {'synced': 1},
                  where: 'id = ?',
                  whereArgs: [orderId],
                );
              }
            }
            await txn.update(
              'outbox',
              {'synced': 1},
              where: 'operation_id = ?',
              whereArgs: [id],
            );
          }
          final remainingOrderEvents = await txn.query(
            'outbox',
            where: 'synced = 0 AND (type LIKE ? OR type LIKE ?)',
            whereArgs: ['supplier_order.%', 'customer_order.%'],
          );
          for (final row in remainingOrderEvents) {
            final payload = jsonDecode(row['payload'] as String);
            final orderId = payload is Map
                ? (payload['order_id'] ?? payload['operation_id'])
                : null;
            if (orderId is String) {
              await txn.update(
                'tracked_orders',
                {'synced': 0},
                where: 'id = ?',
                whereArgs: [orderId],
              );
            }
          }
        });
        final unacknowledged =
            data['unacknowledged'] as int? ?? queue.length - accepted.length;
        if (unacknowledged > 0 || accepted.length != queue.length) {
          final status = data['subscription_status'] ?? '';
          throw StateError(
            '$unacknowledged opération(s) restent en attente. $status',
          );
        }
      }

      final since = await lastPullAt;
      const cursorTimeKeys = <String, String>{
        'products': 'products_after_updated_at',
        'sales': 'sales_after_created_at',
        'purchases': 'purchases_after_created_at',
        'expenses': 'expenses_after_created_at',
        'conflicts': 'conflicts_after_created_at',
      };
      final cursors = <String, Map<String, String?>>{
        for (final key in cursorTimeKeys.keys)
          key: {'timestamp': null, 'id': null},
      };
      String? snapshot;
      while (true) {
        final query = <String, String>{
          'limit': '500',
          if (since != null) 'since': since,
          if (snapshot != null) 'snapshot': snapshot,
          for (final entry in cursorTimeKeys.entries)
            if (cursors[entry.key]!['timestamp'] != null) ...{
              entry.value: cursors[entry.key]!['timestamp']!,
              '${entry.key}_after_id': cursors[entry.key]!['id']!,
            },
        };
        final response = await client.get(
          Uri.parse('$base/api/v1/sync/pull').replace(queryParameters: query),
          headers: {
            'Authorization': 'Bearer $accessToken',
            if (workspaceId != null) 'X-Workspace-ID': workspaceId,
          },
        );
        if (response.statusCode != 200) {
          final statusCode = response.statusCode;
          throw StateError('Récupération serveur refusée ($statusCode).');
        }
        final body = jsonDecode(response.body);
        if (body is! Map<String, dynamic>) {
          throw const FormatException('Réponse de synchronisation invalide.');
        }
        snapshot ??= body['server_time'] as String?;
        final hasMore = await applyRemoteChanges(body);
        if (!hasMore) break;
        final next = body['next_cursors'];
        if (next is! Map<String, dynamic>) {
          throw const FormatException(
            'Curseurs de pagination serveur absents.',
          );
        }
        for (final key in cursors.keys) {
          final more = (body['has_more'] as Map<String, dynamic>)[key] == true;
          final rawCursor = next[key];
          if (rawCursor == null) {
            if (more) {
              throw FormatException('Curseur de pagination $key absent.');
            }
            continue;
          }
          if (rawCursor is! Map ||
              rawCursor['timestamp'] is! String ||
              rawCursor['id'] is! String) {
            throw FormatException('Curseur de pagination $key invalide.');
          }
          final oldCursor = cursors[key]!;
          if (oldCursor['timestamp'] == rawCursor['timestamp'] &&
              oldCursor['id'] == rawCursor['id']) {
            throw FormatException('La pagination $key ne progresse pas.');
          }
          cursors[key] = {
            'timestamp': rawCursor['timestamp'] as String,
            'id': rawCursor['id'] as String,
          };
        }
      }
    } finally {
      if (transport == null) client.close();
    }
  }
}

class HomePage extends StatefulWidget {
  const HomePage({
    required this.demo,
    required this.onSignOut,
    required this.displaySettings,
    required this.languageSettings,
    this.offlineAccess = false,
    super.key,
  });

  final bool demo;
  final bool offlineAccess;
  final VoidCallback onSignOut;
  final DisplaySettingsController displaySettings;
  final LanguageSettingsController languageSettings;
  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  late Future<void> _databaseReady;
  List<Map<String, dynamic>> _workspaces = [];
  Map<String, dynamic>? _workspace;
  int _tab = 0;
  String? _notice;
  @override
  void initState() {
    super.initState();
    _databaseReady = _initializeWorkspace();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (widget.offlineAccess && _notice == null) {
      _notice = AppLocalizations.of(context)!.offlineAccessActive;
    }
  }

  Future<void> _initializeWorkspace() async {
    if (widget.demo) {
      await LocalStore.instance.open(scope: 'demo');
      await LocalStore.instance.seedDemoDataIfEmpty();
      return;
    }
    final user = Supabase.instance.client.auth.currentUser;
    if (user == null) throw StateError('Session utilisateur absente.');
    unawaited(
      PushDeviceRegistration.initializeAndRegister(apiBaseUrl: _apiBase),
    );
    final root = await getApplicationSupportDirectory();
    final cachedWorkspace = await WorkspaceCache(root).read(user.id);
    try {
      _workspaces = await _fetchWorkspaces();
    } catch (error) {
      if (cachedWorkspace == null || !isWorkspaceOfflineFailure(error)) rethrow;
      _workspace = cachedWorkspace;
      _workspaces = [cachedWorkspace];
      await _openWorkspaceDatabase(cachedWorkspace);
      _notice =
          'Mode hors ligne : les données locales sont ouvertes. La synchronisation reprendra lorsque le service sera disponible.';
      return;
    }
    if (_workspaces.isEmpty) {
      throw StateError('Aucun espace de travail n’est accessible.');
    }
    final preference = File(p.join(root.path, 'workspace_${user.id}.txt'));
    final savedId = await preference.exists()
        ? (await preference.readAsString()).trim()
        : '';
    for (final row in _workspaces) {
      if (row['id'] == savedId) _workspace = row;
    }
    _workspace ??= _workspaces.first;
    await _openWorkspaceDatabase(_workspace!);
    await _writeWorkspaceCache(root, user.id, _workspace!);
    if (_workspace!['id'] != savedId) {
      await preference.writeAsString(_workspace!['id'] as String);
    }
    try {
      await LocalStore.instance.syncQueue();
    } catch (_) {
      _notice =
          'Synchronisation indisponible. Les données déjà présentes sur cet appareil restent accessibles; reconnectez-vous au réseau pour récupérer les données du compte.';
    }
  }

  void _openSupport() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => AssistanceSupportPage(
          apiBase: _apiBase,
          workspaceName: (_workspace?['name'] as String?) ?? '',
        ),
      ),
    );
  }

  void _openDomainTools() {
    final workspace = _workspace;
    final accessToken =
        Supabase.instance.client.auth.currentSession?.accessToken;
    if (workspace == null || accessToken == null || accessToken.isEmpty) {
      setState(
        () => _notice = 'Les outils métier nécessitent une session active.',
      );
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => DomainToolsPage(
          apiBase: _apiBase,
          workspaceId: workspace['id'] as String,
          accessToken: accessToken,
          canWrite: (_workspace?['permissions'] as List<dynamic>? ?? [])
              .cast<String>()
              .contains('workspace.settings.manage'),
        ),
      ),
    );
  }

  Future<void> _openQuickEntry({
    String initialText = '',
    bool startDictation = false,
  }) async {
    final workspace = _workspace;
    final accessToken =
        Supabase.instance.client.auth.currentSession?.accessToken;
    if (workspace == null || accessToken == null || accessToken.isEmpty) return;
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => QuickEntryPage(
          apiBase: _apiBase,
          workspaceId: workspace['id'] as String,
          accessToken: accessToken,
          initialText: initialText,
          startDictation: startDictation,
          historyStore: LocalStore.instance,
        ),
      ),
    );
    if (saved == true) {
      try {
        await LocalStore.instance.syncQueue();
        await _refresh();
      } catch (_) {
        if (mounted) {
          setState(
            () => _notice =
                'Opération enregistrée en ligne. La copie locale sera actualisée lorsque la synchronisation sera disponible.',
          );
        }
      }
    }
  }

  Future<void> _linkRecoveryEmail() async {
    final user = Supabase.instance.client.auth.currentUser;
    if (user == null) return;
    final email = TextEditingController(
      text: user.email?.endsWith('@$_authDomain') == true
          ? ''
          : user.email ?? '',
    );
    final address = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('E-mail de récupération'),
        content: TextField(
          controller: email,
          keyboardType: TextInputType.emailAddress,
          decoration: const InputDecoration(
            labelText: 'Adresse e-mail personnelle',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Annuler'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, email.text.trim()),
            child: const Text('Envoyer la vérification'),
          ),
        ],
      ),
    );
    email.dispose();
    if (address == null || address.isEmpty || !mounted) return;
    try {
      await Supabase.instance.client.auth.updateUser(
        UserAttributes(email: address),
        emailRedirectTo: _authRedirect,
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Vérifiez votre boîte e-mail. Après confirmation, connectez-vous avec cette adresse et votre mot de passe.',
            ),
            duration: Duration(seconds: 7),
          ),
        );
      }
    } on AuthException catch (error) {
      if (mounted) setState(() => _notice = error.message);
    } catch (_) {
      if (mounted) {
        setState(
          () => _notice =
              'Impossible d’envoyer le lien de vérification. Réessayez.',
        );
      }
    }
  }

  Future<void> _manageRecoveryPhone(String? initialPhone) async {
    final verified = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => PhoneLinkPage(
          service: PhoneRecoveryService.supabase(),
          initialPhone: initialPhone,
        ),
      ),
    );
    if (verified == true && mounted) {
      setState(
        () => _notice =
            'Numéro vérifié. Il pourra recevoir les codes de récupération WhatsApp.',
      );
    }
  }

  void _showProfile() {
    final user = widget.demo ? null : Supabase.instance.client.auth.currentUser;
    final profileName = user?.userMetadata?['full_name']?.toString();
    final syntheticEmail = user?.email?.endsWith('@$_authDomain') == true;
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Mon profil'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              widget.demo
                  ? 'Session de démonstration'
                  : profileName?.isNotEmpty == true
                  ? profileName!
                  : 'Compte CIME',
            ),
            if (user?.phone?.isNotEmpty == true)
              Text('Téléphone vérifié : ${user!.phone}'),
            if (user?.email?.isNotEmpty == true && !syntheticEmail)
              Text('E-mail : ${user!.email}'),
            if (user != null && syntheticEmail)
              const Text(
                'Aucun e-mail personnel de récupération n’est lié à ce compte.',
              ),
            if (_workspace != null)
              Text('Espace : ${_workspace!['name']} (${_workspace!['role']})'),
          ],
        ),
        actions: [
          if (user != null)
            TextButton.icon(
              onPressed: () {
                Navigator.pop(dialogContext);
                _linkRecoveryEmail();
              },
              icon: const Icon(Icons.mark_email_unread_outlined),
              label: Text(
                syntheticEmail
                    ? 'Ajouter un e-mail de récupération'
                    : 'Modifier l’e-mail du compte',
              ),
            ),
          if (user != null)
            TextButton.icon(
              onPressed: () {
                Navigator.pop(dialogContext);
                _manageRecoveryPhone(user.phone);
              },
              icon: const Icon(Icons.chat_outlined),
              label: Text(
                user.phone?.isNotEmpty == true
                    ? 'Modifier le numéro de récupération'
                    : 'Ajouter un numéro WhatsApp',
              ),
            ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Fermer'),
          ),
          FilledButton.icon(
            onPressed: () {
              Navigator.pop(dialogContext);
              _openSupport();
            },
            icon: const Icon(Icons.support_agent),
            label: const Text('Assistance et support'),
          ),
        ],
      ),
    );
  }

  Future<List<Map<String, dynamic>>> _fetchWorkspaces() async {
    if (_apiBase.isEmpty) {
      throw StateError('Le backend n’est pas configuré (API_BASE_URL).');
    }
    final token = Supabase.instance.client.auth.currentSession?.accessToken;
    if (token == null) throw StateError('Session utilisateur absente.');
    final base = _apiBase.replaceFirst(RegExp(r'/+$'), '');
    final response = await http
        .get(
          Uri.parse('$base/api/v1/workspaces'),
          headers: {'Authorization': 'Bearer $token'},
        )
        .timeout(const Duration(seconds: 5));
    if (response.statusCode == 408 ||
        response.statusCode == 429 ||
        response.statusCode >= 500) {
      throw const WorkspaceServiceUnavailableException();
    }
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw StateError(
        'Chargement des espaces refusé (${response.statusCode}).',
      );
    }
    return (jsonDecode(response.body) as List).cast<Map<String, dynamic>>();
  }

  Future<void> _openWorkspaceDatabase(Map<String, dynamic> workspace) async {
    final userId = Supabase.instance.client.auth.currentUser!.id;
    final id = workspace['id'] as String;
    final scope = workspace['type'] == 'personal'
        ? userId
        : '${userId}_workspace_$id';
    await LocalStore.instance.open(scope: scope, workspaceId: id);
  }

  Future<void> _writeWorkspaceCache(
    Directory root,
    String userId,
    Map<String, dynamic> workspace,
  ) async {
    try {
      await WorkspaceCache(root).write(userId, workspace);
    } on FileSystemException {
      _notice =
          'L’espace est ouvert, mais sa reprise hors ligne n’a pas pu être mémorisée.';
    }
  }

  Future<void> _selectWorkspace(String id) async {
    final selected = _workspaces.firstWhere((item) => item['id'] == id);
    setState(() {
      _workspace = selected;
      _tab = 0;
      _databaseReady = _openWorkspaceDatabase(selected);
    });
    final user = Supabase.instance.client.auth.currentUser!;
    final root = await getApplicationSupportDirectory();
    await File(p.join(root.path, 'workspace_${user.id}.txt')).writeAsString(id);
    await _databaseReady;
    await _writeWorkspaceCache(root, user.id, selected);
    try {
      await LocalStore.instance.syncQueue();
      await _refresh();
    } catch (_) {
      if (mounted) {
        setState(
          () => _notice =
              'Synchronisation indisponible. Réessayez lorsque le réseau sera accessible.',
        );
      }
    }
  }

  Future<void> _createWorkspace() async {
    final name = TextEditingController();
    var workspaceType = 'business';
    final value = await showDialog<Map<String, String>>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Créer un espace'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: name,
                autofocus: true,
                maxLength: 120,
                decoration: const InputDecoration(
                  labelText: 'Nom du groupe ou de l’espace',
                ),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                initialValue: workspaceType,
                decoration: const InputDecoration(
                  labelText: 'Type d’espace',
                  border: OutlineInputBorder(),
                ),
                items: [
                  DropdownMenuItem(
                    value: 'business',
                    child: Text(
                      commercialLaunchEdition
                          ? 'Commerce général / boutique spécialisée'
                          : 'Entreprise',
                    ),
                  ),
                  if (!commercialLaunchEdition) ...[
                    const DropdownMenuItem(
                      value: 'association',
                      child: Text('Association / tontine'),
                    ),
                    const DropdownMenuItem(
                      value: 'family',
                      child: Text('Famille'),
                    ),
                    const DropdownMenuItem(
                      value: 'agriculture',
                      child: Text('Agriculture'),
                    ),
                    const DropdownMenuItem(
                      value: 'livestock',
                      child: Text('Élevage'),
                    ),
                    const DropdownMenuItem(
                      value: 'restaurant',
                      child: Text('Restauration'),
                    ),
                    const DropdownMenuItem(
                      value: 'hospitality',
                      child: Text('Hôtellerie'),
                    ),
                    const DropdownMenuItem(
                      value: 'import_export',
                      child: Text('Import-export'),
                    ),
                    const DropdownMenuItem(
                      value: 'delivery',
                      child: Text('Livraison'),
                    ),
                  ],
                ],
                onChanged: (value) {
                  if (value != null) {
                    setDialogState(() => workspaceType = value);
                  }
                },
              ),
              if (workspaceType == 'association')
                const Padding(
                  padding: EdgeInsets.only(top: 8),
                  child: Text(
                    'Les cotisations et tontines demandent une formule Basique ou supérieure active pour cet espace.',
                  ),
                ),
              if (workspaceType == 'delivery')
                const Padding(
                  padding: EdgeInsets.only(top: 8),
                  child: Text(
                    'Le suivi de livraison est disponible dès la formule Basique.',
                  ),
                ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Annuler'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, {
                'name': name.text.trim(),
                'type': workspaceType,
              }),
              child: const Text('Créer'),
            ),
          ],
        ),
      ),
    );
    name.dispose();
    if (value == null || (value['name'] ?? '').trim().length < 2 || !mounted) {
      return;
    }
    try {
      final token = Supabase.instance.client.auth.currentSession?.accessToken;
      if (token == null || _apiBase.isEmpty) {
        throw StateError('Backend ou session indisponible.');
      }
      final base = _apiBase.replaceFirst(RegExp(r'/+$'), '');
      final response = await http.post(
        Uri.parse('$base/api/v1/workspaces'),
        headers: {
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
        body: jsonEncode({
          'name': value['name'],
          'workspace_type': value['type'],
        }),
      );
      if (response.statusCode != 201) {
        throw StateError('Création refusée (${response.statusCode}).');
      }
      _workspaces = await _fetchWorkspaces();
      await _selectWorkspace(
        (jsonDecode(response.body) as Map<String, dynamic>)['id'] as String,
      );
    } catch (error) {
      if (mounted) {
        setState(() => _notice = 'Création de l’espace impossible : $error');
      }
    }
  }

  Future<void> _respondToInvitation({required bool accept}) async {
    final controller = TextEditingController();
    final token = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(
          accept ? 'Accepter une invitation' : 'Refuser une invitation',
        ),
        content: TextField(
          controller: controller,
          autofocus: true,
          minLines: 1,
          maxLines: 3,
          decoration: const InputDecoration(
            labelText: 'Code d’invitation reçu',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Annuler'),
          ),
          FilledButton(
            onPressed: () =>
                Navigator.pop(dialogContext, controller.text.trim()),
            child: Text(accept ? 'Accepter' : 'Refuser'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (token == null || token.length < 32 || !mounted) return;
    try {
      final accessToken =
          Supabase.instance.client.auth.currentSession?.accessToken;
      if (accessToken == null || _apiBase.isEmpty) {
        throw StateError('Backend ou session indisponible.');
      }
      final base = _apiBase.replaceFirst(RegExp(r'/+$'), '');
      final response = await http.post(
        Uri.parse(
          '$base/api/v1/workspaces/invitations/${accept ? 'accept' : 'reject'}',
        ),
        headers: {
          'Authorization': 'Bearer $accessToken',
          'Content-Type': 'application/json',
        },
        body: jsonEncode({'token': token}),
      );
      final body = jsonDecode(response.body);
      if (response.statusCode < 200 || response.statusCode >= 300) {
        final detail = body is Map ? body['detail'] : null;
        throw StateError(
          detail is Map
              ? (detail['message'] ?? 'Invitation refusée.')
              : (detail ?? 'Invitation refusée.'),
        );
      }
      if (accept) {
        _workspaces = await _fetchWorkspaces();
        await _selectWorkspace(
          (body as Map<String, dynamic>)['workspace_id'] as String,
        );
      }
      if (mounted) {
        setState(
          () => _notice = accept
              ? 'Invitation acceptée; vos données personnelles restent séparées.'
              : 'Invitation refusée.',
        );
      }
    } catch (error) {
      if (mounted) setState(() => _notice = 'Invitation impossible : $error');
    }
  }

  Future<void> _leaveWorkspace() async {
    final current = _workspace;
    if (current == null || current['owner'] == true) return;
    if (!(await showDialog<bool>(
          context: context,
          builder: (dialogContext) => AlertDialog(
            title: const Text('Quitter cette entreprise ?'),
            content: const Text(
              'Votre accès à cette entreprise sera retiré. Votre compte personnel, ses données et vos autres entreprises resteront conservés.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext, false),
                child: const Text('Annuler'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(dialogContext, true),
                child: const Text('Quitter'),
              ),
            ],
          ),
        ) ??
        false)) {
      return;
    }
    try {
      final token = Supabase.instance.client.auth.currentSession?.accessToken;
      if (token == null || _apiBase.isEmpty) {
        throw StateError('Backend ou session indisponible.');
      }
      final base = _apiBase.replaceFirst(RegExp(r'/+$'), '');
      final response = await http.delete(
        Uri.parse('$base/api/v1/workspaces/${current['id']}/membership'),
        headers: {
          'Authorization': 'Bearer $token',
          'X-Workspace-ID': current['id'] as String,
        },
      );
      if (response.statusCode != 204) {
        throw StateError('Départ refusé (${response.statusCode}).');
      }
      _workspaces = await _fetchWorkspaces();
      final personal = _workspaces.firstWhere(
        (row) => row['type'] == 'personal',
      );
      await _selectWorkspace(personal['id'] as String);
    } catch (error) {
      if (mounted) {
        setState(() => _notice = 'Impossible de quitter cet espace : $error');
      }
    }
  }

  Future<void> _refresh() async {
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<void>(
      future: _databaseReady,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Scaffold(
            body: Center(
              child: Text(
                'Ouverture des données impossible : ${snapshot.error}',
              ),
            ),
          );
        }
        if (snapshot.connectionState != ConnectionState.done) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }
        return _buildHome(context);
      },
    );
  }

  Widget _buildHome(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final permissions = widget.demo
        ? <String>{
            'products.read',
            'products.write',
            'sales.read',
            'sales.write',
            'purchases.read',
            'purchases.write',
            'expenses.read',
            'expenses.write',
            'subscriptions.read',
          }
        : Set<String>.from(
            (_workspace?['permissions'] as List<dynamic>? ?? []).cast<String>(),
          );
    const domainLabels = <String, String>{
      'family': 'Famille',
      'business': 'Entreprise',
      'association': 'Association / tontine',
      'agriculture': 'Agriculture',
      'livestock': 'Élevage',
      'restaurant': 'Restauration',
      'hospitality': 'Hôtellerie',
      'import_export': 'Import-export',
      'delivery': 'Livraison',
    };
    final screenWidth = MediaQuery.sizeOf(context).width;
    final compactPhone = screenWidth < 400;
    final useCompactNavigationLabels = screenWidth < 480;
    final workspaceType = _workspace?['type']?.toString();
    final domainLabel = workspaceType == null
        ? null
        : domainLabels[workspaceType];
    final canOpenDomainTools =
        !widget.demo &&
        permissions.contains('workspace.read') &&
        domainLabel != null;
    final destinations =
        <({String key, String label, IconData icon, Widget page})>[];
    final canReadFinancialSummary = permissions.containsAll({
      'sales.read',
      'purchases.read',
      'expenses.read',
    });
    if (canReadFinancialSummary) {
      destinations.add((
        key: 'home',
        label: l10n.home,
        icon: Icons.dashboard_outlined,
        page: DashboardPage(
          notice: _notice,
          onOpenVigie: (text) => _openQuickEntry(initialText: text),
          onDictateVigie: () => _openQuickEntry(startDictation: true),
        ),
      ));
    }
    if (permissions.contains('products.read')) {
      destinations.add((
        key: 'products',
        label: l10n.products,
        icon: Icons.inventory_2_outlined,
        page: ProductsPage(
          onChanged: _refresh,
          canWrite: permissions.contains('products.write'),
        ),
      ));
    }
    final canRecordOperations = permissions.any(
      (permission) => {
        'sales.write',
        'purchases.write',
        'expenses.write',
      }.contains(permission),
    );
    if (!widget.demo &&
        permissions.contains('products.read') &&
        canRecordOperations) {
      destinations.add((
        key: 'quick_entry',
        label: l10n.quickEntry,
        icon: Icons.mic_none_outlined,
        page: Center(
          child: FilledButton.icon(
            onPressed: _openQuickEntry,
            icon: const Icon(Icons.mic),
            label: Text(l10n.quickEntryAction),
          ),
        ),
      ));
    }
    if (!widget.demo && workspaceType == 'business') {
      final token =
          Supabase.instance.client.auth.currentSession?.accessToken ?? '';
      destinations.add((
        key: 'marketplace',
        label: l10n.marketplace,
        icon: Icons.storefront_outlined,
        page: MarketplacePage(
          apiBase: _apiBase,
          workspaceId: _workspace!['id'] as String,
          accessToken: token,
          canManageListings: permissions.contains('products.write'),
          canManageDirectory: permissions.contains('workspace.settings.manage'),
          workspaceName: _workspace!['name'] as String,
        ),
      ));
    }
    if (permissions.contains('sales.read')) {
      destinations.add((
        key: 'sales',
        label: l10n.sales,
        icon: Icons.point_of_sale_outlined,
        page: SalesPage(
          onChanged: _refresh,
          workspaceId: _workspace?['id'] as String?,
          canCancel: permissions.contains('sales.write'),
        ),
      ));
    }
    if (permissions.contains('purchases.read')) {
      destinations.add((
        key: 'purchases',
        label: l10n.purchases,
        icon: Icons.shopping_cart_outlined,
        page: PurchasesPage(
          workspaceId: _workspace?['id'] as String?,
          canCancel: permissions.contains('purchases.write'),
          onChanged: _refresh,
        ),
      ));
    }
    if (!widget.demo &&
        (permissions.contains('sales.read') ||
            permissions.contains('purchases.read'))) {
      destinations.add((
        key: 'orders',
        label: 'Commandes',
        icon: Icons.assignment_outlined,
        page: OrdersPage(
          apiBase: _apiBase,
          workspaceId: _workspace!['id'] as String,
          canReadSupplier: permissions.contains('purchases.read'),
          canWriteSupplier: permissions.contains('purchases.write'),
          canReadCustomer: permissions.contains('sales.read'),
          canWriteCustomer: permissions.contains('sales.write'),
        ),
      ));
    }
    if (permissions.contains('expenses.read')) {
      destinations.add((
        key: 'expenses',
        label: l10n.expenses,
        icon: Icons.receipt_long_outlined,
        page: ExpensesPage(
          onChanged: _refresh,
          canWrite: permissions.contains('expenses.write'),
        ),
      ));
    }
    if (canReadFinancialSummary) {
      destinations.add((
        key: 'reports',
        label: l10n.reports,
        icon: Icons.bar_chart_outlined,
        page: const ReportsPage(),
      ));
    }
    if (permissions.contains('subscriptions.read')) {
      destinations.add((
        key: 'subscription',
        label: l10n.subscription,
        icon: Icons.card_membership_outlined,
        page: SubscriptionPage(
          demo: widget.demo,
          workspaceId: _workspace?['id'] as String?,
        ),
      ));
    }
    if (!widget.demo && permissions.contains('workspace.members.read')) {
      destinations.add((
        key: 'members',
        label: l10n.team,
        icon: Icons.groups_outlined,
        page: WorkspaceMembersPage(
          workspaceId: _workspace!['id'] as String,
          canManage: permissions.contains('workspace.members.manage'),
          canAssignAdmin: _workspace!['owner'] == true,
        ),
      ));
    }
    final selectedIndex = _tab < destinations.length ? _tab : 0;
    final activePage = destinations.isEmpty
        ? Center(child: Text(l10n.noAccess))
        : destinations[selectedIndex].page;
    return Scaffold(
      drawer: Drawer(
        child: SafeArea(
          child: ListView(
            children: [
              const ListTile(
                title: Text('CIME'),
                subtitle: Text('Gestion simple de votre activité'),
                isThreeLine: true,
              ),
              for (var index = 0; index < destinations.length; index++)
                ListTile(
                  leading: Icon(destinations[index].icon),
                  title: Text(destinations[index].label),
                  selected: selectedIndex == index,
                  onTap: () {
                    setState(() => _tab = index);
                    Navigator.pop(context);
                  },
                ),
              if (widget.demo) ...[
                ListTile(
                  leading: const Icon(Icons.auto_awesome_outlined),
                  title: const Text('VIGIE · assistant de gestion'),
                  subtitle: const Text('Exemple de saisie, sans connexion'),
                  onTap: () {
                    Navigator.pop(context);
                    Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const DemoVigiePage(),
                      ),
                    );
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.category_outlined),
                  title: const Text('Fiches métier'),
                  subtitle: const Text('34 fiches · niveaux Basique à Complet'),
                  onTap: () {
                    Navigator.pop(context);
                    Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const DemoIndustryCatalogPage(),
                      ),
                    );
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.tune),
                  title: const Text('Contrôle des formules · Démo'),
                  subtitle: const Text(
                    'Ouvrir/verrouiller les fiches par niveau',
                  ),
                  onTap: () {
                    Navigator.pop(context);
                    Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const DemoPlanControlPage(),
                      ),
                    );
                  },
                ),
              ],
              if (canOpenDomainTools)
                ListTile(
                  leading: const Icon(Icons.auto_awesome_mosaic_outlined),
                  title: Text(l10n.industryTools),
                  subtitle: Text(domainLabel),
                  onTap: () {
                    Navigator.pop(context);
                    _openDomainTools();
                  },
                ),
              ListTile(
                leading: const Icon(Icons.contrast),
                title: Text(l10n.displayAndLanguage),
                subtitle: Text(widget.displaySettings.preference.title(l10n)),
                onTap: () {
                  Navigator.pop(context);
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => DisplaySettingsPage(
                        settings: widget.displaySettings,
                        languageSettings: widget.languageSettings,
                      ),
                    ),
                  );
                },
              ),
              const Divider(),
              ListTile(
                leading: const Icon(Icons.support_agent),
                title: Text(l10n.support),
                onTap: () {
                  Navigator.pop(context);
                  _openSupport();
                },
              ),
              ListTile(
                leading: const Icon(Icons.account_circle_outlined),
                title: Text(l10n.profile),
                onTap: () {
                  Navigator.pop(context);
                  _showProfile();
                },
              ),
              ListTile(
                leading: const Icon(Icons.privacy_tip_outlined),
                title: Text(l10n.legalInfo),
                onTap: () {
                  Navigator.pop(context);
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) =>
                          const LegalDocumentsPage(apiBase: _apiBase),
                    ),
                  );
                },
              ),
            ],
          ),
        ),
      ),
      appBar: AppBar(
        title: Row(
          children: [
            Image.asset(
              'assets/brand_symbol.png',
              width: compactPhone ? 34 : 40,
              height: compactPhone ? 34 : 40,
              fit: BoxFit.contain,
            ),
            const SizedBox(width: 8),
            Text(
              'CIME',
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w900,
                color: Theme.of(context).colorScheme.primary,
              ),
            ),
            const Spacer(),
            if (!widget.demo && _workspace != null)
              PopupMenuButton<String>(
                tooltip: compactPhone
                    ? 'Espace : ${_workspace!['name']} — changer d’espace'
                    : 'Changer d’espace',
                onSelected: (value) {
                  if (value == '__create__') {
                    _createWorkspace();
                  } else if (value == '__accept_invitation__') {
                    _respondToInvitation(accept: true);
                  } else if (value == '__reject_invitation__') {
                    _respondToInvitation(accept: false);
                  } else if (value == '__leave_workspace__') {
                    _leaveWorkspace();
                  } else {
                    _selectWorkspace(value);
                  }
                },
                itemBuilder: (context) => [
                  ..._workspaces.map(
                    (item) => PopupMenuItem<String>(
                      value: item['id'] as String,
                      child: Text('${item['name']} — ${item['role']}'),
                    ),
                  ),
                  const PopupMenuDivider(),
                  const PopupMenuItem<String>(
                    value: '__accept_invitation__',
                    child: Text('Accepter une invitation (code)'),
                  ),
                  const PopupMenuItem<String>(
                    value: '__reject_invitation__',
                    child: Text('Refuser une invitation (code)'),
                  ),
                  if (_workspace!['owner'] != true)
                    const PopupMenuItem<String>(
                      value: '__leave_workspace__',
                      child: Text('Quitter cette entreprise'),
                    ),
                  const PopupMenuItem<String>(
                    value: '__create__',
                    child: Text('Créer un espace'),
                  ),
                ],
                child: compactPhone
                    ? const Padding(
                        padding: EdgeInsets.all(8),
                        child: Icon(Icons.business_outlined),
                      )
                    : Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              _workspace!['name'] as String,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            Text(
                              _workspace!['role'] as String,
                              style: const TextStyle(fontSize: 10),
                            ),
                          ],
                        ),
                      ),
              ),
            IconButton(
              tooltip: 'Synchroniser',
              onPressed: widget.demo
                  ? null
                  : () async {
                      try {
                        await LocalStore.instance.syncQueue();
                        setState(() => _notice = 'Synchronisation terminée.');
                      } catch (e) {
                        setState(() => _notice = e.toString());
                      }
                      await _refresh();
                    },
              icon: const Icon(Icons.sync),
            ),
            if (!widget.demo)
              IconButton(
                tooltip: 'Notifications',
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => NotificationsPage(apiBase: _apiBase),
                  ),
                ),
                icon: const Icon(Icons.notifications_outlined),
              ),
            if (!compactPhone)
              IconButton(
                tooltip: 'Assistance et support',
                onPressed: _openSupport,
                icon: const Icon(Icons.help_outline),
              ),
            PopupMenuButton<String>(
              tooltip: 'Profil et compte',
              onSelected: (value) {
                if (value == 'profile') {
                  _showProfile();
                } else if (value == 'support') {
                  _openSupport();
                } else if (value == 'signout') {
                  widget.onSignOut();
                }
              },
              itemBuilder: (_) => const [
                PopupMenuItem(
                  value: 'profile',
                  child: ListTile(
                    leading: Icon(Icons.person_outline),
                    title: Text('Mon profil'),
                  ),
                ),
                PopupMenuItem(
                  value: 'support',
                  child: ListTile(
                    leading: Icon(Icons.support_agent),
                    title: Text('Assistance et Support'),
                  ),
                ),
                PopupMenuDivider(),
                PopupMenuItem(
                  value: 'signout',
                  child: ListTile(
                    leading: Icon(Icons.logout),
                    title: Text('Déconnexion'),
                  ),
                ),
              ],
              child: const Padding(
                padding: EdgeInsets.all(8),
                child: Icon(Icons.account_circle_outlined),
              ),
            ),
          ],
        ),
        bottom: widget.demo
            ? PreferredSize(
                preferredSize: Size.fromHeight(compactPhone ? 48 : 28),
                child: Builder(
                  builder: (context) => ColoredBox(
                    color: Theme.of(context).colorScheme.secondaryContainer,
                    child: SizedBox(
                      height: compactPhone ? 48 : 28,
                      child: Center(
                        child: Text(
                          'Démonstration locale — aucune donnée n’est synchronisée',
                          textAlign: TextAlign.center,
                          maxLines: compactPhone ? 2 : 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: Theme.of(
                              context,
                            ).colorScheme.onSecondaryContainer,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              )
            : null,
      ),
      body: KeyedSubtree(
        key: ValueKey(_workspace?['id'] ?? 'demo'),
        child: activePage,
      ),
      bottomNavigationBar: destinations.isEmpty
          ? null
          : NavigationBar(
              selectedIndex: selectedIndex,
              onDestinationSelected: (value) => setState(() => _tab = value),
              destinations: destinations
                  .map(
                    (item) => NavigationDestination(
                      icon: Icon(item.icon),
                      label: compactPhone && item.key == 'expenses'
                          ? 'Dép.'
                          : compactPhone && item.key == 'reports'
                          ? 'Rap.'
                          : useCompactNavigationLabels &&
                                item.key == 'subscription'
                          ? 'Abonn.'
                          : item.label,
                      tooltip: item.label,
                    ),
                  )
                  .toList(),
            ),
      floatingActionButton:
          destinations.isNotEmpty &&
              destinations[selectedIndex].key == 'sales' &&
              permissions.contains('sales.write')
          ? FloatingActionButton.extended(
              onPressed: () => _saleDialog(context),
              icon: const Icon(Icons.add),
              label: const Text('Nouvelle vente'),
            )
          : destinations.isNotEmpty &&
                destinations[selectedIndex].key == 'purchases' &&
                permissions.contains('purchases.write')
          ? FloatingActionButton.extended(
              onPressed: () => _purchaseDialog(context),
              icon: const Icon(Icons.add),
              label: const Text('Nouvel achat'),
            )
          : null,
    );
  }

  Future<void> _purchaseDialog(BuildContext context) async {
    final products = await LocalStore.instance.products();
    if (!context.mounted) return;
    if (products.isEmpty) {
      setState(() => _notice = 'Ajoutez d’abord un produit.');
      return;
    }
    String selected = products.first['id'] as String;
    final quantity = TextEditingController(text: '1');
    final unitCost = TextEditingController(
      text: (products.first['purchase_price'] as int).toString(),
    );
    final paid = TextEditingController();
    final supplier = TextEditingController();
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, refresh) => AlertDialog(
          title: const Text('Enregistrer un achat'),
          content: ResponsiveDialogBody(
            maxWidth: 420,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<String>(
                  initialValue: selected,
                  items: products
                      .map(
                        (product) => DropdownMenuItem(
                          value: product['id'] as String,
                          child: Text(product['name'] as String),
                        ),
                      )
                      .toList(),
                  onChanged: (value) {
                    if (value != null) {
                      refresh(() {
                        selected = value;
                        final product = products.firstWhere(
                          (row) => row['id'] == value,
                        );
                        unitCost.text = (product['purchase_price'] as int)
                            .toString();
                      });
                    }
                  },
                  decoration: const InputDecoration(labelText: 'Produit'),
                ),
                TextField(
                  controller: supplier,
                  decoration: const InputDecoration(
                    labelText: 'Fournisseur (facultatif)',
                  ),
                ),
                TextField(
                  controller: quantity,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Quantité (maximum 3 décimales)',
                  ),
                ),
                TextField(
                  controller: unitCost,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Coût unitaire en FCFA',
                  ),
                ),
                TextField(
                  controller: paid,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Montant payé en FCFA',
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Annuler'),
            ),
            FilledButton(
              onPressed: () async {
                try {
                  final product = products.firstWhere(
                    (row) => row['id'] == selected,
                  );
                  final qty = LocalStore.toMilli(quantity.text);
                  final cost = int.parse(unitCost.text);
                  final total = calculateLineTotal(qty, cost);
                  await LocalStore.instance.addPurchase(
                    productId: selected,
                    quantity: qty,
                    unitCost: cost,
                    paid: paid.text.trim().isEmpty
                        ? total
                        : int.parse(paid.text),
                    supplier: supplier.text,
                  );
                  if (!dialogContext.mounted) return;
                  Navigator.pop(dialogContext);
                  await _refresh();
                  if (mounted) {
                    final productName = product['name'] as String;
                    setState(
                      () => _notice =
                          'Achat enregistré; stock mis à jour pour $productName.',
                    );
                  }
                } catch (error) {
                  if (mounted) setState(() => _notice = error.toString());
                }
              },
              child: const Text('Enregistrer l’achat'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _saleDialog(BuildContext context) async {
    final products = await LocalStore.instance.products();
    if (!context.mounted) return;
    if (products.isEmpty) {
      setState(() => _notice = 'Ajoutez d’abord un produit.');
      return;
    }
    String selected = products.first['id'] as String;
    final quantity = TextEditingController(text: '1');
    final unitPrice = TextEditingController(
      text: (products.first['retail_price'] as int).toString(),
    );
    final paid = TextEditingController(text: unitPrice.text);
    final customer = TextEditingController();
    final due = TextEditingController();
    final form = GlobalKey<FormState>();
    var paidWasEdited = false;

    int? totalForForm() {
      try {
        final qty = LocalStore.toMilli(quantity.text);
        final price = int.parse(unitPrice.text.trim());
        if (qty <= 0 || price < 0) return null;
        return calculateLineTotal(qty, price);
      } catch (_) {
        return null;
      }
    }

    void refreshTotals(void Function(void Function()) refresh) {
      final total = totalForForm();
      if (!paidWasEdited && total != null) paid.text = total.toString();
      refresh(() {});
    }

    await showDialog<void>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, refresh) => AlertDialog(
          title: const Text('Enregistrer une vente'),
          content: ResponsiveDialogBody(
            maxWidth: 420,
            child: Form(
              key: form,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  DropdownButtonFormField<String>(
                    initialValue: selected,
                    items: products
                        .map(
                          (x) => DropdownMenuItem(
                            value: x['id'] as String,
                            child: Text(
                              '${x['name']} (${LocalStore.fromMilli(x['stock_milli'] as int)})',
                            ),
                          ),
                        )
                        .toList(),
                    onChanged: (v) {
                      if (v != null) {
                        selected = v;
                        final product = products.firstWhere(
                          (x) => x['id'] == v,
                        );
                        unitPrice.text = (product['retail_price'] as int)
                            .toString();
                        refreshTotals(refresh);
                      }
                    },
                    decoration: const InputDecoration(labelText: 'Produit'),
                  ),
                  TextFormField(
                    controller: quantity,
                    decoration: const InputDecoration(
                      labelText: 'Quantité',
                      hintText: 'Ex. 6 sacs',
                    ),
                    keyboardType: TextInputType.number,
                    onChanged: (_) => refreshTotals(refresh),
                    validator: (value) {
                      try {
                        final qty = LocalStore.toMilli(value ?? '');
                        if (qty <= 0) {
                          return 'La quantité doit être supérieure à 0.';
                        }
                        final product = products.firstWhere(
                          (x) => x['id'] == selected,
                        );
                        if (qty > (product['stock_milli'] as int)) {
                          return 'La quantité dépasse le stock disponible.';
                        }
                      } catch (_) {
                        return 'Saisissez une quantité valide (3 décimales maximum).';
                      }
                      return null;
                    },
                  ),
                  TextFormField(
                    controller: unitPrice,
                    decoration: const InputDecoration(
                      labelText: 'Prix unitaire de vente (FCFA)',
                    ),
                    keyboardType: TextInputType.number,
                    onChanged: (_) => refreshTotals(refresh),
                    validator: (value) {
                      final price = int.tryParse((value ?? '').trim());
                      if (price == null || price < 0) {
                        return 'Saisissez un prix valide en FCFA.';
                      }
                      return null;
                    },
                  ),
                  TextFormField(
                    controller: paid,
                    decoration: const InputDecoration(
                      labelText: 'Montant reçu (FCFA)',
                    ),
                    keyboardType: TextInputType.number,
                    onChanged: (_) {
                      paidWasEdited = true;
                      refresh(() {});
                    },
                    validator: (value) {
                      final received = int.tryParse((value ?? '').trim());
                      final total = totalForForm();
                      if (received == null || received < 0) {
                        return 'Saisissez le montant reçu (0 si rien n’a été payé).';
                      }
                      if (total != null && received > total) {
                        return 'Le montant reçu ne peut pas dépasser le total.';
                      }
                      return null;
                    },
                  ),
                  Card(
                    color: Theme.of(
                      context,
                    ).colorScheme.surfaceContainerHighest,
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        children: [
                          _saleAmountRow(
                            'Total à payer',
                            totalForForm() == null
                                ? '—'
                                : _money(totalForForm()!),
                            emphasize: true,
                          ),
                          const SizedBox(height: 8),
                          _saleAmountRow(
                            'Reçu du client',
                            _money(int.tryParse(paid.text.trim()) ?? 0),
                          ),
                          const Divider(height: 18),
                          _saleAmountRow(
                            'Reste à payer',
                            totalForForm() == null
                                ? '—'
                                : _money(
                                    calculateRemainingSaleBalance(
                                      totalForForm()!,
                                      int.tryParse(paid.text.trim()) ?? 0,
                                    ),
                                  ),
                            emphasize: true,
                          ),
                        ],
                      ),
                    ),
                  ),
                  TextFormField(
                    controller: customer,
                    decoration: const InputDecoration(
                      labelText: 'Client (si crédit)',
                    ),
                    validator: (value) {
                      final total = totalForForm();
                      final received = int.tryParse(paid.text.trim()) ?? 0;
                      if (total != null &&
                          received < total &&
                          (value == null || value.trim().isEmpty)) {
                        return 'Indiquez le client pour suivre le solde.';
                      }
                      return null;
                    },
                  ),
                  TextFormField(
                    controller: due,
                    decoration: const InputDecoration(
                      labelText: 'Échéance (AAAA-MM-JJ, si crédit)',
                    ),
                    validator: (value) {
                      final total = totalForForm();
                      final received = int.tryParse(paid.text.trim()) ?? 0;
                      if (total != null && received < total) {
                        if (value == null || value.trim().isEmpty) {
                          return 'Indiquez une date d’échéance.';
                        }
                        if (DateTime.tryParse(value.trim()) == null) {
                          return 'Utilisez le format AAAA-MM-JJ.';
                        }
                      }
                      return null;
                    },
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Annuler'),
            ),
            FilledButton(
              onPressed: () async {
                if (!(form.currentState?.validate() ?? false)) return;
                try {
                  final qty = LocalStore.toMilli(quantity.text);
                  final price = int.parse(unitPrice.text.trim());
                  await LocalStore.instance.addSale(
                    productId: selected,
                    quantity: qty,
                    unitPrice: price,
                    paid: int.parse(paid.text.trim()),
                    paymentMethod: 'cash',
                    customer: customer.text.isEmpty ? null : customer.text,
                    dueDate: due.text.isEmpty ? null : '${due.text}T00:00:00Z',
                  );
                  if (dialogContext.mounted) {
                    Navigator.pop(dialogContext);
                  }
                  await _refresh();
                } catch (e) {
                  setState(() => _notice = e.toString());
                }
              },
              child: const Text('Confirmer la vente'),
            ),
          ],
        ),
      ),
    );
    quantity.dispose();
    unitPrice.dispose();
    paid.dispose();
    customer.dispose();
    due.dispose();
  }
}

Widget _saleAmountRow(String label, String amount, {bool emphasize = false}) =>
    Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label),
        Text(
          amount,
          style: emphasize
              ? const TextStyle(fontWeight: FontWeight.bold)
              : null,
        ),
      ],
    );

class WorkspaceMembersPage extends StatefulWidget {
  const WorkspaceMembersPage({
    required this.workspaceId,
    required this.canManage,
    required this.canAssignAdmin,
    super.key,
  });
  final String workspaceId;
  final bool canManage;
  final bool canAssignAdmin;
  @override
  State<WorkspaceMembersPage> createState() => _WorkspaceMembersPageState();
}

class _WorkspaceMembersPageState extends State<WorkspaceMembersPage> {
  bool _loading = true;
  String? _error;
  Map<String, dynamic>? _seats;
  List<Map<String, dynamic>> _members = [];
  List<Map<String, dynamic>> _invitations = [];

  String get _base => _apiBase.replaceFirst(RegExp(r'/+$'), '');
  Future<Map<String, String>> _headers({bool json = false}) async {
    final token = Supabase.instance.client.auth.currentSession?.accessToken;
    if (token == null || _apiBase.isEmpty) {
      throw StateError('Session ou backend indisponible.');
    }
    return {
      'Authorization': 'Bearer $token',
      if (json) 'Content-Type': 'application/json',
      'X-Workspace-ID': widget.workspaceId,
    };
  }

  Future<dynamic> _request(
    String path, {
    String method = 'GET',
    Object? body,
  }) async {
    final headers = await _headers(json: body != null);
    final uri = Uri.parse('$_base/api/v1$path');
    final response = method == 'GET'
        ? await http.get(uri, headers: headers)
        : method == 'POST'
        ? await http.post(
            uri,
            headers: headers,
            body: body == null ? null : jsonEncode(body),
          )
        : method == 'PATCH'
        ? await http.patch(uri, headers: headers, body: jsonEncode(body))
        : await http.delete(uri, headers: headers);
    if (response.statusCode == 204) return null;
    final decoded = response.body.isEmpty ? null : jsonDecode(response.body);
    if (response.statusCode < 200 || response.statusCode >= 300) {
      final detail = decoded is Map ? decoded['detail'] : null;
      final message = detail is Map ? detail['message'] : detail;
      throw StateError(
        (message ?? 'Requête refusée (${response.statusCode}).').toString(),
      );
    }
    return decoded;
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (mounted) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    try {
      final seats = await _request('/workspaces/${widget.workspaceId}/seats');
      final members = await _request(
        '/workspaces/${widget.workspaceId}/members',
      );
      final invitations = widget.canManage
          ? await _request('/workspaces/${widget.workspaceId}/invitations')
          : <dynamic>[];
      if (!mounted) return;
      setState(() {
        _seats = Map<String, dynamic>.from(seats as Map);
        _members = (members as List).cast<Map<String, dynamic>>();
        _invitations = (invitations as List).cast<Map<String, dynamic>>();
        _loading = false;
      });
    } catch (error) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = error.toString();
        });
      }
    }
  }

  Future<void> _createInvitation() async {
    final phone = TextEditingController();
    final roles = widget.canAssignAdmin
        ? const [
            'admin',
            'manager',
            'cashier',
            'seller',
            'stock_manager',
            'member',
            'viewer',
          ]
        : const ['cashier', 'seller', 'stock_manager', 'member', 'viewer'];
    var role = roles.contains('seller') ? 'seller' : roles.first;
    final form = GlobalKey<FormState>();
    final payload = await showDialog<Map<String, String>>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, refresh) => AlertDialog(
          title: const Text('Inviter un membre'),
          content: ResponsiveDialogBody(
            maxWidth: 420,
            child: Form(
              key: form,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextFormField(
                    controller: phone,
                    keyboardType: TextInputType.phone,
                    decoration: const InputDecoration(
                      labelText: 'Téléphone international (+226…)',
                    ),
                    validator: (value) =>
                        value == null ||
                            !RegExp(
                              r'^\+[1-9][0-9]{7,14}$',
                            ).hasMatch(value.trim())
                        ? 'Saisissez un numéro au format international.'
                        : null,
                  ),
                  DropdownButtonFormField<String>(
                    initialValue: role,
                    decoration: const InputDecoration(
                      labelText: 'Rôle dans cette entreprise',
                    ),
                    items: roles
                        .map(
                          (item) =>
                              DropdownMenuItem(value: item, child: Text(item)),
                        )
                        .toList(),
                    onChanged: (value) {
                      if (value != null) {
                        refresh(() => role = value);
                      }
                    },
                  ),
                  const Padding(
                    padding: EdgeInsets.only(top: 10),
                    child: Text(
                      'Aucun SMS/e-mail n’est envoyé. Vous recevrez un code à partager manuellement. Le membre doit se connecter avec le numéro invité.',
                      style: TextStyle(fontSize: 12),
                    ),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Annuler'),
            ),
            FilledButton(
              onPressed: () {
                if (form.currentState!.validate()) {
                  Navigator.pop(dialogContext, {
                    'phone_number': phone.text.trim(),
                    'role': role,
                  });
                }
              },
              child: const Text('Créer le code'),
            ),
          ],
        ),
      ),
    );
    phone.dispose();
    if (payload == null || !mounted) return;
    try {
      final invite = Map<String, dynamic>.from(
        await _request(
          '/workspaces/${widget.workspaceId}/invitations',
          method: 'POST',
          body: payload,
        ),
      );
      final token = invite['token'] as String;
      final message =
          'Invitation CIME pour ${invite['role']}. '
          'Connectez-vous à CIME avec ${invite['phone_number']}, choisissez « Saisir un code d’invitation » '
          'dans le menu des espaces et saisissez : $token';
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Code d’invitation à partager une seule fois'),
          content: ResponsiveDialogBody(
            maxWidth: 480,
            child: SelectableText(message),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Fermer'),
            ),
            FilledButton.icon(
              onPressed: () async {
                await Clipboard.setData(ClipboardData(text: message));
                if (dialogContext.mounted) Navigator.pop(dialogContext);
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Message copié; il n’a pas été envoyé.'),
                    ),
                  );
                }
              },
              icon: const Icon(Icons.copy),
              label: const Text('Copier le message'),
            ),
          ],
        ),
      );
      await _load();
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Invitation impossible : $error')),
        );
      }
    }
  }

  Future<void> _renew(Map<String, dynamic> invitation) async {
    try {
      final renewed = Map<String, dynamic>.from(
        await _request(
          '/workspaces/${widget.workspaceId}/invitations/${invitation['id']}/renew',
          method: 'POST',
        ),
      );
      final message =
          'Invitation CIME pour ${renewed['role']}. Connectez-vous avec '
          '${renewed['phone_number']}, puis saisissez ce nouveau code dans le menu des espaces : ${renewed['token']}';
      await Clipboard.setData(ClipboardData(text: message));
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Nouveau code copié; l’ancien est invalide. Le message n’a pas été envoyé.',
            ),
          ),
        );
      }
      await _load();
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Renouvellement impossible : $error')),
        );
      }
    }
  }

  Future<void> _mutate(
    String path, {
    required String method,
    Object? body,
  }) async {
    try {
      await _request(path, method: method, body: body);
      await _load();
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Opération impossible : $error')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(_error!),
              const SizedBox(height: 12),
              FilledButton(onPressed: _load, child: const Text('Réessayer')),
            ],
          ),
        ),
      );
    }
    final limit = _seats?['limit'];
    final count = _seats?['used'] ?? 0;
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: ListTile(
              leading: const Icon(Icons.groups_outlined),
              title: const Text('Membres et sièges'),
              subtitle: Text(
                limit == null
                    ? '$count membre(s) · quota non configuré; invitations bloquées'
                    : '$count / $limit siège(s) utilisés',
              ),
              trailing: widget.canManage
                  ? IconButton(
                      tooltip: 'Inviter un membre',
                      icon: const Icon(Icons.person_add_alt_1),
                      onPressed: _createInvitation,
                    )
                  : null,
            ),
          ),
          if (_seats?['status'] == 'unconfigured')
            const Padding(
              padding: EdgeInsets.all(8),
              child: Text(
                'Avant d’ouvrir les invitations, le propriétaire doit valider le plafond de chaque formule et préciser si le propriétaire compte dans ce plafond.',
                style: TextStyle(color: Colors.deepOrange),
              ),
            ),
          const SizedBox(height: 8),
          Text('Membres', style: Theme.of(context).textTheme.titleLarge),
          if (_members.isEmpty)
            const Card(
              child: ListTile(title: Text('Aucun membre répertorié.')),
            ),
          ..._members.map(
            (member) => Card(
              child: ListTile(
                leading: const CircleAvatar(child: Icon(Icons.person_outline)),
                title: Text(
                  (member['full_name'] as String?)?.isNotEmpty == true
                      ? member['full_name'] as String
                      : (member['phone_number'] as String? ??
                            member['user_id'] as String),
                ),
                subtitle: Text('${member['role']} · ${member['status']}'),
                trailing:
                    widget.canManage &&
                        member['is_owner'] != true &&
                        member['status'] == 'active'
                    ? PopupMenuButton<String>(
                        onSelected: (action) {
                          if (action == '__remove__') {
                            _mutate(
                              '/workspaces/${widget.workspaceId}/members/${member['id']}',
                              method: 'DELETE',
                            );
                          } else {
                            _mutate(
                              '/workspaces/${widget.workspaceId}/members/${member['id']}',
                              method: 'PATCH',
                              body: {'role': action},
                            );
                          }
                        },
                        itemBuilder: (_) {
                          final roles = widget.canAssignAdmin
                              ? [
                                  'admin',
                                  'manager',
                                  'cashier',
                                  'seller',
                                  'stock_manager',
                                  'member',
                                  'viewer',
                                ]
                              : [
                                  'cashier',
                                  'seller',
                                  'stock_manager',
                                  'member',
                                  'viewer',
                                ];
                          return [
                            ...roles
                                .where((item) => item != member['role'])
                                .map(
                                  (item) => PopupMenuItem(
                                    value: item,
                                    child: Text('Rôle : $item'),
                                  ),
                                ),
                            const PopupMenuDivider(),
                            const PopupMenuItem(
                              value: '__remove__',
                              child: Text('Retirer de l’entreprise'),
                            ),
                          ];
                        },
                      )
                    : null,
              ),
            ),
          ),
          if (widget.canManage) ...[
            const SizedBox(height: 12),
            Text('Invitations', style: Theme.of(context).textTheme.titleLarge),
            if (_invitations.isEmpty)
              const Card(child: ListTile(title: Text('Aucune invitation.'))),
            ..._invitations.map(
              (invitation) => Card(
                child: ListTile(
                  leading: Icon(
                    invitation['status'] == 'pending'
                        ? Icons.mail_outline
                        : Icons.mark_email_read_outlined,
                  ),
                  title: Text(
                    invitation['phone_number'] as String? ??
                        'Téléphone non renseigné',
                  ),
                  subtitle: Text(
                    '${invitation['role']} · ${invitation['status']} · expiration ${invitation['expires_at']}',
                  ),
                  trailing:
                      invitation['status'] == 'pending' ||
                          invitation['status'] == 'expired'
                      ? PopupMenuButton<String>(
                          onSelected: (action) {
                            if (action == 'renew') {
                              _renew(invitation);
                            } else {
                              _mutate(
                                '/workspaces/${widget.workspaceId}/invitations/${invitation['id']}',
                                method: 'DELETE',
                              );
                            }
                          },
                          itemBuilder: (_) => [
                            const PopupMenuItem(
                              value: 'renew',
                              child: Text('Renouveler et copier le code'),
                            ),
                            if (invitation['status'] == 'pending')
                              const PopupMenuItem(
                                value: 'revoke',
                                child: Text('Révoquer'),
                              ),
                          ],
                        )
                      : null,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class DashboardPage extends StatefulWidget {
  const DashboardPage({
    this.notice,
    this.onOpenVigie,
    this.onDictateVigie,
    this.summaryFuture,
    this.pendingCountFuture,
    this.productsFuture,
    super.key,
  });
  final String? notice;
  final ValueChanged<String>? onOpenVigie;
  final VoidCallback? onDictateVigie;
  final Future<Map<String, int>>? summaryFuture;
  final Future<int>? pendingCountFuture;
  final Future<List<Map<String, Object?>>>? productsFuture;
  @override
  State<DashboardPage> createState() => _DashboardPageState();
}

class _DashboardPageState extends State<DashboardPage> {
  final _vigieText = TextEditingController();

  @override
  void dispose() {
    _vigieText.dispose();
    super.dispose();
  }

  void _openVigie() {
    widget.onOpenVigie?.call(_vigieText.text.trim());
    _vigieText.clear();
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<Map<String, int>>(
    future: widget.summaryFuture ?? LocalStore.instance.dailySummary(),
    builder: (context, snapshot) {
      final l10n = AppLocalizations.of(context)!;
      final data = snapshot.data ?? {};
      return ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Text(
            l10n.dashboardGreeting,
            style: Theme.of(context).textTheme.headlineMedium?.copyWith(
              color: Theme.of(context).colorScheme.primary,
              fontWeight: FontWeight.bold,
            ),
          ),
          Text(l10n.dashboardIntro),
          if (widget.notice != null)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Text(
                widget.notice!,
                style: TextStyle(color: Theme.of(context).colorScheme.primary),
              ),
            ),
          const SizedBox(height: 16),
          Card(
            clipBehavior: Clip.antiAlias,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      CircleAvatar(
                        backgroundColor: Theme.of(
                          context,
                        ).colorScheme.primaryContainer,
                        child: Icon(
                          Icons.auto_awesome,
                          color: Theme.of(context).colorScheme.primary,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              l10n.quickEntry,
                              style: Theme.of(context).textTheme.titleLarge,
                            ),
                            Text(l10n.quickEntryAction),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _vigieText,
                    minLines: 1,
                    maxLines: 3,
                    textCapitalization: TextCapitalization.sentences,
                    textInputAction: TextInputAction.go,
                    onSubmitted: (_) => _openVigie(),
                    decoration: InputDecoration(
                      hintText: l10n.quickEntryAction,
                      prefixIcon: const Icon(Icons.chat_bubble_outline),
                      border: const OutlineInputBorder(),
                      suffixIcon: IconButton(
                        tooltip: l10n.quickEntryAction,
                        onPressed: widget.onDictateVigie,
                        icon: const Icon(Icons.mic_none),
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Align(
                    alignment: Alignment.centerRight,
                    child: FilledButton.icon(
                      onPressed: widget.onOpenVigie == null ? null : _openVigie,
                      icon: const Icon(Icons.arrow_forward),
                      label: Text(l10n.quickEntry),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          LayoutBuilder(
            builder: (context, constraints) {
              final columns = constraints.maxWidth >= 760
                  ? 3
                  : constraints.maxWidth >= 560
                  ? 2
                  : 1;
              const spacing = 12.0;
              final metricWidth =
                  (constraints.maxWidth - spacing * (columns - 1)) / columns;
              return Wrap(
                spacing: spacing,
                runSpacing: spacing,
                children: [
                  SizedBox(
                    width: constraints.maxWidth,
                    child: FutureBuilder<int>(
                      future:
                          widget.pendingCountFuture ??
                          LocalStore.instance.pendingCount(),
                      builder: (_, pending) => _MetricCard(
                        title: l10n.pendingSync,
                        value: '${pending.data ?? 0}',
                        icon: Icons.cloud_upload_outlined,
                        color: _brandGold,
                      ),
                    ),
                  ),
                  SizedBox(
                    width: metricWidth,
                    child: _MetricCard(
                      title: l10n.revenue,
                      value: _money(data['revenue'] ?? 0),
                      icon: Icons.trending_up,
                      color: _growthGreen,
                    ),
                  ),
                  SizedBox(
                    width: metricWidth,
                    child: _MetricCard(
                      title: l10n.cashReceived,
                      value: _money(data['cash_received'] ?? 0),
                      icon: Icons.payments_outlined,
                      color: Theme.of(context).colorScheme.primary,
                    ),
                  ),
                  SizedBox(
                    width: metricWidth,
                    child: _MetricCard(
                      title: l10n.receivablesCreated,
                      value: _money(data['receivables'] ?? 0),
                      icon: Icons.person_outline,
                      color: _orange,
                    ),
                  ),
                  SizedBox(
                    width: metricWidth,
                    child: _MetricCard(
                      title: l10n.expenses,
                      value: _money(data['expenses'] ?? 0),
                      icon: Icons.receipt_long,
                      color: Colors.redAccent,
                    ),
                  ),
                  SizedBox(
                    width: metricWidth,
                    child: _MetricCard(
                      title: l10n.grossMargin,
                      value: _money(data['gross_profit'] ?? 0),
                      icon: Icons.show_chart,
                      color: Theme.of(context).colorScheme.primary,
                    ),
                  ),
                  SizedBox(
                    width: metricWidth,
                    child: _MetricCard(
                      title: l10n.estimatedProfit,
                      value: _money(data['estimated_profit'] ?? 0),
                      icon: Icons.savings_outlined,
                      color: _growthGreen,
                    ),
                  ),
                ],
              );
            },
          ),
          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Text(
                '${l10n.cashFlowToday(_money(data['cash_net_flow'] ?? 0))}\n${l10n.cashFlowExplanation}',
                style: const TextStyle(height: 1.5),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Card(
            child: ListTile(
              leading: Icon(
                Icons.inventory_2_outlined,
                color: Theme.of(context).colorScheme.primary,
              ),
              title: Text(l10n.stockProducts),
              trailing: FutureBuilder<List<Map<String, Object?>>>(
                future: widget.productsFuture ?? LocalStore.instance.products(),
                builder: (_, value) => Text('${value.data?.length ?? 0}'),
              ),
            ),
          ),
          Text(
            l10n.estimateCosts,
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      );
    },
  );
}

class _MetricCard extends StatelessWidget {
  const _MetricCard({
    required this.title,
    required this.value,
    required this.icon,
    required this.color,
  });
  final String title, value;
  final IconData icon;
  final Color color;
  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Row(
        children: [
          CircleAvatar(
            backgroundColor: color.withValues(alpha: .12),
            child: Icon(icon, color: color),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  value,
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: Theme.of(context).colorScheme.primary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}

class ProductsPage extends StatefulWidget {
  const ProductsPage({
    required this.onChanged,
    required this.canWrite,
    super.key,
  });
  final Future<void> Function() onChanged;
  final bool canWrite;
  @override
  State<ProductsPage> createState() => _ProductsPageState();
}

class _ProductsPageState extends State<ProductsPage> {
  Future<void> _add() async {
    final l10n = AppLocalizations.of(context)!;
    final name = TextEditingController(),
        unit = TextEditingController(text: l10n.unit),
        cost = TextEditingController(text: '0'),
        price = TextEditingController(text: '0'),
        stock = TextEditingController(text: '0'),
        alert = TextEditingController(text: '0');
    final key = GlobalKey<FormState>();
    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.productAdd),
        content: ResponsiveDialogBody(
          maxWidth: 400,
          child: Form(
            key: key,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  controller: name,
                  decoration: InputDecoration(labelText: l10n.productName),
                  validator: (v) => (v == null || v.trim().isEmpty)
                      ? l10n.nameRequired
                      : null,
                ),
                TextFormField(
                  controller: unit,
                  decoration: InputDecoration(labelText: l10n.unitWithExample),
                ),
                TextFormField(
                  controller: cost,
                  decoration: InputDecoration(labelText: l10n.purchasePrice),
                  keyboardType: TextInputType.number,
                ),
                TextFormField(
                  controller: price,
                  decoration: InputDecoration(
                    labelText: l10n.retailPriceDetail,
                  ),
                  keyboardType: TextInputType.number,
                ),
                TextFormField(
                  controller: stock,
                  decoration: InputDecoration(labelText: l10n.initialStock),
                  keyboardType: TextInputType.number,
                ),
                TextFormField(
                  controller: alert,
                  decoration: InputDecoration(labelText: l10n.alertThreshold),
                  keyboardType: TextInputType.number,
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            onPressed: () async {
              if (!key.currentState!.validate()) return;
              try {
                await LocalStore.instance.addProduct(
                  name: name.text,
                  unit: unit.text,
                  cost: int.parse(cost.text),
                  price: int.parse(price.text),
                  stock: LocalStore.toMilli(stock.text),
                  alert: LocalStore.toMilli(alert.text),
                );
                if (!context.mounted) return;
                Navigator.pop(context);
                await widget.onChanged();
                if (!mounted) return;
                setState(() {});
              } catch (e) {
                if (!context.mounted) return;
                ScaffoldMessenger.of(
                  context,
                ).showSnackBar(SnackBar(content: Text(e.toString())));
              }
            },
            child: Text(l10n.save),
          ),
        ],
      ),
    );
  }

  int _signedQuantity(String value) {
    final raw = value.trim().replaceAll(',', '.');
    final negative = raw.startsWith('-');
    final magnitude = negative ? raw.substring(1) : raw;
    if (!RegExp(r'^\d+(\.\d{1,3})?$').hasMatch(magnitude)) {
      throw const FormatException(
        'Quantité invalide. Maximum trois décimales.',
      );
    }
    final parsed = LocalStore.toMilli(magnitude);
    if (parsed == 0) {
      throw const FormatException('La quantité doit être positive.');
    }
    return negative ? -parsed : parsed;
  }

  Future<void> _edit(Map<String, Object?> product) async {
    final l10n = AppLocalizations.of(context)!;
    final name = TextEditingController(text: product['name'] as String);
    final unit = TextEditingController(text: product['unit'] as String);
    final cost = TextEditingController(text: '${product['purchase_price']}');
    final price = TextEditingController(text: '${product['retail_price']}');
    final alert = TextEditingController(
      text: LocalStore.fromMilli(product['alert_milli'] as int),
    );
    final key = GlobalKey<FormState>();
    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(l10n.productEdit),
        content: ResponsiveDialogBody(
          maxWidth: 400,
          child: Form(
            key: key,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  controller: name,
                  decoration: InputDecoration(labelText: l10n.productName),
                  validator: (value) => value == null || value.trim().isEmpty
                      ? l10n.nameRequired
                      : null,
                ),
                TextFormField(
                  controller: unit,
                  decoration: InputDecoration(labelText: l10n.unit),
                  validator: (value) => value == null || value.trim().isEmpty
                      ? l10n.unitRequired
                      : null,
                ),
                TextFormField(
                  controller: cost,
                  decoration: InputDecoration(labelText: l10n.purchasePrice),
                  keyboardType: TextInputType.number,
                  validator: (value) =>
                      int.tryParse(value ?? '') == null || int.parse(value!) < 0
                      ? l10n.amountInvalid
                      : null,
                ),
                TextFormField(
                  controller: price,
                  decoration: InputDecoration(
                    labelText: l10n.retailPriceDetail,
                  ),
                  keyboardType: TextInputType.number,
                  validator: (value) =>
                      int.tryParse(value ?? '') == null || int.parse(value!) < 0
                      ? l10n.amountInvalid
                      : null,
                ),
                TextFormField(
                  controller: alert,
                  decoration: InputDecoration(labelText: l10n.alertThreshold),
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  validator: (value) {
                    try {
                      LocalStore.toMilli(value ?? '');
                      return null;
                    } on FormatException {
                      return l10n.quantityInvalid;
                    }
                  },
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            onPressed: () {
              if (key.currentState!.validate()) {
                Navigator.pop(dialogContext, true);
              }
            },
            child: Text(l10n.save),
          ),
        ],
      ),
    );
    if (saved == true) {
      try {
        await LocalStore.instance.updateProduct(
          productId: product['id'] as String,
          name: name.text,
          unit: unit.text,
          cost: int.parse(cost.text),
          price: int.parse(price.text),
          alert: LocalStore.toMilli(alert.text),
        );
        await widget.onChanged();
        if (mounted) setState(() {});
      } catch (error) {
        if (mounted) {
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(SnackBar(content: Text(error.toString())));
        }
      }
    }
    name.dispose();
    unit.dispose();
    cost.dispose();
    price.dispose();
    alert.dispose();
  }

  Future<void> _adjustStock(Map<String, Object?> product) async {
    final l10n = AppLocalizations.of(context)!;
    final quantity = TextEditingController();
    final note = TextEditingController();
    final key = GlobalKey<FormState>();
    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(l10n.adjustStockFor(product['name'] as String)),
        content: ResponsiveDialogBody(
          maxWidth: 400,
          child: Form(
            key: key,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  controller: quantity,
                  decoration: InputDecoration(
                    labelText: l10n.quantityVariation,
                    hintText: l10n.quantityExample,
                  ),
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                    signed: true,
                  ),
                  validator: (value) {
                    try {
                      _signedQuantity(value ?? '');
                      return null;
                    } on FormatException catch (error) {
                      return error.message.toString().startsWith('La quantité')
                          ? l10n.quantityPositive
                          : l10n.quantityInvalid;
                    }
                  },
                ),
                TextFormField(
                  controller: note,
                  decoration: InputDecoration(labelText: l10n.adjustmentReason),
                  validator: (value) => value == null || value.trim().length < 3
                      ? l10n.adjustmentReasonRequired
                      : null,
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            onPressed: () {
              if (key.currentState!.validate()) {
                Navigator.pop(dialogContext, true);
              }
            },
            child: Text(l10n.save),
          ),
        ],
      ),
    );
    if (saved == true) {
      try {
        await LocalStore.instance.adjustStock(
          productId: product['id'] as String,
          quantityDelta: _signedQuantity(quantity.text),
          note: note.text,
        );
        await widget.onChanged();
        if (mounted) setState(() {});
      } catch (error) {
        if (mounted) {
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(SnackBar(content: Text(error.toString())));
        }
      }
    }
    quantity.dispose();
    note.dispose();
  }

  Future<void> _archive(Map<String, Object?> product) async {
    final l10n = AppLocalizations.of(context)!;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(l10n.archiveProduct),
        content: Text(
          l10n.archiveProductExplanation(product['name'] as String),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(l10n.archive),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await LocalStore.instance.updateProduct(
        productId: product['id'] as String,
        name: product['name'] as String,
        unit: product['unit'] as String,
        cost: product['purchase_price'] as int,
        price: product['retail_price'] as int,
        alert: product['alert_milli'] as int,
        archived: true,
      );
      await widget.onChanged();
      if (mounted) setState(() {});
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(error.toString())));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return Scaffold(
      floatingActionButton: widget.canWrite
          ? FloatingActionButton.extended(
              onPressed: _add,
              icon: const Icon(Icons.add),
              label: Text(l10n.productAdd),
            )
          : null,
      body: FutureBuilder<List<Map<String, Object?>>>(
        future: LocalStore.instance.products(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          final rows = snapshot.data ?? [];
          if (rows.isEmpty) {
            return Center(
              child: Text('${l10n.noProduct} ${l10n.addFirstItem}'),
            );
          }
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Text(
                l10n.myProducts,
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              ...rows.map((x) {
                final stock = x['stock_milli'] as int;
                final alert = x['alert_milli'] as int;
                final isLow = alert > 0 && stock <= alert;
                return Card(
                  child: ListTile(
                    leading: Icon(
                      isLow
                          ? Icons.warning_amber_rounded
                          : Icons.inventory_2_outlined,
                      color: isLow
                          ? Colors.deepOrange
                          : Theme.of(context).colorScheme.primary,
                    ),
                    title: Text(x['name'] as String),
                    subtitle: Text(
                      '${x['unit']} • ${l10n.purchaseAmount} ${_money(x['purchase_price'] as int)} • ${l10n.saleAmount} ${_money(x['retail_price'] as int)}'
                      '${isLow ? '\n${l10n.lowStockLabel(LocalStore.fromMilli(alert), x['unit'] as String)}' : ''}',
                    ),
                    onTap: widget.canWrite ? () => _edit(x) : null,
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          '${LocalStore.fromMilli(stock)}\n${x['unit']}',
                          textAlign: TextAlign.end,
                        ),
                        if (widget.canWrite)
                          PopupMenuButton<String>(
                            tooltip: l10n.productActions,
                            onSelected: (action) {
                              switch (action) {
                                case 'edit':
                                  _edit(x);
                                  break;
                                case 'stock':
                                  _adjustStock(x);
                                  break;
                                case 'archive':
                                  _archive(x);
                                  break;
                              }
                            },
                            itemBuilder: (context) => [
                              PopupMenuItem(
                                value: 'edit',
                                child: Text(l10n.edit),
                              ),
                              PopupMenuItem(
                                value: 'stock',
                                child: Text(l10n.adjustStock),
                              ),
                              PopupMenuItem(
                                value: 'archive',
                                child: Text(l10n.archive),
                              ),
                            ],
                          ),
                      ],
                    ),
                  ),
                );
              }),
            ],
          );
        },
      ),
    );
  }
}

Future<void> _cancelRecordedOperation(
  BuildContext context, {
  required String kind,
  required String id,
  required String workspaceId,
  required Future<void> Function() onChanged,
}) async {
  final messenger = ScaffoldMessenger.of(context);
  final reason = TextEditingController();
  final refund = TextEditingController(text: '0');
  var method = 'cash';
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => StatefulBuilder(
      builder: (context, setDialogState) => AlertDialog(
        title: Text(
          kind == 'sale'
              ? 'Retour ou annulation de vente'
              : 'Retour ou annulation d’achat',
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'Le délai configuré par le Super Administrateur s’applique. Saisissez uniquement le montant déjà remboursé au client ou reçu du fournisseur.',
              ),
              TextField(
                controller: reason,
                decoration: const InputDecoration(labelText: 'Motif du retour'),
                maxLength: 500,
              ),
              TextField(
                controller: refund,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Remboursement réellement effectué/reçu (FCFA)',
                ),
              ),
              DropdownButtonFormField<String>(
                initialValue: method,
                decoration: const InputDecoration(
                  labelText: 'Moyen du remboursement',
                ),
                items: const [
                  DropdownMenuItem(value: 'cash', child: Text('Espèces')),
                  DropdownMenuItem(
                    value: 'orange_money',
                    child: Text('Orange Money'),
                  ),
                  DropdownMenuItem(
                    value: 'moov_money',
                    child: Text('Moov Money'),
                  ),
                  DropdownMenuItem(
                    value: 'telecel_money',
                    child: Text('Telecel Money'),
                  ),
                  DropdownMenuItem(value: 'other', child: Text('Autre')),
                ],
                onChanged: (value) {
                  if (value != null) {
                    setDialogState(() {
                      method = value;
                    });
                  }
                },
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Garder'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Confirmer le retour'),
          ),
        ],
      ),
    ),
  );
  if (confirmed != true) {
    return;
  }
  final refundAmount = int.tryParse(refund.text.trim());
  if (reason.text.trim().length < 3 ||
      refundAmount == null ||
      refundAmount < 0) {
    messenger.showSnackBar(
      const SnackBar(
        content: Text('Vérifiez le motif et le montant du remboursement.'),
      ),
    );
    return;
  }
  final token = Supabase.instance.client.auth.currentSession?.accessToken;
  if (token == null || _apiBase.isEmpty) {
    messenger.showSnackBar(
      const SnackBar(
        content: Text(
          'Connectez-vous et réessayez avec une connexion Internet.',
        ),
      ),
    );
    return;
  }
  final base = _apiBase.replaceFirst(RegExp(r'/+$'), '');
  late http.Response response;
  try {
    response = await http
        .post(
          Uri.parse(
            '$base/api/v1/${kind == 'sale' ? 'sales' : 'purchases'}/$id/cancel',
          ),
          headers: {
            'Authorization': 'Bearer $token',
            'X-Workspace-ID': workspaceId,
            'Content-Type': 'application/json',
          },
          body: jsonEncode({
            'reason': reason.text.trim(),
            'refund_amount': refundAmount,
            'refund_method': refundAmount > 0 ? method : null,
          }),
        )
        .timeout(const Duration(seconds: 20));
  } on Exception catch (error) {
    messenger.showSnackBar(
      SnackBar(content: Text('Impossible de joindre CIME : $error')),
    );
    return;
  }
  dynamic result;
  try {
    result = response.body.isEmpty ? null : jsonDecode(response.body);
  } on FormatException {
    messenger.showSnackBar(
      const SnackBar(
        content: Text(
          'Réponse invalide du serveur. Rien n’a été modifié localement.',
        ),
      ),
    );
    return;
  }
  if (response.statusCode < 200 || response.statusCode >= 300) {
    final detail = result is Map ? result['detail'] : null;
    final message = detail is Map ? detail['message'] : detail;
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          (message ?? 'Annulation refusée (${response.statusCode}).')
              .toString(),
        ),
      ),
    );
    return;
  }
  final cancelledAt =
      (result as Map)['cancelled_at']?.toString() ??
      DateTime.now().toUtc().toIso8601String();
  await LocalStore.instance.markCancelled(
    kind: kind,
    id: id,
    cancelledAt: cancelledAt,
    refundAmount: refundAmount,
  );
  await onChanged();
  messenger.showSnackBar(
    const SnackBar(
      content: Text('Retour enregistré. L’opération reste dans l’historique.'),
    ),
  );
}

class _OrderLineEditor {
  _OrderLineEditor(this.productId, {String quantity = '1', required int price})
    : quantity = TextEditingController(text: quantity),
      price = TextEditingController(text: price.toString());

  String productId;
  final TextEditingController quantity;
  final TextEditingController price;
}

class OrdersPage extends StatefulWidget {
  const OrdersPage({
    required this.apiBase,
    required this.workspaceId,
    required this.canReadSupplier,
    required this.canWriteSupplier,
    required this.canReadCustomer,
    required this.canWriteCustomer,
    super.key,
  });

  final String apiBase;
  final String workspaceId;
  final bool canReadSupplier;
  final bool canWriteSupplier;
  final bool canReadCustomer;
  final bool canWriteCustomer;

  @override
  State<OrdersPage> createState() => _OrdersPageState();
}

class _OrdersPageState extends State<OrdersPage> {
  String _kind = 'supplier';
  bool _loading = true;
  String? _message;
  List<Map<String, Object?>> _orders = [];

  String? get _accessToken =>
      Supabase.instance.client.auth.currentSession?.accessToken;

  Map<String, String> get _headers => {
    if (_accessToken != null) 'Authorization': 'Bearer $_accessToken',
    'X-Workspace-ID': widget.workspaceId,
    'Content-Type': 'application/json',
  };

  @override
  void initState() {
    super.initState();
    _kind = widget.canReadSupplier ? 'supplier' : 'customer';
    _refreshOrders(flush: true);
  }

  Future<void> _refreshOrders({bool flush = false}) async {
    if (mounted) setState(() => _loading = true);
    String? warning;
    if (flush) {
      try {
        await LocalStore.instance.syncQueue();
      } catch (error) {
        warning = error.toString();
      }
    }
    try {
      if (widget.apiBase.isEmpty || _accessToken == null) {
        throw StateError('Session ou service indisponible.');
      }
      final base = widget.apiBase.replaceFirst(RegExp(r'/+$'), '');
      for (final entry in [
        if (widget.canReadSupplier) ('supplier', 'supplier-orders'),
        if (widget.canReadCustomer) ('customer', 'customer-orders'),
      ]) {
        final response = await http
            .get(Uri.parse('$base/api/v1/${entry.$2}'), headers: _headers)
            .timeout(const Duration(seconds: 8));
        if (response.statusCode < 200 || response.statusCode >= 300) {
          throw StateError(
            'Chargement des commandes refusé (${response.statusCode}).',
          );
        }
        await LocalStore.instance.cacheServerOrders(
          entry.$1,
          jsonDecode(response.body) as List<dynamic>,
        );
      }
    } catch (error) {
      warning ??= error.toString();
    }
    _orders = await LocalStore.instance.trackedOrders(_kind);
    if (mounted) {
      setState(() {
        _loading = false;
        _message = warning;
      });
    }
  }

  Future<void> _flushAndRefresh() async {
    try {
      await LocalStore.instance.syncQueue();
      if (mounted)
        setState(() => _message = 'Synchronisation des commandes terminée.');
    } catch (_) {
      if (mounted)
        setState(
          () => _message =
              'Commande enregistrée sur cet appareil; synchronisation en attente de réseau.',
        );
    }
    await _refreshOrders();
  }

  DateTime? _readDate(String? value) =>
      value == null ? null : DateTime.tryParse(value);

  Future<DateTime?> _chooseDeliveryDate(DateTime? initial) async {
    final now = DateTime.now();
    final date = await showDatePicker(
      context: context,
      initialDate: initial ?? now,
      firstDate: DateTime(now.year - 2),
      lastDate: DateTime(now.year + 10),
      helpText: 'Date prévue de livraison',
    );
    return date == null ? null : DateTime(date.year, date.month, date.day, 12);
  }

  Future<void> _createOrder(String kind) async {
    final products = await LocalStore.instance.products();
    if (!mounted) return;
    if (products.isEmpty) {
      setState(
        () => _message =
            'Ajoutez au moins un produit avant de créer une commande.',
      );
      return;
    }
    final name = TextEditingController();
    final deposit = TextEditingController(text: '0');
    String? selectedMethod = 'cash';
    DateTime? delivery;
    final lines = <_OrderLineEditor>[
      _OrderLineEditor(
        products.first['id'] as String,
        price:
            products.first[kind == 'supplier'
                    ? 'purchase_price'
                    : 'retail_price']
                as int,
      ),
    ];
    final draft = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, refresh) => AlertDialog(
          title: Text(
            kind == 'supplier'
                ? 'Commander au fournisseur'
                : 'Enregistrer une commande client',
          ),
          content: SizedBox(
            width: 520,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 520),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextField(
                      controller: name,
                      decoration: InputDecoration(
                        labelText: kind == 'supplier'
                            ? 'Fournisseur'
                            : 'Client',
                      ),
                    ),
                    const SizedBox(height: 10),
                    OutlinedButton.icon(
                      onPressed: () async {
                        final selected = await _chooseDeliveryDate(delivery);
                        if (selected != null)
                          refresh(() => delivery = selected);
                      },
                      icon: const Icon(Icons.event),
                      label: Text(
                        delivery == null
                            ? 'Date de livraison facultative'
                            : 'Livraison prévue le ${MaterialLocalizations.of(context).formatShortDate(delivery!)}',
                      ),
                    ),
                    for (var index = 0; index < lines.length; index++) ...[
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            child: DropdownButtonFormField<String>(
                              initialValue: lines[index].productId,
                              decoration: const InputDecoration(
                                labelText: 'Produit',
                              ),
                              items: products
                                  .map(
                                    (product) => DropdownMenuItem(
                                      value: product['id'] as String,
                                      child: Text(
                                        product['name'] as String,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                  )
                                  .toList(),
                              onChanged: (value) {
                                if (value == null) return;
                                final product = products.firstWhere(
                                  (item) => item['id'] == value,
                                );
                                refresh(() {
                                  lines[index].productId = value;
                                  lines[index].price.text =
                                      (product[kind == 'supplier'
                                                  ? 'purchase_price'
                                                  : 'retail_price']
                                              as int)
                                          .toString();
                                });
                              },
                            ),
                          ),
                          if (lines.length > 1)
                            IconButton(
                              onPressed: () =>
                                  refresh(() => lines.removeAt(index)),
                              icon: const Icon(Icons.remove_circle_outline),
                            ),
                        ],
                      ),
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: lines[index].quantity,
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                    decimal: true,
                                  ),
                              decoration: const InputDecoration(
                                labelText: 'Quantité',
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: TextField(
                              controller: lines[index].price,
                              keyboardType: TextInputType.number,
                              decoration: InputDecoration(
                                labelText: kind == 'supplier'
                                    ? 'Coût unitaire'
                                    : 'Prix unitaire',
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                    Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton.icon(
                        onPressed: () => refresh(
                          () => lines.add(
                            _OrderLineEditor(
                              products.first['id'] as String,
                              price:
                                  products.first[kind == 'supplier'
                                          ? 'purchase_price'
                                          : 'retail_price']
                                      as int,
                            ),
                          ),
                        ),
                        icon: const Icon(Icons.add),
                        label: const Text('Ajouter un produit'),
                      ),
                    ),
                    TextField(
                      controller: deposit,
                      keyboardType: TextInputType.number,
                      decoration: InputDecoration(
                        labelText: kind == 'supplier'
                            ? 'Acompte fournisseur (FCFA, facultatif)'
                            : 'Acompte reçu (FCFA, facultatif)',
                      ),
                    ),
                    if (kind == 'customer')
                      DropdownButtonFormField<String>(
                        initialValue: selectedMethod,
                        decoration: const InputDecoration(
                          labelText: 'Moyen de paiement de l’acompte',
                        ),
                        items: const [
                          DropdownMenuItem(
                            value: 'cash',
                            child: Text('Espèces'),
                          ),
                          DropdownMenuItem(
                            value: 'orange_money',
                            child: Text('Orange Money'),
                          ),
                          DropdownMenuItem(
                            value: 'moov_money',
                            child: Text('Moov Money'),
                          ),
                          DropdownMenuItem(
                            value: 'telecel_money',
                            child: Text('Telecel Money'),
                          ),
                          DropdownMenuItem(
                            value: 'other',
                            child: Text('Autre'),
                          ),
                        ],
                        onChanged: (value) =>
                            refresh(() => selectedMethod = value),
                      ),
                  ],
                ),
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Annuler'),
            ),
            FilledButton(
              onPressed: () {
                if (name.text.trim().isEmpty) return;
                final parsedLines = <Map<String, dynamic>>[];
                var total = 0;
                for (final line in lines) {
                  final quantity = LocalStore.toMilli(line.quantity.text);
                  final price = int.tryParse(line.price.text.trim());
                  if (quantity <= 0 || price == null || price < 0) return;
                  total += calculateLineTotal(quantity, price);
                  final product = products.firstWhere(
                    (item) => item['id'] == line.productId,
                  );
                  parsedLines.add({
                    'product_id': line.productId,
                    'product_name': product['name'],
                    'quantity': LocalStore.toApiDecimal(quantity),
                    if (kind == 'supplier') 'unit_cost': price,
                    if (kind == 'customer') 'unit_price': price,
                    if (kind == 'customer')
                      'unit_cost': product['average_cost'],
                  });
                }
                final amount = int.tryParse(
                  deposit.text.trim().isEmpty ? '0' : deposit.text.trim(),
                );
                if (amount == null || amount < 0 || amount > total) return;
                Navigator.pop(dialogContext, {
                  'name': name.text.trim(),
                  'items': parsedLines,
                  'total': total,
                  'deposit': amount,
                  'method': selectedMethod ?? 'cash',
                  'delivery': delivery?.toUtc().toIso8601String(),
                });
              },
              child: const Text('Enregistrer'),
            ),
          ],
        ),
      ),
    );
    for (final line in lines) {
      line.quantity.dispose();
      line.price.dispose();
    }
    name.dispose();
    deposit.dispose();
    if (draft == null) return;
    final operationId = _uuid.v4();
    final now = DateTime.now().toUtc().toIso8601String();
    final payload = <String, dynamic>{
      'operation_id': operationId,
      if (kind == 'supplier') 'supplier_name': draft['name'],
      if (kind == 'customer') 'customer_name': draft['name'],
      'expected_delivery_at': draft['delivery'],
      'items': draft['items'],
      if (kind == 'supplier') 'deposit_amount': draft['deposit'],
      if (kind == 'customer') ...{
        'deposit_amount': draft['deposit'],
        'deposit_method': draft['method'],
      },
    };
    final details = {
      'id': operationId,
      'operation_id': operationId,
      if (kind == 'supplier') 'supplier_name': draft['name'],
      if (kind == 'customer') 'customer_name': draft['name'],
      'expected_delivery_at': draft['delivery'],
      'items': draft['items'],
      'total_amount': draft['total'],
      if (kind == 'supplier') 'deposit_amount': draft['deposit'],
      if (kind == 'customer') ...{
        'amount_paid': draft['deposit'],
        'payments': <dynamic>[],
      },
      'status': 'pending',
      'created_at': now,
      'updated_at': now,
    };
    await LocalStore.instance.queueTrackedOrder(
      type: kind,
      eventType: '${kind}_order.create',
      operationId: operationId,
      payload: payload,
      displayName: draft['name'] as String,
      expectedDeliveryAt: draft['delivery'] as String?,
      totalAmount: draft['total'] as int,
      amountPaid: draft['deposit'] as int,
      status: 'pending',
      details: details,
    );
    await _flushAndRefresh();
  }

  Future<void> _editOrder(Map<String, Object?> row) async {
    final id = row['id'] as String;
    final kind = row['order_type'] as String;
    final details =
        jsonDecode(row['details_json'] as String) as Map<String, dynamic>;
    final name = TextEditingController(text: row['display_name'] as String);
    final deposit = TextEditingController(text: '${row['amount_paid']}');
    DateTime? delivery = _readDate(row['expected_delivery_at'] as String?);
    final changes = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, refresh) => AlertDialog(
          title: const Text('Modifier la commande en attente'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: name,
                decoration: InputDecoration(
                  labelText: kind == 'supplier' ? 'Fournisseur' : 'Client',
                ),
              ),
              OutlinedButton.icon(
                onPressed: () async {
                  final date = await _chooseDeliveryDate(delivery);
                  if (date != null) refresh(() => delivery = date);
                },
                icon: const Icon(Icons.event),
                label: Text(
                  delivery == null
                      ? 'Aucune date prévue'
                      : 'Livraison le ${MaterialLocalizations.of(context).formatShortDate(delivery!)}',
                ),
              ),
              if (kind == 'supplier')
                TextField(
                  controller: deposit,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Acompte fournisseur (FCFA)',
                  ),
                ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Annuler'),
            ),
            FilledButton(
              onPressed: () {
                final amount = int.tryParse(deposit.text.trim());
                if (name.text.trim().isEmpty ||
                    (kind == 'supplier' &&
                        (amount == null ||
                            amount < 0 ||
                            amount > (row['total_amount'] as int))))
                  return;
                final body = <String, dynamic>{
                  if (kind == 'supplier')
                    'supplier_name': name.text.trim()
                  else
                    'customer_name': name.text.trim(),
                  'expected_delivery_at': delivery?.toUtc().toIso8601String(),
                  if (kind == 'supplier') 'deposit_amount': amount,
                };
                Navigator.pop(dialogContext, body);
              },
              child: const Text('Enregistrer'),
            ),
          ],
        ),
      ),
    );
    name.dispose();
    deposit.dispose();
    if (changes == null) return;
    final updated = {
      ...details,
      ...changes,
      'updated_at': DateTime.now().toUtc().toIso8601String(),
    };
    await LocalStore.instance.queueTrackedOrderAction(
      orderId: id,
      type: kind,
      eventType: '${kind}_order.update',
      payload: changes,
      status: 'pending',
      details: updated,
    );
    await _flushAndRefresh();
  }

  Future<void> _addCustomerPayment(Map<String, Object?> row) async {
    final details =
        jsonDecode(row['details_json'] as String) as Map<String, dynamic>;
    final amount = TextEditingController();
    var method = 'cash';
    final result = await showDialog<(int, String)?>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, refresh) => AlertDialog(
          title: const Text('Enregistrer un acompte'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: amount,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Montant reçu (FCFA)',
                ),
              ),
              DropdownButtonFormField<String>(
                initialValue: method,
                items: const [
                  DropdownMenuItem(value: 'cash', child: Text('Espèces')),
                  DropdownMenuItem(
                    value: 'orange_money',
                    child: Text('Orange Money'),
                  ),
                  DropdownMenuItem(
                    value: 'moov_money',
                    child: Text('Moov Money'),
                  ),
                  DropdownMenuItem(
                    value: 'telecel_money',
                    child: Text('Telecel Money'),
                  ),
                  DropdownMenuItem(value: 'other', child: Text('Autre')),
                ],
                onChanged: (value) => refresh(() => method = value ?? 'cash'),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Annuler'),
            ),
            FilledButton(
              onPressed: () {
                final value = int.tryParse(amount.text.trim());
                final remaining =
                    (row['total_amount'] as int) - (row['amount_paid'] as int);
                if (value == null || value <= 0 || value > remaining) return;
                Navigator.pop(dialogContext, (value, method));
              },
              child: const Text('Enregistrer'),
            ),
          ],
        ),
      ),
    );
    amount.dispose();
    if (result == null) return;
    final paymentId = _uuid.v4();
    final payments = List<dynamic>.from(details['payments'] as List? ?? [])
      ..add({
        'operation_id': paymentId,
        'amount': result.$1,
        'payment_method': result.$2,
        'paid_at': DateTime.now().toUtc().toIso8601String(),
      });
    await LocalStore.instance.queueTrackedOrderAction(
      orderId: row['id'] as String,
      type: 'customer',
      eventType: 'customer_order.payment',
      payload: {
        'operation_id': paymentId,
        'amount': result.$1,
        'payment_method': result.$2,
      },
      status: 'pending',
      details: {
        ...details,
        'payments': payments,
        'amount_paid': (row['amount_paid'] as int) + result.$1,
      },
      amountPaid: (row['amount_paid'] as int) + result.$1,
    );
    await _flushAndRefresh();
  }

  Future<void> _completeOrder(Map<String, Object?> row) async {
    final kind = row['order_type'] as String;
    final id = row['id'] as String;
    var payment = 0;
    var method = 'cash';
    if (kind == 'customer') {
      final amount = TextEditingController(
        text: '${(row['total_amount'] as int) - (row['amount_paid'] as int)}',
      );
      final result = await showDialog<(int, String)?>(
        context: context,
        builder: (dialogContext) => StatefulBuilder(
          builder: (context, refresh) => AlertDialog(
            title: const Text('Livrer et enregistrer la vente'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: amount,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Montant reçu à la livraison (FCFA)',
                  ),
                ),
                DropdownButtonFormField<String>(
                  initialValue: method,
                  items: const [
                    DropdownMenuItem(value: 'cash', child: Text('Espèces')),
                    DropdownMenuItem(
                      value: 'orange_money',
                      child: Text('Orange Money'),
                    ),
                    DropdownMenuItem(
                      value: 'moov_money',
                      child: Text('Moov Money'),
                    ),
                    DropdownMenuItem(
                      value: 'telecel_money',
                      child: Text('Telecel Money'),
                    ),
                    DropdownMenuItem(value: 'other', child: Text('Autre')),
                  ],
                  onChanged: (value) => refresh(() => method = value ?? 'cash'),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext),
                child: const Text('Annuler'),
              ),
              FilledButton(
                onPressed: () {
                  final value = int.tryParse(amount.text.trim());
                  final due =
                      (row['total_amount'] as int) -
                      (row['amount_paid'] as int);
                  if (value == null || value < 0 || value > due) return;
                  Navigator.pop(dialogContext, (value, method));
                },
                child: const Text('Confirmer la livraison'),
              ),
            ],
          ),
        ),
      );
      amount.dispose();
      if (result == null) return;
      payment = result.$1;
      method = result.$2;
    }
    final details =
        jsonDecode(row['details_json'] as String) as Map<String, dynamic>;
    await LocalStore.instance.queueTrackedOrderAction(
      orderId: id,
      type: kind,
      eventType: kind == 'supplier'
          ? 'supplier_order.receive'
          : 'customer_order.deliver',
      payload: kind == 'supplier'
          ? <String, dynamic>{}
          : {'delivery_payment': payment, 'payment_method': method},
      status: kind == 'supplier' ? 'received' : 'delivered',
      details: {
        ...details,
        'status': kind == 'supplier' ? 'received' : 'delivered',
      },
      amountPaid: kind == 'customer'
          ? (row['amount_paid'] as int) + payment
          : null,
    );
    await _flushAndRefresh();
  }

  @override
  Widget build(BuildContext context) {
    final canSupplier = widget.canReadSupplier;
    final canCustomer = widget.canReadCustomer;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Commandes'),
        actions: [
          IconButton(
            onPressed: () => _refreshOrders(flush: true),
            tooltip: 'Actualiser et synchroniser',
            icon: const Icon(Icons.sync),
          ),
        ],
      ),
      body: Column(
        children: [
          if (canSupplier && canCustomer)
            Padding(
              padding: const EdgeInsets.all(12),
              child: SegmentedButton<String>(
                segments: const [
                  ButtonSegment(
                    value: 'supplier',
                    label: Text('Fournisseurs'),
                    icon: Icon(Icons.local_shipping_outlined),
                  ),
                  ButtonSegment(
                    value: 'customer',
                    label: Text('Clients'),
                    icon: Icon(Icons.person_outline),
                  ),
                ],
                selected: {_kind},
                onSelectionChanged: (value) {
                  setState(() => _kind = value.first);
                  _refreshOrders();
                },
              ),
            ),
          if (_message != null)
            MaterialBanner(
              content: Text(_message!),
              actions: [
                TextButton(
                  onPressed: () => setState(() => _message = null),
                  child: const Text('Fermer'),
                ),
              ],
            ),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : _orders.isEmpty
                ? Center(
                    child: Text(
                      _kind == 'supplier'
                          ? 'Aucune commande fournisseur.'
                          : 'Aucune commande client.',
                    ),
                  )
                : RefreshIndicator(
                    onRefresh: () => _refreshOrders(flush: true),
                    child: ListView.builder(
                      padding: const EdgeInsets.fromLTRB(12, 4, 12, 96),
                      itemCount: _orders.length,
                      itemBuilder: (context, index) {
                        final row = _orders[index];
                        final pending = row['status'] == 'pending';
                        final synced = row['synced'] == 1;
                        final date = _readDate(
                          row['expected_delivery_at'] as String?,
                        );
                        final paid = row['amount_paid'] as int;
                        final total = row['total_amount'] as int;
                        return Card(
                          child: Padding(
                            padding: const EdgeInsets.all(14),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        row['display_name'] as String,
                                        style: Theme.of(
                                          context,
                                        ).textTheme.titleMedium,
                                      ),
                                    ),
                                    Chip(label: Text(row['status'] as String)),
                                  ],
                                ),
                                Text(
                                  'Total estimé : $total FCFA · ${_kind == 'supplier' ? 'Acompte payé' : 'Déjà reçu'} : $paid FCFA',
                                ),
                                Text('Reste : ${total - paid} FCFA'),
                                if (date != null)
                                  Text(
                                    'Livraison prévue : ${MaterialLocalizations.of(context).formatMediumDate(date.toLocal())}',
                                  ),
                                if (!synced)
                                  const Padding(
                                    padding: EdgeInsets.only(top: 6),
                                    child: Text(
                                      'En attente de synchronisation',
                                      style: TextStyle(color: Colors.orange),
                                    ),
                                  ),
                                if (pending &&
                                    (_kind == 'supplier'
                                        ? widget.canWriteSupplier
                                        : widget.canWriteCustomer))
                                  Wrap(
                                    spacing: 4,
                                    children: [
                                      TextButton.icon(
                                        onPressed: () => _editOrder(row),
                                        icon: const Icon(Icons.edit_outlined),
                                        label: const Text('Modifier'),
                                      ),
                                      if (_kind == 'customer')
                                        TextButton.icon(
                                          onPressed: () =>
                                              _addCustomerPayment(row),
                                          icon: const Icon(
                                            Icons.payments_outlined,
                                          ),
                                          label: const Text('Acompte'),
                                        ),
                                      FilledButton.tonalIcon(
                                        onPressed: () => _completeOrder(row),
                                        icon: Icon(
                                          _kind == 'supplier'
                                              ? Icons.inventory_2_outlined
                                              : Icons.local_shipping_outlined,
                                        ),
                                        label: Text(
                                          _kind == 'supplier'
                                              ? 'Réceptionner'
                                              : 'Livrer',
                                        ),
                                      ),
                                    ],
                                  ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ),
          ),
        ],
      ),
      floatingActionButton:
          (_kind == 'supplier'
              ? widget.canWriteSupplier
              : widget.canWriteCustomer)
          ? FloatingActionButton.extended(
              onPressed: () => _createOrder(_kind),
              icon: const Icon(Icons.add),
              label: Text(
                _kind == 'supplier' ? 'Commander' : 'Nouvelle commande client',
              ),
            )
          : null,
    );
  }
}

class NotificationsPage extends StatefulWidget {
  const NotificationsPage({required this.apiBase, super.key});
  final String apiBase;
  @override
  State<NotificationsPage> createState() => _NotificationsPageState();
}

class _NotificationsPageState extends State<NotificationsPage> {
  List<Map<String, dynamic>> _items = [];
  bool _loading = true;
  String? _error;

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final token = Supabase.instance.client.auth.currentSession?.accessToken;
      if (token == null || widget.apiBase.isEmpty)
        throw StateError('Connectez-vous pour consulter les notifications.');
      final base = widget.apiBase.replaceFirst(RegExp(r'/+$'), '');
      final response = await http
          .get(
            Uri.parse('$base/api/v1/notifications'),
            headers: {'Authorization': 'Bearer $token'},
          )
          .timeout(const Duration(seconds: 8));
      if (response.statusCode != 200)
        throw StateError('Lecture refusée (${response.statusCode}).');
      final body = jsonDecode(response.body) as Map<String, dynamic>;
      _items = (body['items'] as List).cast<Map<String, dynamic>>();
    } catch (error) {
      _error = error.toString();
    }
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _markRead(String id) async {
    final token = Supabase.instance.client.auth.currentSession?.accessToken;
    if (token == null) return;
    final base = widget.apiBase.replaceFirst(RegExp(r'/+$'), '');
    await http.post(
      Uri.parse('$base/api/v1/notifications/$id/read'),
      headers: {'Authorization': 'Bearer $token'},
    );
    await _load();
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Notifications'),
      actions: [IconButton(onPressed: _load, icon: const Icon(Icons.refresh))],
    ),
    body: _loading
        ? const Center(child: CircularProgressIndicator())
        : _error != null
        ? Center(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Text('Notifications indisponibles : $_error'),
            ),
          )
        : _items.isEmpty
        ? const Center(child: Text('Aucune notification.'))
        : ListView.builder(
            itemCount: _items.length,
            itemBuilder: (context, index) {
              final item = _items[index];
              final read = item['is_read'] == true;
              return ListTile(
                leading: Icon(
                  read
                      ? Icons.notifications_none
                      : Icons.notifications_active_outlined,
                ),
                title: Text(item['title'] as String? ?? 'Information'),
                subtitle: Text(
                  '${item['body'] ?? ''}\n${item['created_at'] ?? ''}',
                ),
                isThreeLine: true,
                onTap: read ? null : () => _markRead(item['id'] as String),
              );
            },
          ),
  );
}

class SalesPage extends StatelessWidget {
  const SalesPage({
    required this.onChanged,
    required this.workspaceId,
    required this.canCancel,
    super.key,
  });
  final Future<void> Function() onChanged;
  final String? workspaceId;
  final bool canCancel;
  @override
  Widget build(
    BuildContext context,
  ) => FutureBuilder<List<Map<String, Object?>>>(
    future: LocalStore.instance.sales(),
    builder: (context, snapshot) {
      final l10n = AppLocalizations.of(context)!;
      final rows = snapshot.data ?? [];
      return ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            l10n.recentSales,
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          if (rows.isEmpty)
            Padding(
              padding: const EdgeInsets.all(20),
              child: Text(l10n.noSales),
            ),
          ...rows.map((sale) {
            final cancelled = sale['cancelled_at'] != null;
            return Card(
              child: ListTile(
                leading: Icon(
                  cancelled
                      ? Icons.assignment_return_outlined
                      : Icons.point_of_sale,
                  color: cancelled ? Colors.grey : _growthGreen,
                ),
                title: Text(
                  '${_money(sale['total'] as int)}${cancelled ? ' · Annulée' : ''}',
                ),
                subtitle: Text(
                  '${DateTime.parse(sale['occurred_at'] as String).toLocal()} • ${cancelled ? 'Remboursement noté : ${_money(sale['refund_amount'] as int? ?? 0)}' : l10n.saleReceived(_money(sale['paid'] as int))}${cancelled ? '\nRetour enregistré le ${sale['cancelled_at']}' : ''}',
                ),
                trailing: cancelled
                    ? const Icon(Icons.check_circle_outline)
                    : canCancel && workspaceId != null
                    ? IconButton(
                        tooltip: 'Retour / annulation',
                        icon: const Icon(Icons.assignment_return),
                        onPressed: () => _cancelRecordedOperation(
                          context,
                          kind: 'sale',
                          id: sale['operation_id'] as String,
                          workspaceId: workspaceId!,
                          onChanged: onChanged,
                        ),
                      )
                    : Text(
                        (sale['total'] as int) == (sale['paid'] as int)
                            ? l10n.paid
                            : l10n.credit,
                      ),
              ),
            );
          }),
        ],
      );
    },
  );
}

class PurchasesPage extends StatelessWidget {
  const PurchasesPage({
    required this.workspaceId,
    required this.canCancel,
    required this.onChanged,
    super.key,
  });
  final String? workspaceId;
  final bool canCancel;
  final Future<void> Function() onChanged;
  @override
  Widget build(
    BuildContext context,
  ) => FutureBuilder<List<Map<String, Object?>>>(
    future: LocalStore.instance.purchases(),
    builder: (context, snapshot) {
      final l10n = AppLocalizations.of(context)!;
      if (snapshot.connectionState == ConnectionState.waiting) {
        return const Center(child: CircularProgressIndicator());
      }
      if (snapshot.hasError) {
        return Center(
          child: Text(l10n.purchasesUnavailable(snapshot.error.toString())),
        );
      }
      final rows = snapshot.data ?? [];
      return ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            l10n.purchaseHeading,
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          if (rows.isEmpty)
            Padding(
              padding: const EdgeInsets.all(20),
              child: Text(l10n.noPurchases),
            ),
          ...rows.map((purchase) {
            final total = purchase['total'] as int,
                paid = purchase['paid'] as int;
            final supplier = purchase['supplier'] as String?;
            final cancelled = purchase['cancelled_at'] != null;
            final supplierLabel = supplier?.isNotEmpty == true
                ? supplier!
                : l10n.supplierUnknown;
            return Card(
              child: ListTile(
                leading: Icon(
                  cancelled
                      ? Icons.assignment_return_outlined
                      : Icons.shopping_cart_outlined,
                  color: cancelled ? Colors.grey : _growthGreen,
                ),
                title: Text('${_money(total)}${cancelled ? ' · Annulé' : ''}'),
                subtitle: Text(
                  '$supplierLabel • ${cancelled ? 'Remboursement reçu : ${_money(purchase['refund_amount'] as int? ?? 0)}' : l10n.purchaseReceived(_money(paid))}${cancelled ? '\nRetour enregistré le ${purchase['cancelled_at']}' : ''}',
                ),
                trailing: cancelled
                    ? const Icon(Icons.check_circle_outline)
                    : canCancel && workspaceId != null
                    ? IconButton(
                        tooltip: 'Retour / annulation',
                        icon: const Icon(Icons.assignment_return),
                        onPressed: () => _cancelRecordedOperation(
                          context,
                          kind: 'purchase',
                          id: purchase['operation_id'] as String,
                          workspaceId: workspaceId!,
                          onChanged: onChanged,
                        ),
                      )
                    : Text(
                        total == paid
                            ? l10n.paid
                            : l10n.purchaseDebt(_money(total - paid)),
                      ),
              ),
            );
          }),
        ],
      );
    },
  );
}

class ExpensesPage extends StatefulWidget {
  const ExpensesPage({
    required this.onChanged,
    required this.canWrite,
    super.key,
  });
  final Future<void> Function() onChanged;
  final bool canWrite;
  @override
  State<ExpensesPage> createState() => _ExpensesPageState();
}

class _ExpensesPageState extends State<ExpensesPage> {
  Future<void> _add() async {
    final l10n = AppLocalizations.of(context)!;
    final label = TextEditingController(), amount = TextEditingController();
    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.newExpense),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: label,
              decoration: InputDecoration(labelText: l10n.expenseReason),
            ),
            TextField(
              controller: amount,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(labelText: l10n.amountFCFA),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            onPressed: () async {
              try {
                await LocalStore.instance.addExpense(
                  label: label.text,
                  category: 'autre',
                  amount: int.parse(amount.text),
                );
                if (!context.mounted) return;
                Navigator.pop(context);
                await widget.onChanged();
                if (!mounted) return;
                setState(() {});
              } catch (e) {
                if (!context.mounted) return;
                ScaffoldMessenger.of(
                  context,
                ).showSnackBar(SnackBar(content: Text(e.toString())));
              }
            },
            child: Text(l10n.save),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return Scaffold(
      floatingActionButton: widget.canWrite
          ? FloatingActionButton.extended(
              onPressed: _add,
              icon: const Icon(Icons.add),
              label: Text(l10n.addExpense),
            )
          : null,
      body: FutureBuilder<List<Map<String, Object?>>>(
        future: LocalStore.instance.db.query(
          'expenses',
          orderBy: 'occurred_at DESC',
          limit: 100,
        ),
        builder: (context, snapshot) {
          final rows = snapshot.data ?? [];
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Text(
                l10n.expenses,
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              if (rows.isEmpty) Text(l10n.noExpenses),
              ...rows.map(
                (x) => Card(
                  child: ListTile(
                    title: Text(x['label'] as String),
                    subtitle: Text(x['category'] as String),
                    trailing: Text(_money(x['amount'] as int)),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class ReportsPage extends StatefulWidget {
  const ReportsPage({this.summary, this.report, super.key});
  final Future<Map<String, int>>? summary;
  final Future<ReportPeriodData>? report;

  @override
  State<ReportsPage> createState() => _ReportsPageState();
}

class _ReportsPageState extends State<ReportsPage> {
  late DateTime _rangeStart;
  late DateTime _rangeEnd;
  late Future<ReportPeriodData> _reportData;
  String _periodLabel = 'today';
  bool _exporting = false;

  @override
  void initState() {
    super.initState();
    _loadReport();
  }

  DateTime _dateOnly(DateTime value) =>
      DateTime.utc(value.year, value.month, value.day);

  void _loadReport() {
    final today = _dateOnly(DateTime.now().toUtc());
    _rangeStart = today;
    _rangeEnd = today;
    _periodLabel = 'today';
    if (widget.report != null) {
      _reportData = widget.report!;
    } else if (widget.summary != null) {
      _reportData = widget.summary!.then(
        (summary) => ReportPeriodData(
          startDate: today,
          endDate: today,
          summary: summary,
          sales: const [],
          expenses: const [],
        ),
      );
    } else {
      _reportData = LocalStore.instance.periodReport(
        startDate: today,
        endDate: today,
      );
    }
  }

  @override
  void didUpdateWidget(covariant ReportsPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.summary != oldWidget.summary ||
        widget.report != oldWidget.report) {
      _loadReport();
    }
  }

  void _setPeriod(DateTime start, DateTime end, String label) {
    final startDate = _dateOnly(start);
    final endDate = _dateOnly(end);
    setState(() {
      _rangeStart = startDate;
      _rangeEnd = endDate;
      _periodLabel = label;
      _reportData = LocalStore.instance.periodReport(
        startDate: startDate,
        endDate: endDate,
      );
    });
  }

  void _usePreset(String preset) {
    final today = _dateOnly(DateTime.now().toUtc());
    switch (preset) {
      case 'week':
        _setPeriod(today.subtract(const Duration(days: 6)), today, 'week');
        break;
      case 'month':
        _setPeriod(DateTime.utc(today.year, today.month), today, 'month');
        break;
      default:
        _setPeriod(today, today, 'today');
    }
  }

  Future<void> _chooseCustomPeriod() async {
    final l10n = AppLocalizations.of(context)!;
    final today = DateTime.now();
    final range = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2000),
      lastDate: today,
      initialDateRange: DateTimeRange(
        start: DateTime(_rangeStart.year, _rangeStart.month, _rangeStart.day),
        end: DateTime(_rangeEnd.year, _rangeEnd.month, _rangeEnd.day),
      ),
      helpText: l10n.chooseReportPeriod,
      saveText: l10n.apply,
    );
    if (range == null || !mounted) return;
    final start = DateTime.utc(
      range.start.year,
      range.start.month,
      range.start.day,
    );
    final end = DateTime.utc(range.end.year, range.end.month, range.end.day);
    if (end.difference(start).inDays > 365) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(l10n.periodMax)));
      return;
    }
    _setPeriod(start, end, 'custom');
  }

  String _displayDate(DateTime value) =>
      '${value.day.toString().padLeft(2, '0')}/'
      '${value.month.toString().padLeft(2, '0')}/${value.year}';

  Future<void> _exportPdf(
    ReportPeriodData report, {
    required bool share,
  }) async {
    if (_exporting) return;
    final l10n = AppLocalizations.of(context)!;
    setState(() => _exporting = true);
    final messenger = ScaffoldMessenger.of(context);
    final filename = periodReportPdfFileName(report.startDate, report.endDate);
    try {
      final bytes = await buildPeriodReportPdf(report);
      if (share) {
        await Printing.sharePdf(bytes: bytes, filename: filename);
      } else {
        await Printing.layoutPdf(name: filename, onLayout: (_) async => bytes);
      }
      if (!mounted) return;
      messenger.showSnackBar(
        SnackBar(content: Text(share ? l10n.pdfShared : l10n.pdfPreview)),
      );
    } catch (_) {
      if (!mounted) return;
      messenger.showSnackBar(SnackBar(content: Text(l10n.pdfFailed)));
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final periodLabel = switch (_periodLabel) {
      'week' => l10n.weekPeriod,
      'month' => l10n.reportMonth,
      'custom' => l10n.reportCustom,
      _ => l10n.reportToday,
    };
    return FutureBuilder<ReportPeriodData>(
      future: _reportData,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError) {
          return ListView(
            padding: const EdgeInsets.all(20),
            children: [
              Text(
                l10n.reports,
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              const SizedBox(height: 12),
              Text(l10n.reportUnavailable),
              TextButton.icon(
                onPressed: () => setState(_loadReport),
                icon: const Icon(Icons.refresh),
                label: Text(l10n.retry),
              ),
            ],
          );
        }
        final report = snapshot.data!;
        final data = report.summary;
        return ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Text(
              l10n.reports,
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                ChoiceChip(
                  label: Text(l10n.reportToday),
                  selected: _periodLabel == 'today',
                  onSelected: (_) => _usePreset('day'),
                ),
                ChoiceChip(
                  label: Text(l10n.weekPeriod),
                  selected: _periodLabel == 'week',
                  onSelected: (_) => _usePreset('week'),
                ),
                ChoiceChip(
                  label: Text(l10n.reportMonth),
                  selected: _periodLabel == 'month',
                  onSelected: (_) => _usePreset('month'),
                ),
                OutlinedButton.icon(
                  onPressed: _chooseCustomPeriod,
                  icon: const Icon(Icons.date_range_outlined),
                  label: Text(l10n.reportCustom),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              l10n.reportDateRange(
                periodLabel,
                _displayDate(_rangeStart),
                _displayDate(_rangeEnd),
              ),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                FilledButton.icon(
                  onPressed: _exporting
                      ? null
                      : () => _exportPdf(report, share: true),
                  icon: const Icon(Icons.share_outlined),
                  label: Text(_exporting ? l10n.preparing : l10n.sharePDF),
                ),
                OutlinedButton.icon(
                  onPressed: _exporting
                      ? null
                      : () => _exportPdf(report, share: false),
                  icon: const Icon(Icons.print_outlined),
                  label: Text(l10n.printSavePDF),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(l10n.pdfOnly),
            const SizedBox(height: 8),
            _ReportLine(
              label: l10n.reportSales,
              value: _money(data['revenue'] ?? 0),
            ),
            _ReportLine(
              label: l10n.reportCashReceived,
              value: _money(data['cash_received'] ?? 0),
            ),
            _ReportLine(
              label: l10n.reportSoldCost,
              value: _money(
                (data['revenue'] ?? 0) - (data['gross_profit'] ?? 0),
              ),
            ),
            _ReportLine(
              label: l10n.reportGrossMargin,
              value: _money(data['gross_profit'] ?? 0),
            ),
            _ReportLine(
              label: l10n.reportExpenses,
              value: _money(data['expenses'] ?? 0),
            ),
            _ReportLine(
              label: l10n.reportProfit,
              value: _money(data['estimated_profit'] ?? 0),
            ),
            const SizedBox(height: 12),
            Text(l10n.reportDisclaimer),
          ],
        );
      },
    );
  }
}

class _ReportLine extends StatelessWidget {
  const _ReportLine({required this.label, required this.value});
  final String label, value;
  @override
  Widget build(BuildContext context) => Card(
    child: ListTile(
      title: Text(label),
      trailing: Text(
        value,
        style: TextStyle(
          fontWeight: FontWeight.bold,
          color: Theme.of(context).colorScheme.primary,
        ),
      ),
    ),
  );
}

class SubscriptionPage extends StatefulWidget {
  const SubscriptionPage({
    required this.demo,
    required this.workspaceId,
    super.key,
  });
  final bool demo;
  final String? workspaceId;
  @override
  State<SubscriptionPage> createState() => _SubscriptionPageState();
}

class _SubscriptionPageState extends State<SubscriptionPage> {
  Map<String, dynamic>? _subscription;
  List<dynamic> _plans = [];
  List<dynamic> _payments = [];
  bool _loading = false;
  String? _error;
  String _method = 'orange_money';
  String? _planCode;
  int _months = 1;
  final _reference = TextEditingController();

  @override
  void initState() {
    super.initState();
    if (!widget.demo) {
      _load();
    }
  }

  @override
  void dispose() {
    _reference.dispose();
    super.dispose();
  }

  Future<Map<String, dynamic>> _get(String path) async {
    if (_apiBase.isEmpty) {
      throw StateError('Le backend n’est pas configuré (API_BASE_URL).');
    }
    final token = Supabase.instance.client.auth.currentSession?.accessToken;
    if (token == null) throw StateError('Session utilisateur absente.');
    final response = await http.get(
      Uri.parse('$_apiBase/api/v1/$path'),
      headers: {
        'Authorization': 'Bearer $token',
        if (widget.workspaceId != null) 'X-Workspace-ID': widget.workspaceId!,
      },
    );
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw StateError('Backend (${response.statusCode}) : ${response.body}');
    }
    return jsonDecode(response.body) as Map<String, dynamic>;
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final results = await Future.wait([
        _get('subscription/me'),
        _get('subscription/plans'),
        _getList('subscription/payments/me'),
      ]);
      if (!mounted) return;
      setState(() {
        _subscription = results[0] as Map<String, dynamic>;
        _plans =
            (results[1] as Map<String, dynamic>)['plans'] as List<dynamic>? ??
            [];
        _payments = results[2] as List<dynamic>;
        if (_planCode == null) {
          final initialPlan = _plans
              .cast<Map<String, dynamic>>()
              .where((p) => p['code'] != 'discovery')
              .firstOrNull;
          _planCode = initialPlan?['code'] as String?;
          final periodMonths =
              (initialPlan?['period_months'] as num?)?.toInt() ?? 1;
          _months = periodMonths == 12 ? 12 : 1;
        }
      });
    } catch (error) {
      if (mounted) setState(() => _error = error.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<List<dynamic>> _getList(String path) async {
    if (_apiBase.isEmpty) {
      throw StateError('Le backend n’est pas configuré (API_BASE_URL).');
    }
    final token = Supabase.instance.client.auth.currentSession?.accessToken;
    if (token == null) throw StateError('Session utilisateur absente.');
    final response = await http.get(
      Uri.parse('$_apiBase/api/v1/$path'),
      headers: {
        'Authorization': 'Bearer $token',
        if (widget.workspaceId != null) 'X-Workspace-ID': widget.workspaceId!,
      },
    );
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw StateError('Backend (${response.statusCode}) : ${response.body}');
    }
    return jsonDecode(response.body) as List<dynamic>;
  }

  Future<void> _submitPaymentRequest() async {
    final l10n = AppLocalizations.of(context)!;
    final plan = _plans
        .cast<Map<String, dynamic>>()
        .where((p) => p['code'] == _planCode)
        .firstOrNull;
    if (plan == null || _reference.text.trim().length < 4) {
      setState(() => _error = l10n.selectPlanReference);
      return;
    }
    final amount = subscriptionAmount(plan, _months);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.paymentConfirmTitle),
        content: Text(
          l10n.manualPaymentConfirmation(
            _money(amount),
            _localizedPlanLabel(l10n, plan),
            '$_months',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(l10n.confirm),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final token = Supabase.instance.client.auth.currentSession?.accessToken;
      if (_apiBase.isEmpty || token == null) {
        throw StateError('Backend ou session utilisateur indisponible.');
      }
      final response = await http.post(
        Uri.parse('$_apiBase/api/v1/subscription/payment-requests'),
        headers: {
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
          if (widget.workspaceId != null) 'X-Workspace-ID': widget.workspaceId!,
        },
        body: jsonEncode({
          'plan_code': _planCode,
          'months': _months,
          'amount': amount,
          'payment_method': _method,
          'reference': _reference.text.trim(),
        }),
      );
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw StateError('Backend (${response.statusCode}) : ${response.body}');
      }
      _reference.clear();
      await _load();
    } catch (error) {
      if (mounted) setState(() => _error = error.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _startPayDunyaCheckout() async {
    final l10n = AppLocalizations.of(context)!;
    final plan = _plans
        .cast<Map<String, dynamic>>()
        .where((p) => p['code'] == _planCode)
        .firstOrNull;
    if (plan == null) {
      setState(() => _error = l10n.selectPlan);
      return;
    }
    final amount = subscriptionAmount(plan, _months);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.sandboxConfirmTitle),
        content: Text(
          l10n.sandboxConfirmation(
            _money(amount),
            _localizedPlanLabel(l10n, plan),
            '$_months',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(l10n.continueAction),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final token = Supabase.instance.client.auth.currentSession?.accessToken;
      if (_apiBase.isEmpty || token == null) {
        throw StateError('Backend ou session utilisateur indisponible.');
      }
      final response = await http.post(
        Uri.parse('$_apiBase/api/v1/subscription/payment-intents'),
        headers: {
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
          if (widget.workspaceId != null) 'X-Workspace-ID': widget.workspaceId!,
        },
        body: jsonEncode({'plan_code': _planCode, 'months': _months}),
      );
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw StateError('Backend (${response.statusCode}) : ${response.body}');
      }
      final result = jsonDecode(response.body) as Map<String, dynamic>;
      final checkoutUrl = Uri.tryParse(result['checkout_url'] as String? ?? '');
      if (checkoutUrl == null ||
          checkoutUrl.scheme != 'https' ||
          checkoutUrl.host != 'app.paydunya.com') {
        throw StateError(
          'Le backend n’a pas renvoyé une URL PayDunya autorisée.',
        );
      }
      if (!await launchUrl(checkoutUrl, mode: LaunchMode.externalApplication)) {
        throw StateError(
          'Impossible d’ouvrir le paiement PayDunya sur cet appareil.',
        );
      }
      await _load();
    } catch (error) {
      if (mounted) setState(() => _error = error.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _verifyPayDunyaPayment(String reference) async {
    final l10n = AppLocalizations.of(context)!;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final token = Supabase.instance.client.auth.currentSession?.accessToken;
      if (_apiBase.isEmpty || token == null) {
        throw StateError('Backend ou session utilisateur indisponible.');
      }
      final response = await http.post(
        Uri.parse(
          '$_apiBase/api/v1/subscription/payments/${Uri.encodeComponent(reference)}/verify',
        ),
        headers: {
          'Authorization': 'Bearer $token',
          if (widget.workspaceId != null) 'X-Workspace-ID': widget.workspaceId!,
        },
      );
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw StateError('Backend (${response.statusCode}) : ${response.body}');
      }
      final result = jsonDecode(response.body) as Map<String, dynamic>;
      if (result['status'] == 'completed' || result['processed'] == true) {
        await _load();
      } else if (mounted) {
        setState(
          () => _error = l10n.paymentCheckStatus(
            _localizedPaymentStatus(l10n, result['status']?.toString()),
          ),
        );
      }
    } catch (error) {
      if (mounted) setState(() => _error = error.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    if (widget.demo) {
      return const DemoSubscriptionCatalogPage();
    }
    final current = _subscription;
    final currentPlan = current?['plan'] as Map<String, dynamic>?;
    final quota = (current?['quota_usage'] as Map<String, dynamic>?) ?? {};
    final features = (current?['feature_access'] as List<dynamic>?) ?? [];
    final selectedPlan = _plans
        .cast<Map<String, dynamic>>()
        .where((p) => p['code'] == _planCode)
        .firstOrNull;
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  l10n.subscription,
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
              ),
              IconButton(
                onPressed: _loading ? null : _load,
                tooltip: l10n.refresh,
                icon: const Icon(Icons.refresh),
              ),
            ],
          ),
          if (_loading) const LinearProgressIndicator(),
          if (_error != null)
            Card(
              color: Theme.of(context).colorScheme.errorContainer,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Text(
                  _error!,
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.onErrorContainer,
                  ),
                ),
              ),
            ),
          if (current == null && _error != null) Text(l10n.plansNotLoaded),
          if (current != null && currentPlan != null) ...[
            Card(
              child: ListTile(
                leading: Icon(
                  Icons.card_membership,
                  color: Theme.of(context).colorScheme.primary,
                ),
                title: Text(
                  '${_localizedPlanLabel(l10n, currentPlan)} · ${_money((currentPlan['monthly_price'] as num).toInt())}/${_localizedPeriodUnit(l10n, currentPlan)}',
                ),
                subtitle: Text(
                  '${l10n.subscriptionStatus(_localizedSubscriptionStatus(l10n, current['status']?.toString()))}\n${l10n.expiresAt(current['expires_at']?.toString() ?? l10n.noExpiration)} · ${l10n.gracePeriod('${current['grace_days']}')}',
                ),
                isThreeLine: true,
              ),
            ),
            Text(l10n.quotaUsed, style: Theme.of(context).textTheme.titleLarge),
            ...quota.entries.map((entry) {
              final value = entry.value as Map<String, dynamic>;
              return Card(
                child: ListTile(
                  title: Text(_quotaLabel(l10n, entry.key)),
                  trailing: Text(
                    value['used'] == null
                        ? l10n.quotaTrackingUnavailable
                        : (value['limit'] == 0
                              ? '${value['used']} · ${l10n.quotaUnlimited}'
                              : '${value['used']} / ${value['limit']}'),
                  ),
                  subtitle: Text(
                    value['remaining'] == null
                        ? _localizedQuotaStatus(
                            l10n,
                            value['status']?.toString(),
                          )
                        : l10n.quotaRemaining('${value['remaining']}'),
                  ),
                ),
              );
            }),
            Text(
              l10n.featureTitle,
              style: Theme.of(context).textTheme.titleLarge,
            ),
            ...features.map((raw) {
              final item = raw as Map<String, dynamic>;
              final entitled = item['plan_entitled'] == true;
              final technicalStatus =
                  item['technical_status']?.toString() ?? '';
              final available = entitled && technicalStatus == 'available';
              final featureStatus = _localizedFeatureStatus(
                l10n,
                entitled: entitled,
                technicalStatus: technicalStatus,
              );
              return ListTile(
                dense: true,
                leading: Icon(
                  available ? Icons.check_circle : Icons.info_outline,
                  color: available
                      ? _growthGreen
                      : Theme.of(context).colorScheme.onSurfaceVariant,
                ),
                title: Text(item['description'] as String),
                subtitle: Text('$featureStatus · ${item['status_message']}'),
              );
            }),
          ],
          const Divider(height: 32),
          Text(
            l10n.paymentSecureTitle,
            style: Theme.of(context).textTheme.titleLarge,
          ),
          Text(l10n.paymentSandboxNotice),
          FilledButton.icon(
            onPressed: _loading ? null : _startPayDunyaCheckout,
            icon: const Icon(Icons.open_in_new),
            label: Text(l10n.paySandbox),
          ),
          const Divider(height: 32),
          Text(
            l10n.requestPaidPlan,
            style: Theme.of(context).textTheme.titleLarge,
          ),
          Text(l10n.manualPaymentInstruction),
          if (_plans.isNotEmpty)
            DropdownButtonFormField<String>(
              initialValue: _planCode,
              decoration: InputDecoration(labelText: l10n.plan),
              items: _plans
                  .cast<Map<String, dynamic>>()
                  .where((p) => p['code'] != 'discovery' && p['active'] == true)
                  .map(
                    (p) => DropdownMenuItem(
                      value: p['code'] as String,
                      child: Text(
                        '${_localizedPlanLabel(l10n, p)} · ${_money((p['monthly_price'] as num).toInt())}/${_localizedPeriodUnit(l10n, p)}',
                      ),
                    ),
                  )
                  .toList(),
              onChanged: (value) => setState(() {
                _planCode = value;
                final plan = _plans
                    .cast<Map<String, dynamic>>()
                    .where((p) => p['code'] == value)
                    .firstOrNull;
                final periodMonths =
                    (plan?['period_months'] as num?)?.toInt() ?? 1;
                _months = periodMonths == 12 ? 12 : 1;
              }),
            ),
          DropdownButtonFormField<int>(
            key: ValueKey('subscription-billing-$_planCode'),
            initialValue: _months,
            decoration: InputDecoration(labelText: l10n.billingPeriod),
            items: subscriptionBillingOptions(selectedPlan ?? {})
                .map(
                  (months) => DropdownMenuItem(
                    value: months,
                    child: Text(
                      _localizedBillingOption(l10n, selectedPlan ?? {}, months),
                    ),
                  ),
                )
                .toList(),
            onChanged: (value) => setState(() => _months = value ?? 1),
          ),
          if (selectedPlan != null && _months == 12)
            Text(l10n.annualDiscountInfo),
          DropdownButtonFormField<String>(
            initialValue: _method,
            decoration: InputDecoration(labelText: l10n.paymentMethodLabel),
            items:
                const {
                      'orange_money': 'Orange Money',
                      'moov_money': 'Moov Money',
                      'telecel_money': 'Telecel Money',
                      'wave': 'Wave',
                    }.entries
                    .map(
                      (e) =>
                          DropdownMenuItem(value: e.key, child: Text(e.value)),
                    )
                    .toList(),
            onChanged: (value) => setState(() => _method = value ?? _method),
          ),
          TextFormField(
            controller: _reference,
            decoration: InputDecoration(labelText: l10n.transactionReference),
            maxLength: 120,
          ),
          if (selectedPlan != null)
            Text(
              l10n.amountToDeclare(
                _money(subscriptionAmount(selectedPlan, _months)),
              ),
            ),
          FilledButton.icon(
            onPressed: _loading ? null : _submitPaymentRequest,
            icon: const Icon(Icons.receipt_long),
            label: Text(l10n.declarePayment),
          ),
          Text(
            l10n.paymentHistory,
            style: Theme.of(context).textTheme.titleLarge,
          ),
          if (_payments.isEmpty) Text(l10n.noPaymentRequests),
          ..._payments.map((raw) {
            final payment = raw as Map<String, dynamic>;
            return Card(
              child: ListTile(
                title: Text(
                  '${_localizedPlanCode(l10n, payment['plan_code']?.toString() ?? '')} · ${_money((payment['amount'] as num).toInt())}',
                ),
                subtitle: Text(
                  '${_localizedPaymentMethod(payment['payment_method']?.toString() ?? '')} · ${payment['reference']} · ${payment['created_at']}',
                ),
                trailing:
                    payment['payment_method'] == 'paydunya' &&
                        payment['status'] == 'pending'
                    ? TextButton(
                        onPressed: _loading
                            ? null
                            : () => _verifyPayDunyaPayment(
                                payment['reference'] as String,
                              ),
                        child: Text(l10n.verifyPayment),
                      )
                    : Text(
                        _localizedPaymentStatus(
                          l10n,
                          payment['status']?.toString(),
                        ),
                      ),
              ),
            );
          }),
        ],
      ),
    );
  }

  String _quotaLabel(AppLocalizations l10n, String key) => switch (key) {
    'products' => l10n.quotaProducts,
    'operations_month' => l10n.quotaOperations,
    'open_credits' => l10n.quotaOpenCredits,
    'history_days' => l10n.quotaHistory,
    _ => key,
  };

  String _localizedPlanLabel(
    AppLocalizations l10n,
    Map<String, dynamic> plan,
  ) => _localizedPlanCode(
    l10n,
    plan['code']?.toString() ?? '',
    fallback: plan['label']?.toString(),
  );

  String _localizedPlanCode(
    AppLocalizations l10n,
    String code, {
    String? fallback,
  }) => switch (code) {
    'discovery' => l10n.planDiscovery,
    'basic' => l10n.planBasic,
    'standard' => l10n.planStandard,
    'complete' => l10n.planComplete,
    _ => fallback?.isNotEmpty == true ? fallback! : code,
  };

  String _localizedPeriodUnit(
    AppLocalizations l10n,
    Map<String, dynamic> plan,
  ) => (plan['period_months'] as num?)?.toInt() == 12
      ? l10n.yearUnit
      : l10n.monthUnit;

  String _localizedBillingOption(
    AppLocalizations l10n,
    Map<String, dynamic> plan,
    int months,
  ) {
    if (months != 12) return l10n.monthlyOne;
    return l10n.annualTenMonths;
  }

  String _localizedSubscriptionStatus(AppLocalizations l10n, String? status) =>
      switch (status) {
        'active' => l10n.statusActive,
        'pending' || 'pending_payment' => l10n.statusPending,
        'expired' || 'canceled' => l10n.statusExpired,
        _ => status ?? '—',
      };

  String _localizedQuotaStatus(AppLocalizations l10n, String? status) =>
      switch (status) {
        'unlimited' => l10n.quotaUnlimited,
        'available' => l10n.quotaAvailable,
        'limit_reached' => l10n.quotaLimitReached,
        'applied_to_sync_history' => l10n.quotaAppliedHistory,
        _ => status ?? '—',
      };

  String _localizedFeatureStatus(
    AppLocalizations l10n, {
    required bool entitled,
    required String technicalStatus,
  }) {
    if (!entitled) return l10n.featureNotIncluded;
    return switch (technicalStatus) {
      'available' => l10n.featureIncluded,
      'partial' => l10n.featurePartially,
      _ => l10n.featurePlannedUnavailable,
    };
  }

  String _localizedPaymentStatus(AppLocalizations l10n, String? status) =>
      switch (status) {
        'pending' => l10n.statusPending,
        'completed' => l10n.paymentCompleted,
        'failed' => l10n.paymentFailed,
        'canceled' || 'cancelled' => l10n.paymentCanceled,
        _ => status ?? '—',
      };

  String _localizedPaymentMethod(String method) => switch (method) {
    'orange_money' => 'Orange Money',
    'moov_money' => 'Moov Money',
    'telecel_money' => 'Telecel Money',
    'paydunya' => 'PayDunya',
    'wave' => 'Wave',
    _ => method,
  };
}

String _money(int value) =>
    '${value.toString().replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => ' ')} FCFA';
