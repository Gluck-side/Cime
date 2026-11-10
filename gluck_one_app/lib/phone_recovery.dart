import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class PhoneRecoveryException implements Exception {
  const PhoneRecoveryException(this.message);

  final String message;
}

abstract interface class PhoneRecoveryGateway {
  Future<void> requestPhoneChange(String phone);
  Future<bool> verifyPhoneChange(String phone, String token);
  Future<void> requestWhatsAppOtp(String phone);
  Future<bool> verifyWhatsAppOtp(String phone, String token);
}

class SupabasePhoneRecoveryGateway implements PhoneRecoveryGateway {
  SupabasePhoneRecoveryGateway(this.client);

  final SupabaseClient client;

  @override
  Future<void> requestPhoneChange(String phone) async {
    await client.auth.updateUser(UserAttributes(phone: phone));
  }

  @override
  Future<bool> verifyPhoneChange(String phone, String token) async {
    final response = await client.auth.verifyOTP(
      phone: phone,
      token: token,
      type: OtpType.phoneChange,
    );
    return response.user?.phone == phone;
  }

  @override
  Future<void> requestWhatsAppOtp(String phone) {
    return client.auth.signInWithOtp(
      phone: phone,
      channel: OtpChannel.whatsapp,
      shouldCreateUser: false,
    );
  }

  @override
  Future<bool> verifyWhatsAppOtp(String phone, String token) async {
    // Supabase verifies phone OTPs as `sms`, including the WhatsApp channel.
    final response = await client.auth.verifyOTP(
      phone: phone,
      token: token,
      type: OtpType.sms,
    );
    return response.session?.user.phone == phone;
  }
}

class PhoneRecoveryService {
  const PhoneRecoveryService(this.gateway);

  factory PhoneRecoveryService.supabase() => PhoneRecoveryService(
    SupabasePhoneRecoveryGateway(Supabase.instance.client),
  );

  final PhoneRecoveryGateway gateway;

  static String normalizePhone(String input) {
    final trimmed = input.trim();
    if (trimmed.isEmpty) {
      throw const FormatException('Saisissez un numéro de téléphone.');
    }
    var digits = trimmed.replaceAll(RegExp(r'\D'), '');
    if (trimmed.startsWith('00') && digits.startsWith('00')) {
      digits = digits.substring(2);
    } else if (!trimmed.startsWith('+') &&
        digits.length == 9 &&
        digits.startsWith('0')) {
      digits = '226${digits.substring(1)}';
    } else if (!trimmed.startsWith('+') && digits.length == 8) {
      digits = '226$digits';
    }
    if (!RegExp(r'^[1-9]\d{7,14}$').hasMatch(digits)) {
      throw const FormatException(
        'Entrez un numéro international valide, par exemple +226 70 00 00 00.',
      );
    }
    return '+$digits';
  }

  static String normalizeOtp(String input) {
    final token = input.trim();
    if (!RegExp(r'^\d{4,8}$').hasMatch(token)) {
      throw const FormatException('Entrez le code reçu.');
    }
    return token;
  }

  Future<String> requestPhoneLink(String input) async {
    final phone = normalizePhone(input);
    try {
      await gateway.requestPhoneChange(phone);
      return phone;
    } catch (_) {
      throw const PhoneRecoveryException(
        'Impossible d’envoyer le SMS de vérification. Vérifiez le numéro et réessayez.',
      );
    }
  }

  Future<void> verifyPhoneLink(String phoneInput, String tokenInput) async {
    final phone = normalizePhone(phoneInput);
    final token = normalizeOtp(tokenInput);
    try {
      if (!await gateway.verifyPhoneChange(phone, token)) {
        throw const PhoneRecoveryException(
          'Code invalide ou expiré. Demandez un nouveau code.',
        );
      }
    } on PhoneRecoveryException {
      rethrow;
    } catch (_) {
      throw const PhoneRecoveryException(
        'Code invalide ou expiré. Demandez un nouveau code.',
      );
    }
  }

  Future<String> requestWhatsAppRecovery(String input) async {
    final phone = normalizePhone(input);
    try {
      await gateway.requestWhatsAppOtp(phone);
      return phone;
    } catch (_) {
      throw const PhoneRecoveryException(
        'Impossible de demander un code pour le moment. Vérifiez le numéro et réessayez plus tard.',
      );
    }
  }

  Future<void> verifyWhatsAppRecovery(
    String phoneInput,
    String tokenInput,
  ) async {
    final phone = normalizePhone(phoneInput);
    final token = normalizeOtp(tokenInput);
    try {
      if (!await gateway.verifyWhatsAppOtp(phone, token)) {
        throw const PhoneRecoveryException(
          'Code invalide ou expiré. Demandez un nouveau code.',
        );
      }
    } on PhoneRecoveryException {
      rethrow;
    } catch (_) {
      throw const PhoneRecoveryException(
        'Code invalide ou expiré. Demandez un nouveau code.',
      );
    }
  }
}

class PhoneLinkPage extends StatefulWidget {
  const PhoneLinkPage({required this.service, this.initialPhone, super.key});

  final PhoneRecoveryService service;
  final String? initialPhone;

  @override
  State<PhoneLinkPage> createState() => _PhoneLinkPageState();
}

class _PhoneLinkPageState extends State<PhoneLinkPage> {
  late final TextEditingController _phone = TextEditingController(
    text: widget.initialPhone ?? '',
  );
  final _token = TextEditingController();
  String? _normalizedPhone;
  String? _error;
  bool _codeSent = false;
  bool _busy = false;

