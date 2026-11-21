import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

class AccountSecurityException implements Exception {
  const AccountSecurityException(this.message);

  final String message;
}

class AccountSecurityUnavailableException extends AccountSecurityException {
  const AccountSecurityUnavailableException(super.message);
}

class AccountSecurityApi {
  AccountSecurityApi({http.Client? client}) : _client = client ?? http.Client();

  final http.Client _client;

  Uri _uri(String apiBaseUrl, String path) {
    final base = apiBaseUrl.trim().replaceFirst(RegExp(r'/+$'), '');
    return Uri.parse('$base/api/v1$path');
  }

  Future<bool> mustChangeTemporaryPassword({
    required String apiBaseUrl,
    required String accessToken,
  }) async {
    try {
      final response = await _client
          .get(
            _uri(apiBaseUrl, '/me'),
            headers: {'Authorization': 'Bearer $accessToken'},
          )
          .timeout(const Duration(seconds: 5));
      if (response.statusCode != 200) {
        if (response.statusCode == 408 ||
            response.statusCode == 429 ||
            response.statusCode >= 500) {
          throw const AccountSecurityUnavailableException(
            'Le service du compte est temporairement indisponible.',
          );
        }
        throw const AccountSecurityException(
          'Impossible de vérifier la sécurité du compte. Réessayez.',
        );
      }
      final body = jsonDecode(response.body);
      if (body is! Map<String, dynamic> || body['must_change_pin'] is! bool) {
        throw const AccountSecurityException(
          'La réponse du compte est invalide. Réessayez.',
        );
      }
      return body['must_change_pin'] as bool;
    } on AccountSecurityException {
      rethrow;
    } on SocketException {
      throw const AccountSecurityUnavailableException(
        'Le réseau est indisponible. Réessayez lorsque la connexion revient.',
      );
    } on TimeoutException {
      throw const AccountSecurityUnavailableException(
        'Le service du compte ne répond pas. Réessayez lorsque la connexion revient.',
      );
    } on http.ClientException {
      throw const AccountSecurityUnavailableException(
        'Impossible de joindre le service du compte. Vérifiez la connexion et réessayez.',
      );
    } catch (_) {
      throw const AccountSecurityException(
        'La réponse du service du compte est invalide. Réessayez.',
      );
    }
  }

  Future<void> changeTemporaryPassword({
    required String apiBaseUrl,
    required String accessToken,
    required String newPassword,
  }) async {
    try {
      final response = await _client
          .post(
            _uri(apiBaseUrl, '/me/change-password'),
            headers: {
              'Authorization': 'Bearer $accessToken',
              'Content-Type': 'application/json',
            },
            body: jsonEncode({'new_password': newPassword}),
          )
          .timeout(const Duration(seconds: 15));
      if (response.statusCode != 200) {
        throw const AccountSecurityException(
          'Le mot de passe n’a pas pu être modifié. Réessayez.',
        );
      }
    } on AccountSecurityException {
      rethrow;
    } catch (_) {
      throw const AccountSecurityException(
        'Le service du compte est indisponible. Réessayez.',
      );
    }
  }

  void close() => _client.close();
}

class TemporaryPasswordChangePage extends StatefulWidget {
  const TemporaryPasswordChangePage({
    required this.api,
    required this.apiBaseUrl,
    required this.accessToken,
    required this.onComplete,
    super.key,
  });

  final AccountSecurityApi api;
  final String apiBaseUrl;
  final String accessToken;
  final Future<void> Function() onComplete;

  @override
  State<TemporaryPasswordChangePage> createState() =>
      _TemporaryPasswordChangePageState();
}

class _TemporaryPasswordChangePageState
    extends State<TemporaryPasswordChangePage> {
  final _password = TextEditingController();
  final _confirmation = TextEditingController();
  bool _busy = false;
  bool _completed = false;
  String? _error;

  @override
  void dispose() {
    _password.dispose();
    _confirmation.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_password.text.length < 8 || _password.text.length > 128) {
      setState(
        () => _error = 'Choisissez un mot de passe de 8 à 128 caractères.',
      );
      return;
    }
    if (_password.text != _confirmation.text) {
      setState(() => _error = 'Les mots de passe ne correspondent pas.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.api.changeTemporaryPassword(
        apiBaseUrl: widget.apiBaseUrl,
        accessToken: widget.accessToken,
        newPassword: _password.text,
      );
      if (mounted) setState(() => _completed = true);
    } on AccountSecurityException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Sécuriser mon compte')),
    body: SafeArea(
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 460),
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Icon(
                      _completed
                          ? Icons.check_circle_outline
                          : Icons.lock_reset,
                      size: 48,
                      color: Theme.of(context).colorScheme.primary,
                    ),
                    const SizedBox(height: 16),
                    Text(
                      _completed
                          ? 'Mot de passe modifié'
                          : 'Remplacez votre mot de passe temporaire',
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      _completed
                          ? 'Reconnectez-vous avec votre nouveau mot de passe.'
                          : 'Pour protéger votre compte, choisissez un nouveau mot de passe d’au moins 8 caractères.',
                      textAlign: TextAlign.center,
                    ),
                    if (!_completed) ...[
                      const SizedBox(height: 24),
                      TextField(
                        controller: _password,
                        obscureText: true,
                        autofillHints: const [AutofillHints.newPassword],
                        decoration: const InputDecoration(
                          labelText: 'Nouveau mot de passe',
                          border: OutlineInputBorder(),
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: _confirmation,
                        obscureText: true,
                        autofillHints: const [AutofillHints.newPassword],
                        onSubmitted: (_) => _busy ? null : _save(),
                        decoration: const InputDecoration(
                          labelText: 'Confirmer le mot de passe',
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
                        onPressed: _busy ? null : _save,
                        child: Text(
                          _busy
                              ? 'Mise à jour…'
                              : 'Mettre à jour le mot de passe',
                        ),
                      ),
                    ] else ...[
                      const SizedBox(height: 24),
                      FilledButton(
                        onPressed: widget.onComplete,
                        child: const Text('Retour à la connexion'),
                      ),
                    ],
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

class AccountStatusPage extends StatelessWidget {
  const AccountStatusPage({required this.onRetry, super.key});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Scaffold(
    body: Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.cloud_off_outlined, size: 48),
              const SizedBox(height: 16),
              const Text(
                'Vérification du compte indisponible',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 12),
              const Text(
                'CIME ne peut pas confirmer que votre compte est sécurisé. Vérifiez votre connexion puis réessayez.',
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 18),
              FilledButton.icon(
                onPressed: onRetry,
                icon: const Icon(Icons.refresh),
                label: const Text('Réessayer'),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
