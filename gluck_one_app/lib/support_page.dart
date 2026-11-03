import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:url_launcher/url_launcher.dart';

import 'support_message.dart';

class AssistanceSupportPage extends StatefulWidget {
  const AssistanceSupportPage(
      {required this.apiBase, required this.workspaceName, super.key});

  final String apiBase;
  final String workspaceName;

  @override
  State<AssistanceSupportPage> createState() => _AssistanceSupportPageState();
}

class _AssistanceSupportPageState extends State<AssistanceSupportPage> {
  static const _topics = [
    'Problème technique',
    'Aide sur les fonctionnalités',
    'Question sur mon abonnement',
    'Autre demande',
  ];

  final _workspaceController = TextEditingController();
  final _messageController = TextEditingController();
  String _topic = _topics.first;
  String? _phoneNumber;
  String? _error;
  bool _loading = true;
  bool _opening = false;

  @override
  void initState() {
    super.initState();
    _workspaceController.text = widget.workspaceName;
    _loadContact();
  }

  @override
  void dispose() {
    _workspaceController.dispose();
    _messageController.dispose();
    super.dispose();
  }

  Future<void> _loadContact() async {
    if (widget.apiBase.trim().isEmpty) {
      setState(() {
        _loading = false;
        _error =
            'Le service de contact n’est pas configuré dans cette installation.';
      });
      return;
    }
    try {
      final base = widget.apiBase.replaceFirst(RegExp(r'/+$'), '');
      final response = await http
          .get(Uri.parse('$base/api/v1/support/contact'))
          .timeout(const Duration(seconds: 12));
      if (response.statusCode != 200) {
        throw StateError(
            'Le contact d’assistance est temporairement indisponible (${response.statusCode}).');
      }
      final body = jsonDecode(response.body) as Map<String, dynamic>;
      if (!mounted) return;
      setState(() {
        _phoneNumber = body['configured'] == true
            ? body['whatsapp_number'] as String?
            : null;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = 'Impossible de charger les coordonnées : $error';
      });
    }
  }

  Future<void> _openWhatsApp() async {
    final number = _phoneNumber;
    if (number == null || _opening) return;
    final message = buildSupportMessage(
      workspaceName: _workspaceController.text,
      topic: _topic,
      message: _messageController.text,
    );
    Uri uri;
    try {
      uri = whatsappClickToChatUri(phoneNumber: number, message: message);
    } on FormatException catch (error) {
      setState(() => _error = error.message);
      return;
    }
    setState(() {
      _opening = true;
      _error = null;
    });
    try {
      final opened = await launchUrl(uri, mode: LaunchMode.platformDefault);
      if (!opened && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text(
              'WhatsApp n’a pas pu s’ouvrir. Copiez le message ou réessayez depuis un navigateur compatible.'),
        ));
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Impossible d’ouvrir WhatsApp sur cet appareil.'),
        ));
      }
    } finally {
      if (mounted) setState(() => _opening = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final contact = _phoneNumber;
    return Scaffold(
      appBar: AppBar(title: const Text('Assistance et Support')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: ListView(padding: const EdgeInsets.all(20), children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Nous pouvons vous aider',
                          style: Theme.of(context).textTheme.headlineSmall),
                      const SizedBox(height: 12),
                      const _HelpItem(
                          icon: Icons.bug_report_outlined,
                          text: 'Signaler un problème technique'),
                      const _HelpItem(
                          icon: Icons.lightbulb_outline,
                          text: 'Obtenir de l’aide sur les fonctionnalités'),
                      const _HelpItem(
                          icon: Icons.card_membership_outlined,
                          text: 'Poser une question sur votre abonnement'),
                      const SizedBox(height: 16),
                      if (_loading) const LinearProgressIndicator(),
                      if (!_loading && contact == null)
                        Text(
                            _error ??
                                'Le numéro WhatsApp du Super Administrateur n’a pas encore été configuré.',
                            style: const TextStyle(color: Colors.deepOrange)),
                      if (contact != null)
                        SelectableText('Contact WhatsApp Business : $contact'),
                      if (_error != null && contact != null)
                        Text(_error!,
                            style: const TextStyle(color: Colors.deepOrange)),
                    ]),
              ),
            ),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text('Préparez votre demande',
                          style: Theme.of(context).textTheme.titleLarge),
                      const SizedBox(height: 12),
                      TextField(
                          controller: _workspaceController,
                          maxLength: 120,
                          decoration: const InputDecoration(
                              labelText: 'Entreprise / espace (modifiable)')),
                      const SizedBox(height: 12),
                      DropdownButtonFormField<String>(
                        initialValue: _topic,
                        decoration: const InputDecoration(
                            labelText: 'Objet de la demande'),
                        items: _topics
                            .map((topic) => DropdownMenuItem(
                                value: topic, child: Text(topic)))
                            .toList(),
                        onChanged: (value) {
                          if (value != null) setState(() => _topic = value);
                        },
                      ),
                      const SizedBox(height: 12),
                      TextField(
                          controller: _messageController,
                          minLines: 4,
                          maxLines: 8,
                          maxLength: 2000,
                          decoration: const InputDecoration(
                              labelText: 'Votre message',
                              alignLabelWithHint: true,
                              hintText:
                                  'Décrivez votre demande. Ne saisissez aucun mot de passe ni code de vérification.')),
                      const SizedBox(height: 8),
                      const Text(
                          'Le message est préparé et reste modifiable. GLUCK ONE ne l’envoie pas : WhatsApp s’ouvre seulement après votre action, puis vous choisissez vous-même de l’envoyer.'),
                      const SizedBox(height: 16),
                      FilledButton.icon(
                        onPressed: contact == null || _loading || _opening
                            ? null
                            : _openWhatsApp,
                        icon: _opening
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child:
                                    CircularProgressIndicator(strokeWidth: 2))
                            : const Icon(Icons.chat_outlined),
                        label: const Text(
                            'Contacter le Super Administrateur sur WhatsApp'),
                      ),
                    ]),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}

class _HelpItem extends StatelessWidget {
  const _HelpItem({required this.icon, required this.text});
  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: Row(children: [
          Icon(icon, size: 20),
          const SizedBox(width: 10),
          Expanded(child: Text(text))
        ]),
      );
}