  @override
  void dispose() {
    _phone.dispose();
    _token.dispose();
    super.dispose();
  }

  Future<void> _sendCode() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final phone = await widget.service.requestPhoneLink(_phone.text);
      if (!mounted) return;
      setState(() {
        _normalizedPhone = phone;
        _phone.text = phone;
        _codeSent = true;
      });
    } on FormatException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } on PhoneRecoveryException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _verifyCode() async {
    final phone = _normalizedPhone;
    if (phone == null) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.service.verifyPhoneLink(phone, _token.text);
      if (mounted) Navigator.of(context).pop(true);
    } on FormatException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } on PhoneRecoveryException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Téléphone de récupération')),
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
                    const Icon(Icons.phone_android, size: 42),
                    const SizedBox(height: 14),
                    Text(
                      _codeSent
                          ? 'Vérifiez votre numéro'
                          : 'Ajouter un numéro WhatsApp',
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    const SizedBox(height: 10),
                    Text(
                      _codeSent
                          ? 'Saisissez le code envoyé par SMS au numéro ${_normalizedPhone ?? ''}. Après vérification, ce numéro pourra recevoir les codes de récupération sur WhatsApp.'
                          : 'Un SMS vérifie que vous contrôlez ce numéro. Ensuite, vous pourrez l’utiliser pour récupérer votre compte par WhatsApp.',
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 20),
                    if (!_codeSent)
                      TextField(
                        controller: _phone,
                        keyboardType: TextInputType.phone,
                        autofillHints: const [AutofillHints.telephoneNumber],
                        decoration: const InputDecoration(
                          labelText: 'Numéro international',
                          hintText: '+226 70 00 00 00',
                          border: OutlineInputBorder(),
                        ),
                      )
                    else
                      TextField(
                        controller: _token,
                        keyboardType: TextInputType.number,
                        autofillHints: const [AutofillHints.oneTimeCode],
                        decoration: const InputDecoration(
                          labelText: 'Code reçu par SMS',
                          border: OutlineInputBorder(),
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
                      onPressed: _busy
                          ? null
                          : _codeSent
                          ? _verifyCode
                          : _sendCode,
                      child: Text(
                        _busy
                            ? 'Vérification…'
                            : _codeSent
                            ? 'Vérifier le numéro'
                            : 'Envoyer le SMS de vérification',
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

class WhatsAppPasswordRecoveryPage extends StatefulWidget {
  const WhatsAppPasswordRecoveryPage({
    required this.service,
    required this.onPendingChanged,
    required this.onRecoveryAuthenticated,
    super.key,
  });

  final PhoneRecoveryService service;
  final ValueChanged<bool> onPendingChanged;
  final VoidCallback onRecoveryAuthenticated;

  @override
  State<WhatsAppPasswordRecoveryPage> createState() =>
      _WhatsAppPasswordRecoveryPageState();
}

class _WhatsAppPasswordRecoveryPageState
    extends State<WhatsAppPasswordRecoveryPage> {
  final _phone = TextEditingController();
  final _token = TextEditingController();
  String? _normalizedPhone;
  String? _error;
  bool _codeSent = false;
  bool _pending = false;
  bool _verified = false;
  bool _busy = false;

  @override
  void dispose() {
    if (_pending && !_verified) widget.onPendingChanged(false);
    _phone.dispose();
    _token.dispose();
    super.dispose();
  }

  Future<void> _sendCode() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final phone = await widget.service.requestWhatsAppRecovery(_phone.text);
      if (!mounted) return;
      _normalizedPhone = phone;
      _phone.text = phone;
      _pending = true;
      widget.onPendingChanged(true);
      setState(() => _codeSent = true);
    } on FormatException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } on PhoneRecoveryException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _verifyCode() async {
    final phone = _normalizedPhone;
    if (phone == null) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.service.verifyWhatsAppRecovery(phone, _token.text);
      if (!mounted) return;
      _verified = true;
      widget.onRecoveryAuthenticated();
      Navigator.of(context).pop();
    } on FormatException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } on PhoneRecoveryException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Récupération WhatsApp')),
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
                      _codeSent
                          ? 'Saisissez le code WhatsApp'
                          : 'Récupérer mon compte',
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    const SizedBox(height: 10),
                    Text(
                      _codeSent
                          ? 'Si ce numéro est associé à un compte, le code a été envoyé sur WhatsApp.'
                          : 'Le numéro doit déjà être vérifié dans votre compte GLUCK ONE.',
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 20),
                    if (!_codeSent)
                      TextField(
                        controller: _phone,
                        keyboardType: TextInputType.phone,
                        autofillHints: const [AutofillHints.telephoneNumber],
                        decoration: const InputDecoration(
                          labelText: 'Numéro WhatsApp vérifié',
                          hintText: '+226 70 00 00 00',
                          border: OutlineInputBorder(),
                        ),
                      )
                    else
                      TextField(
                        controller: _token,
                        keyboardType: TextInputType.number,
                        autofillHints: const [AutofillHints.oneTimeCode],
                        decoration: const InputDecoration(
                          labelText: 'Code reçu',
                          border: OutlineInputBorder(),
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
                      onPressed: _busy
                          ? null
                          : _codeSent
                          ? _verifyCode
                          : _sendCode,
                      child: Text(
                        _busy
                            ? 'Vérification…'
                            : _codeSent
                            ? 'Vérifier le code et continuer'
                            : 'Recevoir un code WhatsApp',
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
