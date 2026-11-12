import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:url_launcher/url_launcher.dart';

import 'l10n/generated/app_localizations.dart';
import 'support_message.dart';

class AssistanceSupportPage extends StatefulWidget {
  const AssistanceSupportPage({
    required this.apiBase,
    required this.workspaceName,
    super.key,
  });

  final String apiBase;
  final String workspaceName;

  @override
  State<AssistanceSupportPage> createState() => _AssistanceSupportPageState();
}

class _AssistanceSupportPageState extends State<AssistanceSupportPage> {
  static const _topics = ['technical', 'features', 'subscription', 'other'];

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
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _loadContact();
    });
  }

  @override
  void dispose() {
    _workspaceController.dispose();
    _messageController.dispose();
    super.dispose();
  }

  Future<void> _loadContact() async {
    final l10n = AppLocalizations.of(context)!;
    if (widget.apiBase.trim().isEmpty) {
      setState(() {
        _loading = false;
        _error = l10n.supportUnconfigured;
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
          l10n.supportContactUnavailable('${response.statusCode}'),
        );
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
        _error = l10n.supportContactLoadFailed;
      });
    }
  }

  Future<void> _openWhatsApp() async {
    final l10n = AppLocalizations.of(context)!;
    final number = _phoneNumber;
    if (number == null || _opening) return;
    final message = buildSupportMessage(
      workspaceName: _workspaceController.text,
      topic: _topicLabel(l10n, _topic),
      message: _messageController.text,
    );
    Uri uri;
    try {
      uri = whatsappClickToChatUri(phoneNumber: number, message: message);
    } on FormatException {
      setState(() => _error = l10n.supportContactLoadFailed);
      return;
    }
    setState(() {
      _opening = true;
      _error = null;
    });
    try {
      final opened = await launchUrl(uri, mode: LaunchMode.platformDefault);
      if (!opened && mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(l10n.whatsappOpenFallback)));
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(l10n.whatsappOpenFailed)));
      }
    } finally {
      if (mounted) setState(() => _opening = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final contact = _phoneNumber;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.supportTitle)),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        l10n.supportCanHelp,
                        style: Theme.of(context).textTheme.headlineSmall,
                      ),
                      const SizedBox(height: 12),
                      _HelpItem(
                        icon: Icons.bug_report_outlined,
                        text: l10n.supportReportTechnical,
                      ),
                      _HelpItem(
                        icon: Icons.lightbulb_outline,
                        text: l10n.supportFeaturesHelp,
                      ),
                      _HelpItem(
                        icon: Icons.card_membership_outlined,
                        text: l10n.supportSubscriptionQuestion,
                      ),
                      const SizedBox(height: 16),
                      if (_loading) const LinearProgressIndicator(),
                      if (!_loading && contact == null)
                        Text(
                          _error ?? l10n.supportAdminNotConfigured,
                          style: const TextStyle(color: Colors.deepOrange),
                        ),
                      if (contact != null)
                        SelectableText(l10n.businessWhatsappContact(contact)),
                      if (_error != null && contact != null)
                        Text(
                          _error!,
                          style: const TextStyle(color: Colors.deepOrange),
                        ),
                    ],
                  ),
                ),
              ),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        l10n.prepareRequest,
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: _workspaceController,
                        maxLength: 120,
                        decoration: InputDecoration(
                          labelText: l10n.businessWorkspace,
                        ),
                      ),
                      const SizedBox(height: 12),
                      DropdownButtonFormField<String>(
                        initialValue: _topic,
                        decoration: InputDecoration(
                          labelText: l10n.requestSubject,
                        ),
                        items: _topics
                            .map(
                              (topic) => DropdownMenuItem(
                                value: topic,
                                child: Text(_topicLabel(l10n, topic)),
                              ),
                            )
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
                        decoration: InputDecoration(
                          labelText: l10n.yourMessage,
                          alignLabelWithHint: true,
                          hintText: l10n.supportMessageSafetyHint,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(l10n.supportMessageWillNotSend),
                      const SizedBox(height: 16),
                      FilledButton.icon(
                        onPressed: contact == null || _loading || _opening
                            ? null
                            : _openWhatsApp,
                        icon: _opening
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Icon(Icons.chat_outlined),
                        label: Text(l10n.contactAdminWhatsapp),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

String _topicLabel(AppLocalizations l10n, String topic) => switch (topic) {
  'technical' => l10n.supportTopicTechnical,
  'features' => l10n.supportTopicFeatures,
  'subscription' => l10n.supportTopicSubscription,
  _ => l10n.supportTopicOther,
};

class _HelpItem extends StatelessWidget {
  const _HelpItem({required this.icon, required this.text});
  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 5),
    child: Row(
      children: [
        Icon(icon, size: 20),
        const SizedBox(width: 10),
        Expanded(child: Text(text)),
      ],
    ),
  );
}
