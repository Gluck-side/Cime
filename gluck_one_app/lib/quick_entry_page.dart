import 'dart:convert';

import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, TargetPlatform;
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:speech_to_text/speech_to_text.dart';
import 'package:uuid/uuid.dart';

abstract interface class VigieConversationHistory {
  Future<List<Map<String, Object?>>> listConversations();
  Future<List<Map<String, Object?>>> listMessages(String conversationId);
  Future<void> createConversation({
    required String id,
    required String title,
    required String createdAt,
  });
  Future<void> touchConversation({
    required String id,
    required String updatedAt,
  });
  Future<void> addMessage({
    required String id,
    required String conversationId,
    required String role,
    required String content,
    String? metadataJson,
    required String status,
    required String createdAt,
  });
  Future<void> updateMessage({
    required String id,
    required String status,
    String? metadataJson,
  });
}

class QuickEntryPage extends StatefulWidget {
  const QuickEntryPage({
    required this.apiBase,
    required this.workspaceId,
    required this.accessToken,
    this.initialText = '',
    this.startDictation = false,
    this.historyStore,
    this.httpClient,
    super.key,
  });
  final String apiBase;
  final String workspaceId;
  final String accessToken;
  final String initialText;
  final bool startDictation;
  final VigieConversationHistory? historyStore;
  final http.Client? httpClient;

  @override
  State<QuickEntryPage> createState() => _QuickEntryPageState();
}

class _QuickEntryPageState extends State<QuickEntryPage> {
  late final http.Client _httpClient;
  bool _ownsHttpClient = false;
  final _speech = SpeechToText();
  final _text = TextEditingController();
  final _uuid = const Uuid();
  final _composerFocus = FocusNode();
  final _scrollController = ScrollController();
  List<Map<String, dynamic>> _products = [];
  List<Map<String, Object?>> _chatMessages = [];
  List<Map<String, Object?>> _conversations = [];
  Map<String, dynamic>? _proposal;
  String? _selectedProductId;
  bool _productSelectedExplicitly = false;
  String? _error;
  bool _loadingProducts = true;
  bool _parsing = false;
  bool _saving = false;
  bool _listening = false;
  bool _speechAvailable = false;
  bool _conversationStored = false;
  bool _savedAny = false;
  bool _allowSavedPop = false;
  String? _activeProposalMessageId;
  String? _confirmationOperationId;
  late String _conversationId;
  String? _frenchLocale;

  String get _base => widget.apiBase.replaceFirst(RegExp(r'/+$'), '');

  @override
  void initState() {
    super.initState();
    _text.text = widget.initialText;
    _conversationId = _uuid.v4();
    _httpClient = widget.httpClient ?? http.Client();
    _ownsHttpClient = widget.httpClient == null;
    _loadProducts();
    _loadConversations();
    if (widget.startDictation) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _toggleDictation();
      });
    }
  }

  Future<http.Response> _send(
    String method,
    String path, {
    Map<String, dynamic>? body,
  }) async {
    final request = http.Request(method, Uri.parse('$_base$path'))
      ..headers.addAll({
        'Authorization': 'Bearer ${widget.accessToken}',
        'X-Workspace-ID': widget.workspaceId,
        if (body != null) 'Content-Type': 'application/json',
      });
    if (body != null) request.body = jsonEncode(body);
    return http.Response.fromStream(await _httpClient.send(request));
  }

  String _errorMessage(http.Response response) {
    try {
      final json = jsonDecode(response.body);
      final detail = json is Map ? json['detail'] : null;
      if (detail is String) return detail;
      if (detail is Map) {
        return detail['message']?.toString() ?? 'Opération refusée.';
      }
    } catch (_) {}
    return 'Opération refusée (${response.statusCode}).';
  }

  Future<void> _disposeDialogControllers(
    List<TextEditingController> controllers,
  ) async {
    // showDialog completes when the route starts closing; its text fields stay
    // mounted during the reverse animation.
    await Future<void>.delayed(const Duration(milliseconds: 220));
    for (final controller in controllers) {
      controller.dispose();
    }
  }

  Future<void> _loadProducts() async {
    try {
      final response = await _send('GET', '/api/v1/products');
      if (response.statusCode != 200) throw StateError(_errorMessage(response));
      if (mounted) {
        setState(
          () => _products = (jsonDecode(response.body) as List)
              .cast<Map<String, dynamic>>(),
        );
      }
    } catch (error) {
      if (mounted) {
        setState(
          () => _error = error.toString().replaceFirst('Bad state: ', ''),
        );
      }
    } finally {
      if (mounted) setState(() => _loadingProducts = false);
    }
  }

  Future<void> _initSpeech() async {
    if (_speechAvailable) return;
    final available = await _speech.initialize(
      onStatus: (status) {
        if (mounted) setState(() => _listening = status == 'listening');
      },
      onError: (error) {
        if (mounted) {
          setState(() {
            _listening = false;
            _error = 'Dictée impossible : ${error.errorMsg}';
          });
        }
      },
    );
    if (!available) {
      throw StateError(
        'La reconnaissance vocale n’est pas disponible sur cet appareil. Vérifiez le service vocal et l’autorisation du microphone.',
      );
    }
    final locales = await _speech.locales();
    final french = locales
        .where((locale) => locale.localeId.toLowerCase().startsWith('fr'))
        .toList();
    if (french.isEmpty) {
      if (defaultTargetPlatform == TargetPlatform.windows) {
        throw StateError(
          'La dictée en français n’est pas disponible avec le moteur vocal détecté sur cet ordinateur. Vous pouvez toujours écrire votre demande; ajoutez une reconnaissance vocale française dans Windows pour dicter.',
        );
      }
      throw StateError(
        'Aucun moteur de reconnaissance française n’est installé sur cet appareil. Vous pouvez toujours saisir votre phrase au clavier.',
      );
    }
    if (mounted) {
      setState(() {
        _speechAvailable = true;
        _frenchLocale = french.first.localeId;
      });
    }
  }

  Future<void> _toggleDictation() async {
    setState(() => _error = null);
    try {
      if (_listening || _speech.isListening) {
        await _speech.stop();
        if (mounted) setState(() => _listening = false);
        return;
      }
      await _initSpeech();
      await _speech.listen(
        onResult: (result) {
          _text.value = TextEditingValue(
            text: result.recognizedWords,
            selection: TextSelection.collapsed(
              offset: result.recognizedWords.length,
            ),
          );
        },
        listenOptions: SpeechListenOptions(
          localeId: _frenchLocale,
          listenFor: const Duration(seconds: 45),
          pauseFor: const Duration(seconds: 3),
          partialResults: true,
          cancelOnError: true,
          listenMode: ListenMode.dictation,
        ),
      );
    } catch (error) {
      if (mounted) {
        setState(
          () => _error = error.toString().replaceFirst('Bad state: ', ''),
        );
      }
    }
  }

  Map<String, dynamic> _messageMetadata(Map<String, Object?> message) {
    final raw = message['metadata_json']?.toString();
    if (raw == null || raw.isEmpty) return {};
    try {
      return (jsonDecode(raw) as Map).cast<String, dynamic>();
    } catch (_) {
      return {};
    }
  }

  Future<void> _loadConversations() async {
    final store = widget.historyStore;
    if (store == null) return;
    try {
      final conversations = await store.listConversations();
      if (mounted) setState(() => _conversations = conversations);
    } catch (_) {
      // The current chat remains usable if local history cannot be read.
    }
  }

  Future<void> _loadConversation(Map<String, Object?> conversation) async {
    final store = widget.historyStore;
    if (store == null) return;
    final id = conversation['id']?.toString();
    if (id == null) return;
    try {
      final messages = await store.listMessages(id);
      Map<String, dynamic>? pendingProposal;
      String? pendingMessageId;
      String? operationId;
      for (final message in messages.reversed) {
        if (message['role'] == 'assistant' && message['status'] == 'pending') {
          final metadata = _messageMetadata(message);
          final proposal = metadata['proposal'];
          if (proposal is Map) {
            pendingProposal = proposal.cast<String, dynamic>();
            pendingMessageId = message['id']?.toString();
            operationId = metadata['operation_id']?.toString();
          }
          break;
        }
      }
      setState(() {
        _conversationId = id;
        _conversationStored = true;
        _chatMessages = messages;
        _proposal = pendingProposal;
        _activeProposalMessageId = pendingMessageId;
        _confirmationOperationId = operationId;
        _selectedProductId = pendingProposal?['product_id']?.toString();
        _productSelectedExplicitly = _selectedProductId != null;
        _error = null;
      });
      _scrollToBottom();
    } catch (error) {
      if (mounted) setState(() => _error = 'Historique indisponible : $error');
    }
  }

  void _startNewConversation() {
    if (_parsing || _saving) return;
    setState(() {
      _conversationId = _uuid.v4();
      _conversationStored = false;
      _chatMessages = [];
      _proposal = null;
      _activeProposalMessageId = null;
      _confirmationOperationId = null;
      _selectedProductId = null;
      _productSelectedExplicitly = false;
      _error = null;
      _text.clear();
    });
    _composerFocus.requestFocus();
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scrollController.hasClients) return;
      _scrollController.animateTo(
        _scrollController.position.maxScrollExtent,
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOut,
      );
    });
  }

  Future<void> _persistChatMessage({
    required String id,
    required String role,
    required String content,
    String? metadataJson,
    required String status,
    required String createdAt,
  }) async {
    final store = widget.historyStore;
    if (store == null) return;
    if (!_conversationStored) {
      await store.createConversation(
        id: _conversationId,
        title: content.length > 48 ? '${content.substring(0, 48)}…' : content,
        createdAt: createdAt,
      );
      _conversationStored = true;
    }
    await store.addMessage(
      id: id,
      conversationId: _conversationId,
      role: role,
      content: content,
      metadataJson: metadataJson,
      status: status,
      createdAt: createdAt,
    );
    await store.touchConversation(id: _conversationId, updatedAt: createdAt);
    await _loadConversations();
  }

  String _replyFor(Map<String, dynamic> proposal) {
    final type = proposal['type']?.toString();
    if (type == null || type == 'unknown') {
      return 'Je n’ai pas reconnu une opération prise en charge. Je peux préparer une vente, un achat, une dépense ou un mouvement de stock. Reformulez votre demande. Rien n’a été enregistré.';
    }
    final name = switch (type) {
      'sale' => 'une vente',
      'purchase' => 'un achat',
      'expense' => 'une dépense',
      'stock_adjust' => 'un mouvement de stock',
      'sale_payment' => 'un règlement client',
      _ => 'une opération',
    };
    return 'J’ai préparé une proposition pour $name. Vérifiez les détails dans la carte ci-dessous. Rien n’a été enregistré.';
  }

  Future<void> _sendChatMessage() async {
    if (_parsing || _saving) return;
    if (_proposal != null) {
      setState(
        () => _error =
            'Confirmez, annulez ou reformulez la proposition en cours avant d’en envoyer une autre.',
      );
      return;
    }
    final text = _text.text.trim();
    if (text.length < 2) {
      setState(() => _error = 'Écrivez ou dictez une demande.');
      return;
    }
    final createdAt = DateTime.now().toUtc().toIso8601String();
    final userMessage = <String, Object?>{
      'id': _uuid.v4(),
      'role': 'user',
      'content': text,
      'status': 'sent',
      'created_at': createdAt,
    };
    setState(() {
      _parsing = true;
      _error = null;
      _chatMessages = [..._chatMessages, userMessage];
      _text.clear();
    });
    _scrollToBottom();
    try {
      await _persistChatMessage(
        id: userMessage['id']! as String,
        role: 'user',
        content: text,
        status: 'sent',
        createdAt: createdAt,
      );
      final response = await _send(
        'POST',
        '/api/v1/assistant/parse',
        body: {'text': text},
      );
      if (response.statusCode != 200) throw StateError(_errorMessage(response));
      final data = jsonDecode(response.body) as Map<String, dynamic>;
      final proposal = (data['proposal'] as Map).cast<String, dynamic>();
      final assistant = (data['assistant'] as Map? ?? const {})
          .cast<String, dynamic>();
      final isSupported =
          proposal['type'] != null && proposal['type'] != 'unknown';
      final operationId = isSupported ? _uuid.v4() : null;
      final assistantMessageId = _uuid.v4();
      final reply = _replyFor(proposal);
      final assistantMessage = <String, Object?>{
        'id': assistantMessageId,
        'role': 'assistant',
        'content': reply,
        'metadata_json': jsonEncode({
          'proposal': proposal,
          'assistant': assistant,
          'operation_id': operationId,
        }),
        'status': isSupported ? 'pending' : 'answered',
        'created_at': DateTime.now().toUtc().toIso8601String(),
      };
      await _persistChatMessage(
        id: assistantMessageId,
        role: 'assistant',
        content: reply,
        metadataJson: assistantMessage['metadata_json']! as String,
        status: assistantMessage['status']! as String,
        createdAt: assistantMessage['created_at']! as String,
      );
      if (mounted) {
        setState(() {
          _chatMessages = [..._chatMessages, assistantMessage];
          _proposal = isSupported ? proposal : null;
          _activeProposalMessageId = isSupported ? assistantMessageId : null;
          _confirmationOperationId = operationId;
          _selectedProductId = proposal['product_id']?.toString();
          _productSelectedExplicitly =
              proposal['product_id'] != null &&
              !(proposal['ambiguities'] as List? ?? []).any(
                (item) =>
                    item.toString().contains('Plusieurs produits') ||
                    item.toString().contains('Vérifiez le produit proposé'),
              );
        });
      }
    } catch (error) {
      final message =
          'Je n’ai pas pu analyser la demande : ${error.toString().replaceFirst('Bad state: ', '')}';
      final assistantMessage = <String, Object?>{
        'id': _uuid.v4(),
        'role': 'assistant',
        'content': message,
        'status': 'error',
        'created_at': DateTime.now().toUtc().toIso8601String(),
      };
      try {
        await _persistChatMessage(
          id: assistantMessage['id']! as String,
          role: 'assistant',
          content: message,
          status: 'error',
          createdAt: assistantMessage['created_at']! as String,
        );
      } catch (_) {}
      if (mounted) {
        setState(() {
          _chatMessages = [..._chatMessages, assistantMessage];
          _error = message;
        });
      }
    } finally {
      if (mounted) {
        setState(() => _parsing = false);
        _scrollToBottom();
      }
    }
  }

  Future<void> _setProposalStatus(String status) async {
    final messageId = _activeProposalMessageId;
    final store = widget.historyStore;
    try {
      if (messageId != null && store != null) {
        await store.updateMessage(id: messageId, status: status);
        await store.touchConversation(
          id: _conversationId,
          updatedAt: DateTime.now().toUtc().toIso8601String(),
        );
      }
    } catch (error) {
      if (mounted) {
        setState(() => _error = 'Historique non actualisé : $error');
      }
    }
    if (!mounted) return;
    setState(() {
      _chatMessages = [
        for (final message in _chatMessages)
          if (message['id'] == messageId)
            {...message, 'status': status}
          else
            message,
      ];
      _proposal = null;
      _activeProposalMessageId = null;
      _confirmationOperationId = null;
    });
    await _loadConversations();
  }

  Future<void> _cancelProposal() async {
    await _setProposalStatus('cancelled');
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Proposition annulée. Rien n’a été enregistré.'),
        ),
      );
    }
  }

  Future<void> _reformulateProposal() async {
    final messageId = _activeProposalMessageId;
    final index = _chatMessages.indexWhere((item) => item['id'] == messageId);
    String? previousText;
    if (index > 0) {
      for (var cursor = index - 1; cursor >= 0; cursor--) {
        if (_chatMessages[cursor]['role'] == 'user') {
          previousText = _chatMessages[cursor]['content']?.toString();
          break;
        }
      }
    }
    await _setProposalStatus('reformulated');
    if (!mounted) return;
    _text.text = previousText ?? '';
    _text.selection = TextSelection.collapsed(offset: _text.text.length);
    _composerFocus.requestFocus();
  }

  Future<void> _showHistory() async {
    await _loadConversations();
    if (!mounted) return;
    final selected = await showModalBottomSheet<Map<String, Object?>>(
      context: context,
      isScrollControlled: true,
      builder: (context) => SafeArea(
        child: SizedBox(
          height: MediaQuery.sizeOf(context).height * .72,
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 18, 8, 12),
                child: Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'Conversations précédentes',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Nouvelle conversation',
                      onPressed: () => Navigator.pop(context),
                      icon: const Icon(Icons.close),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: _conversations.isEmpty
                    ? const Center(
                        child: Text('Aucun historique pour le moment.'),
                      )
                    : ListView.separated(
                        itemCount: _conversations.length,
                        separatorBuilder: (_, _) => const Divider(height: 1),
                        itemBuilder: (context, index) {
                          final conversation = _conversations[index];
                          return ListTile(
                            leading: const CircleAvatar(
                              child: Icon(Icons.chat_bubble_outline),
                            ),
                            title: Text(
                              conversation['title']?.toString() ??
                                  'Conversation',
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                            subtitle: Text(
                              conversation['updated_at']?.toString() ?? '',
                            ),
                            onTap: () => Navigator.pop(context, conversation),
                          );
                        },
                      ),
              ),
            ],
          ),
        ),
      ),
    );
    if (selected != null) await _loadConversation(selected);
  }

  Future<void> _newConversationWithCheck() async {
    if (_proposal != null) {
      final discard = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Proposition en attente'),
          content: const Text(
            'Une proposition n’est pas encore confirmée. Voulez-vous l’annuler avant de commencer une nouvelle conversation ?',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Continuer ici'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Annuler la proposition'),
            ),
          ],
        ),
      );
      if (discard != true) return;
      await _setProposalStatus('cancelled');
    }
    _startNewConversation();
  }

  Widget _buildConversationMessage(Map<String, Object?> message) {
    final isUser = message['role'] == 'user';
    final metadata = isUser ? <String, dynamic>{} : _messageMetadata(message);
    final proposalRaw = metadata['proposal'];
    final proposal = proposalRaw is Map && proposalRaw['type'] != 'unknown'
        ? proposalRaw.cast<String, dynamic>()
        : null;
    final assistantInfo = metadata['assistant'];
    final providerLabel = assistantInfo is Map
        ? assistantInfo['external'] == true
              ? 'VIGIE · ${assistantInfo['provider'] ?? 'service distant'}'
              : 'VIGIE · moteur local'
        : null;
    final messageId = message['id']?.toString();
    final isActiveProposal =
        proposal != null &&
        messageId == _activeProposalMessageId &&
        _proposal != null;
    final status = message['status']?.toString();
    final historicalSummary = proposal == null
        ? null
        : proposal['type'] == 'sale_payment'
        ? 'Règlement · ${proposal['customer_name'] ?? 'client à choisir'} · solde ${proposal['balance_due'] ?? 'à vérifier'} FCFA'
        : '${proposal['type']} · ${proposal['quantity'] ?? ''} ${proposal['unit'] ?? ''} ${proposal['product'] ?? ''} · total ${proposal['total'] ?? 'à vérifier'} FCFA';
    final colors = Theme.of(context).colorScheme;
    return Align(
      alignment: isUser ? Alignment.centerRight : Alignment.centerLeft,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: MediaQuery.sizeOf(context).width < 650
              ? MediaQuery.sizeOf(context).width * .88
              : 620,
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 5),
          child: Column(
            crossAxisAlignment: isUser
                ? CrossAxisAlignment.end
                : CrossAxisAlignment.start,
            children: [
              DecoratedBox(
                decoration: BoxDecoration(
                  color: isUser
                      ? colors.primaryContainer
                      : colors.surfaceContainerHighest,
                  borderRadius: BorderRadius.only(
                    topLeft: const Radius.circular(18),
                    topRight: const Radius.circular(18),
                    bottomLeft: Radius.circular(isUser ? 18 : 4),
                    bottomRight: Radius.circular(isUser ? 4 : 18),
                  ),
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 15,
                    vertical: 11,
                  ),
                  child: Text(message['content']?.toString() ?? ''),
                ),
              ),
              if (!isUser && providerLabel != null)
                Padding(
                  padding: const EdgeInsets.only(top: 4, left: 6),
                  child: Text(
                    providerLabel,
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                ),
              if (!isUser && proposal != null) ...[
                if (isActiveProposal)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: _buildProposal(_proposal!),
                  )
                else
                  Padding(
                    padding: const EdgeInsets.only(top: 5, left: 6),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          historicalSummary!,
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                        Text(
                          status == 'confirmed'
                              ? 'Opération confirmée'
                              : status == 'cancelled'
                              ? 'Proposition annulée'
                              : status == 'reformulated'
                              ? 'Demande reformulée'
                              : 'Proposition conservée dans l’historique',
                          style: Theme.of(context).textTheme.labelSmall
                              ?.copyWith(color: colors.onSurfaceVariant),
                        ),
                      ],
                    ),
                  ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _completeProposal(String confirmationText) async {
    _savedAny = true;
    await _setProposalStatus('confirmed');
    if (!mounted) return;
    final now = DateTime.now().toUtc().toIso8601String();
    final message = <String, Object?>{
      'id': _uuid.v4(),
      'role': 'assistant',
      'content': confirmationText,
      'status': 'answered',
      'created_at': now,
    };
    setState(() => _chatMessages = [..._chatMessages, message]);
    try {
      await _persistChatMessage(
        id: message['id']! as String,
        role: 'assistant',
        content: confirmationText,
        status: 'answered',
        createdAt: now,
      );
    } catch (_) {}
    _scrollToBottom();
  }

  Future<void> _createProduct() async {
    final proposal = _proposal;
    if (proposal == null) return;
    final name = TextEditingController(
      text: proposal['product']?.toString() ?? '',
    );
    final unit = TextEditingController(
      text: proposal['unit']?.toString() ?? 'unité',
    );
    final created = await showDialog<Map<String, String>>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Ajouter au catalogue'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: name,
              autofocus: true,
              maxLength: 120,
              decoration: const InputDecoration(
                labelText: 'Nom de la fiche produit',
              ),
            ),
            TextField(
              controller: unit,
              maxLength: 32,
              decoration: const InputDecoration(
                labelText: 'Unité vendue ou achetée',
              ),
            ),
            const Text('Exemple : « Huile 20 L » en unité « bidon de 20 L ».'),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Annuler'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, {
              'name': name.text.trim(),
              'unit': unit.text.trim(),
            }),
            child: const Text('Créer la fiche'),
          ),
        ],
      ),
    );
    name.dispose();
    unit.dispose();
    if (created == null ||
        created['name']!.isEmpty ||
        created['unit']!.isEmpty) {
      return;
    }
    try {
      final price = (proposal['unit_price'] as num?)?.toInt() ?? 0;
      final response = await _send(
        'POST',
        '/api/v1/products',
        body: {
          'name': created['name'],
          'unit': created['unit'],
          'purchase_price': proposal['type'] == 'purchase' ? price : 0,
          'retail_price': proposal['type'] == 'sale' ? price : 0,
          'stock_quantity': 0,
        },
      );
      if (response.statusCode != 201 && response.statusCode != 200) {
        throw StateError(_errorMessage(response));
      }
      final product = jsonDecode(response.body) as Map<String, dynamic>;
      await _loadProducts();
      if (mounted) {
        setState(() {
          _selectedProductId = product['id'] as String;
          _productSelectedExplicitly = true;
        });
      }
    } catch (error) {
      if (mounted) {
        setState(
          () => _error = error.toString().replaceFirst('Bad state: ', ''),
        );
      }
    }
  }

  Future<void> _confirm() async {
    final proposal = _proposal;
    if (proposal == null) return;
    final kind = proposal['type']?.toString();
    if (kind == 'sale_payment') {
      await _confirmSalePayment(proposal);
      return;
    }
    if (kind == 'sale' || kind == 'purchase' || kind == 'stock_adjust') {
      if (_selectedProductId == null || !_productSelectedExplicitly) {
        setState(
          () => _error =
              'Choisissez ou créez la fiche produit avant de continuer.',
        );
        return;
      }
    }
    final quantityController = TextEditingController(
      text: proposal['quantity']?.toString() ?? '1',
    );
    final selectedProduct = _products.where(
      (item) => item['id']?.toString() == _selectedProductId,
    );
    final catalogPrice = selectedProduct.isEmpty
        ? 0
        : (kind == 'purchase'
              ? (selectedProduct.first['purchase_price'] as num?)?.toInt() ?? 0
              : (selectedProduct.first['retail_price'] as num?)?.toInt() ?? 0);
    final priceController = TextEditingController(
      text: ((proposal['unit_price'] as num?)?.toInt() ?? catalogPrice)
          .toString(),
    );
    final totalAmount = (proposal['total'] as num?)?.toInt() ?? 0;
    final estimatedTotal = totalAmount > 0
        ? totalAmount
        : (((double.tryParse(proposal['quantity']?.toString() ?? '') ?? 0) *
                  ((proposal['unit_price'] as num?)?.toInt() ?? catalogPrice))
              .round());
    final amountController = TextEditingController(
      text: totalAmount > 0 ? totalAmount.toString() : '',
    );
    final paidController = TextEditingController(
      text: ((proposal['amount_paid'] as num?)?.toInt() ?? estimatedTotal)
          .toString(),
    );
    final labelController = TextEditingController(
      text: proposal['product']?.toString() ?? '',
    );
    final customerController = TextEditingController();
    var dueDate = DateTime.now().add(const Duration(days: 30));
    var paymentError = '';
    final confirmation = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => AlertDialog(
          scrollable: true,
          title: Text(
            kind == 'stock_adjust'
                ? 'Confirmer le mouvement de stock'
                : 'Confirmer l’opération',
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (kind == 'sale' || kind == 'purchase') ...[
                TextField(
                  controller: quantityController,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: InputDecoration(
                    labelText: 'Quantité',
                    errorText: paymentError.isEmpty ? null : paymentError,
                  ),
                  onChanged: (_) => setDialogState(() => paymentError = ''),
                ),
                TextField(
                  controller: priceController,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(
                    labelText: kind == 'sale'
                        ? 'Prix unitaire de vente (FCFA)'
                        : 'Coût unitaire d’achat (FCFA)',
                    helperText: 'Prix catalogue proposé : $catalogPrice FCFA',
                    errorText: paymentError.isEmpty ? null : paymentError,
                  ),
                  onChanged: (_) => setDialogState(() => paymentError = ''),
                ),
                Builder(
                  builder: (_) {
                    final quantity =
                        double.tryParse(
                          quantityController.text.replaceAll(',', '.'),
                        ) ??
                        0;
                    final price = int.tryParse(priceController.text) ?? 0;
                    final total = (quantity * price).round();
                    final paid = int.tryParse(paidController.text) ?? 0;
                    return Text(
                      kind == 'sale'
                          ? 'Total estimé : $total FCFA · Reste dû : ${total - paid} FCFA'
                          : 'Coût total estimé : $total FCFA',
                    );
                  },
                ),
                if (kind == 'sale')
                  TextField(
                    controller: customerController,
                    decoration: const InputDecoration(
                      labelText:
                          'Nom du client (obligatoire si paiement partiel)',
                    ),
                  ),
              ] else if (kind == 'stock_adjust') ...[
                Text(_summary(proposal)),
                const SizedBox(height: 12),
                TextField(
                  controller: quantityController,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                    signed: true,
                  ),
                  decoration: InputDecoration(
                    labelText: 'Quantité à ajouter ou retirer',
                    helperText: 'Utilisez une valeur négative pour une sortie.',
                    errorText: paymentError.isEmpty ? null : paymentError,
                  ),
                  onChanged: (_) => setDialogState(() => paymentError = ''),
                ),
              ] else if (kind == 'expense') ...[
                Text(_summary(proposal)),
                const SizedBox(height: 12),
                TextField(
                  controller: labelController,
                  decoration: InputDecoration(
                    labelText: 'Motif ou libellé de la dépense',
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: amountController,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(
                    labelText: 'Montant de la dépense (FCFA)',
                    errorText: paymentError.isEmpty ? null : paymentError,
                  ),
                  onChanged: (_) => setDialogState(() => paymentError = ''),
                ),
              ] else
                Text(_summary(proposal)),
              if (kind == 'sale' || kind == 'purchase') ...[
                const SizedBox(height: 16),
                TextField(
                  controller: paidController,
                  keyboardType: TextInputType.number,
                  onChanged: (_) => setDialogState(() {}),
                  decoration: InputDecoration(
                    labelText: kind == 'sale'
                        ? 'Montant réellement reçu (FCFA)'
                        : 'Montant réellement payé (FCFA)',
                    hintText: 'Montant encaissé maintenant',
                    errorText: paymentError.isEmpty ? null : paymentError,
                  ),
                ),
                if (kind == 'sale' && int.tryParse(paidController.text) != null)
                  OutlinedButton.icon(
                    onPressed: () async {
                      final selected = await showDatePicker(
                        context: dialogContext,
                        initialDate: dueDate,
                        firstDate: DateTime.now(),
                        lastDate: DateTime.now().add(
                          const Duration(days: 3650),
                        ),
                      );
                      if (selected != null) {
                        setDialogState(() => dueDate = selected);
                      }
                    },
                    icon: const Icon(Icons.event),
                    label: Text(
                      'Échéance du crédit : ${dueDate.day}/${dueDate.month}/${dueDate.year}',
                    ),
                  ),
              ],
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Corriger'),
            ),
            FilledButton(
              onPressed: () {
                if (kind == 'sale' || kind == 'purchase') {
                  final paid = int.tryParse(paidController.text.trim());
                  final currentQuantity =
                      double.tryParse(
                        quantityController.text.replaceAll(',', '.'),
                      ) ??
                      0;
                  final currentPrice = int.tryParse(priceController.text) ?? 0;
                  final currentTotal = (currentQuantity * currentPrice).round();
                  if (paid == null ||
                      paid < 0 ||
                      paid > currentTotal ||
                      currentTotal <= 0 ||
                      currentQuantity <= 0 ||
                      currentPrice <= 0) {
                    setDialogState(
                      () => paymentError =
                          'Vérifiez la quantité, le prix et le montant réglé (maximum $currentTotal FCFA).',
                    );
                    return;
                  }
                  if (kind == 'sale' &&
                      paid < currentTotal &&
                      customerController.text.trim().isEmpty) {
                    setDialogState(
                      () => paymentError =
                          'Indiquez le nom du client pour enregistrer le solde dû.',
                    );
                    return;
                  }
                  Navigator.pop(dialogContext, {
                    'paid': paid,
                    'quantity': currentQuantity.toString(),
                    'unit_price': currentPrice,
                    'total': currentTotal,
                    'customer_name': customerController.text.trim(),
                    'due_date': dueDate.toUtc().toIso8601String(),
                  });
                } else if (kind == 'stock_adjust') {
                  final delta = double.tryParse(
                    quantityController.text.replaceAll(',', '.'),
                  );
                  final selected = _products.where(
                    (item) => item['id']?.toString() == _selectedProductId,
                  );
                  final currentStock = selected.isEmpty
                      ? null
                      : double.tryParse(
                          selected.first['stock_quantity']?.toString() ?? '',
                        );
                  if (delta == null ||
                      delta == 0 ||
                      (currentStock != null && currentStock + delta < 0)) {
                    setDialogState(
                      () => paymentError =
                          currentStock != null &&
                              delta != null &&
                              currentStock + delta < 0
                          ? 'Cette sortie dépasse le stock disponible (${currentStock.toStringAsFixed(3)}).'
                          : 'Indiquez une quantité différente de zéro.',
                    );
                    return;
                  }
                  Navigator.pop(dialogContext, {
                    'paid': 0,
                    'quantity': delta.toString(),
                    'unit_price': 0,
                    'total': 0,
                    'customer_name': '',
                    'due_date': dueDate.toUtc().toIso8601String(),
                  });
                } else if (kind == 'expense') {
                  final amount = int.tryParse(amountController.text.trim());
                  if (amount == null || amount <= 0) {
                    setDialogState(
                      () => paymentError =
                          'Indiquez un montant de dépense supérieur à zéro.',
                    );
                    return;
                  }
                  Navigator.pop(dialogContext, {
                    'paid': amount,
                    'quantity': '1',
                    'unit_price': amount,
                    'total': amount,
                    'label': labelController.text.trim(),
                    'customer_name': '',
                    'due_date': dueDate.toUtc().toIso8601String(),
                  });
                } else {
                  Navigator.pop(dialogContext, {
                    'paid': totalAmount,
                    'quantity': quantityController.text,
                    'unit_price':
                        (proposal['unit_price'] as num?)?.toInt() ?? 0,
                    'total': totalAmount,
                    'customer_name': '',
                    'due_date': dueDate.toUtc().toIso8601String(),
                  });
                }
              },
              child: Text(
                kind == 'stock_adjust'
                    ? 'Enregistrer le mouvement'
                    : 'Enregistrer',
              ),
            ),
          ],
        ),
      ),
    );
    await _disposeDialogControllers([
      quantityController,
      priceController,
      paidController,
      customerController,
      amountController,
      labelController,
    ]);
    if (confirmation == null) return;
    final confirmedPaidAmount = confirmation['paid'] as int;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final id = _confirmationOperationId ??= _uuid.v4();
      final quantity = confirmation['quantity'].toString();
      final amount = confirmation['total'] as int;
      final unitPrice = confirmation['unit_price'] as int;
      final body = <String, dynamic>{'operation_type': kind};
      if (kind == 'sale') {
        body['sale'] = {
          'operation_id': id,
          'items': [
            {
              'product_id': _selectedProductId,
              'quantity': quantity,
              'unit_price': unitPrice,
            },
          ],
          'amount_paid': confirmedPaidAmount,
          'payment_method': 'cash',
          'customer_name': confirmedPaidAmount < amount
              ? confirmation['customer_name']
              : null,
          'due_date': confirmedPaidAmount < amount
              ? confirmation['due_date']
              : null,
        };
      } else if (kind == 'purchase') {
        body['purchase'] = {
          'operation_id': id,
          'items': [
            {
              'product_id': _selectedProductId,
              'quantity': quantity,
              'unit_cost': unitPrice,
            },
          ],
          'amount_paid': confirmedPaidAmount,
        };
      } else if (kind == 'expense') {
        body['expense'] = {
          'operation_id': id,
          'label': confirmation['label']?.toString().trim().isNotEmpty == true
              ? confirmation['label']
              : 'Dépense saisie par commande vocale',
          'amount': amount > 0 ? amount : null,
        };
      } else if (kind == 'stock_adjust') {
        var phrase = '';
        for (final message in _chatMessages.reversed) {
          if (message['role'] == 'user') {
            phrase = message['content']?.toString().trim() ?? '';
            break;
          }
        }
        body['stock_adjustment'] = {
          'product_id': _selectedProductId,
          'operation_id': id,
          'quantity_delta': quantity,
          'note': phrase.isEmpty
              ? 'Mouvement de stock saisi par VIGIE'
              : phrase.length > 240
              ? phrase.substring(0, 240)
              : phrase,
        };
      } else {
        throw StateError(
          'Cette phrase ne correspond pas encore à une opération reconnue.',
        );
      }
      final response = await _send(
        'POST',
        '/api/v1/assistant/confirm',
        body: body,
      );
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw StateError(_errorMessage(response));
      }
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('Opération enregistrée.')));
        await _completeProposal('Opération enregistrée après confirmation.');
      }
    } catch (error) {
      if (mounted) {
        setState(
          () => _error = error.toString().replaceFirst('Bad state: ', ''),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  String _summary(Map<String, dynamic> proposal) {
    final kind = switch (proposal['type']) {
      'sale' => 'Vente',
      'purchase' => 'Achat et ajout au stock',
      'expense' => 'Dépense',
      'stock_adjust' => 'Mouvement de stock',
      'sale_payment' => 'Règlement d’une vente',
      _ => 'Opération',
    };
    final quantity = proposal['quantity']?.toString() ?? '';
    final product = proposal['product']?.toString() ?? '';
    final unit = proposal['unit']?.toString() ?? '';
    final price = proposal['unit_price']?.toString() ?? '—';
    final total = proposal['total']?.toString() ?? '—';
    if (proposal['type'] == 'sale_payment') {
      return '$kind\n${proposal['customer_name'] ?? 'Client à choisir'} · solde restant : ${proposal['balance_due'] ?? 'à vérifier'} FCFA\n\nVérifiez la vente et le montant reçu avant de confirmer.';
    }
    if (proposal['type'] == 'stock_adjust') {
      final delta = double.tryParse(quantity) ?? 0;
      final selected = _products.where(
        (item) => item['id']?.toString() == _selectedProductId,
      );
      final current = selected.isEmpty
          ? null
          : double.tryParse(selected.first['stock_quantity']?.toString() ?? '');
      final movement = delta > 0 ? 'Entrée' : 'Sortie';
      final deltaLabel = _formatQuantity(delta.abs());
      final quantityLabel = '$deltaLabel ${unit.isEmpty ? '' : '$unit '}';
      final after = current == null ? null : current + delta;
      final afterLabel = after == null ? null : _formatQuantity(after);
      return '$movement de stock\n$quantityLabel$product${current == null ? '' : '\nStock actuel : ${_formatQuantity(current)}\nAprès mouvement : $afterLabel'}\n\nAucun achat ni coût ne sera créé. Vérifiez la quantité et le produit avant l’enregistrement.';
    }
    return '$kind\n$quantity $unit $product\nPrix unitaire : $price FCFA\nTotal : $total FCFA\n\nVérifiez les informations et le montant réglé avant l’enregistrement.';
  }

  Future<void> _confirmSalePayment(Map<String, dynamic> proposal) async {
    final candidates = (proposal['candidates'] as List? ?? const [])
        .cast<Map<String, dynamic>>();
    if (candidates.isEmpty) {
      setState(
        () => _error = (proposal['ambiguities'] as List? ?? const []).join(' '),
      );
      return;
    }
    var selected =
        candidates.any(
          (candidate) => candidate['sale_id'] == proposal['sale_id'],
        )
        ? proposal['sale_id'] as String
        : candidates.first['sale_id'] as String;
    final initial = (proposal['amount_paid'] as num?)?.toInt();
    var amountText = initial?.toString() ?? '';
    var paymentError = '';
    final amountController = TextEditingController(text: amountText);
    final confirmed = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) {
          final sale = candidates.firstWhere(
            (candidate) => candidate['sale_id'] == selected,
          );
          final balance = (sale['balance_due'] as num).toInt();
          return AlertDialog(
            title: const Text('Confirmer le règlement client'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (candidates.length > 1)
                  DropdownButtonFormField<String>(
                    initialValue: selected,
                    decoration: const InputDecoration(
                      labelText: 'Vente concernée',
                    ),
                    items: candidates
                        .map(
                          (candidate) => DropdownMenuItem<String>(
                            value: candidate['sale_id'] as String,
                            child: Text(
                              '${candidate['customer_name'] ?? 'Client'} · ${candidate['products']} · ${candidate['balance_due']} F',
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        )
                        .toList(),
                    onChanged: (value) {
                      if (value != null) setDialogState(() => selected = value);
                    },
                  )
                else
                  Text(
                    '${sale['customer_name'] ?? 'Client'} · ${sale['products']}',
                  ),
                const SizedBox(height: 10),
                Text('Total de la vente : ${sale['total']} FCFA'),
                Text('Déjà encaissé : ${sale['amount_paid']} FCFA'),
                Text('Solde restant : $balance FCFA'),
                TextField(
                  keyboardType: TextInputType.number,
                  onChanged: (value) => setDialogState(() {
                    amountText = value;
                    paymentError = '';
                  }),
                  controller: amountController,
                  decoration: InputDecoration(
                    labelText: 'Montant reçu maintenant (FCFA)',
                    hintText: 'Jusqu’à $balance FCFA',
                    errorText: paymentError.isEmpty ? null : paymentError,
                  ),
                ),
                if ((proposal['ambiguities'] as List? ?? const []).isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(
                      (proposal['ambiguities'] as List).join(' '),
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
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
                  final amount = int.tryParse(amountText.trim());
                  if (amount == null || amount <= 0 || amount > balance) {
                    setDialogState(
                      () => paymentError =
                          'Saisissez un montant de 1 à $balance FCFA.',
                    );
                    return;
                  }
                  Navigator.pop(dialogContext, {
                    'sale_id': selected,
                    'amount': amount,
                  });
                },
                child: const Text('Vérifier et enregistrer'),
              ),
            ],
          );
        },
      ),
    );
    await _disposeDialogControllers([amountController]);
    if (confirmed == null) return;
    setState(() => _saving = true);
    try {
      final response = await _send(
        'POST',
        '/api/v1/assistant/confirm',
        body: {
          'operation_type': 'sale_payment',
          'sale_payment': {
            'sale_id': confirmed['sale_id'],
            'operation_id': _confirmationOperationId ??= _uuid.v4(),
            'amount': confirmed['amount'],
            'payment_method': 'cash',
            'note': 'Règlement client enregistré par VIGIE',
          },
        },
      );
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw StateError(_errorMessage(response));
      }
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Règlement enregistré; solde client mis à jour.'),
          ),
        );
        await _completeProposal('Règlement enregistré et solde mis à jour.');
      }
    } catch (error) {
      if (mounted) {
        setState(
          () => _error = error.toString().replaceFirst('Bad state: ', ''),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  String _formatQuantity(double value) => value
      .toStringAsFixed(3)
      .replaceFirst(RegExp(r'0+$'), '')
      .replaceFirst(RegExp(r'\.$'), '');

  @override
  void dispose() {
    _text.dispose();
    _composerFocus.dispose();
    _scrollController.dispose();
    if (_listening || _speech.isListening) _speech.stop();
    if (_ownsHttpClient) _httpClient.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => PopScope<bool>(
    canPop: !_savedAny || _allowSavedPop,
    onPopInvokedWithResult: (didPop, _) {
      if (!didPop && _savedAny && !_allowSavedPop) {
        setState(() => _allowSavedPop = true);
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) Navigator.of(context).pop(true);
        });
      }
    },
    child: Scaffold(
      appBar: AppBar(
        leading: IconButton(
          tooltip: 'Retour',
          onPressed: () => Navigator.of(context).pop(_savedAny),
          icon: const Icon(Icons.arrow_back),
        ),
        title: const Text('VIGIE'),
        actions: [
          IconButton(
            tooltip: 'Historique des conversations',
            onPressed: widget.historyStore == null ? null : _showHistory,
            icon: const Icon(Icons.history),
          ),
          IconButton(
            tooltip: 'Nouvelle conversation',
            onPressed: _parsing || _saving ? null : _newConversationWithCheck,
            icon: const Icon(Icons.add_comment_outlined),
          ),
        ],
      ),
      body: Column(
        children: [
          Material(
            color: Theme.of(context).colorScheme.secondaryContainer,
            child: const Padding(
              padding: EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.info_outline, size: 19),
                  SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Mode local : VIGIE reconnaît certaines opérations commerciales avec des règles définies. Elle ne répond pas encore aux questions générales et chaque message est analysé séparément. Aucune opération n’est enregistrée sans votre confirmation.',
                      style: TextStyle(fontSize: 12.5, height: 1.35),
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (_loadingProducts) const LinearProgressIndicator(minHeight: 2),
          Expanded(
            child: _chatMessages.isEmpty
                ? _buildWelcome(context)
                : ListView.builder(
                    controller: _scrollController,
                    padding: const EdgeInsets.fromLTRB(16, 14, 16, 20),
                    itemCount: _chatMessages.length + (_parsing ? 1 : 0),
                    itemBuilder: (context, index) {
                      if (index == _chatMessages.length) {
                        return const Align(
                          alignment: Alignment.centerLeft,
                          child: Padding(
                            padding: EdgeInsets.symmetric(vertical: 12),
                            child: SizedBox(
                              width: 22,
                              height: 22,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            ),
                          ),
                        );
                      }
                      return _buildConversationMessage(_chatMessages[index]);
                    },
                  ),
          ),
          if (_error != null)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              child: Text(
                _error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(
                    child: TextField(
                      controller: _text,
                      focusNode: _composerFocus,
                      enabled: !_parsing && !_saving && !_loadingProducts,
                      minLines: 1,
                      maxLines: 4,
                      maxLength: 1000,
                      textCapitalization: TextCapitalization.sentences,
                      textInputAction: TextInputAction.send,
                      onSubmitted: (_) => _sendChatMessage(),
                      onChanged: (_) {
                        if (_error != null) setState(() => _error = null);
                      },
                      decoration: InputDecoration(
                        hintText: 'Écrivez votre demande à VIGIE…',
                        counterText: '',
                        filled: true,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(24),
                          borderSide: BorderSide.none,
                        ),
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 18,
                          vertical: 12,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 4),
                  IconButton.filledTonal(
                    tooltip: _listening ? 'Arrêter la dictée' : 'Dicter',
                    onPressed: _parsing || _saving || _loadingProducts
                        ? null
                        : _toggleDictation,
                    icon: Icon(_listening ? Icons.mic : Icons.mic_none),
                  ),
                  const SizedBox(width: 4),
                  IconButton.filled(
                    tooltip: 'Envoyer',
                    onPressed: _parsing || _saving || _loadingProducts
                        ? null
                        : _sendChatMessage,
                    icon: const Icon(Icons.send),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    ),
  );

  Widget _buildWelcome(BuildContext context) => Center(
    child: SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircleAvatar(
              radius: 34,
              backgroundColor: Theme.of(context).colorScheme.primaryContainer,
              child: Icon(
                Icons.auto_awesome,
                size: 34,
                color: Theme.of(context).colorScheme.primary,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'Comment puis-je vous aider ?',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 8),
            const Text(
              'Décrivez une vente, un achat, une dépense ou un mouvement de stock. Vous pourrez vérifier et corriger la proposition avant de l’enregistrer.',
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 18),
            Wrap(
              alignment: WrapAlignment.center,
              spacing: 8,
              runSpacing: 8,
              children:
                  [
                        'J’ai vendu 3 sacs de riz à 25 000 F chacun',
                        'Ajoute 5 sacs de riz au stock',
                        'J’ai acheté 2 cartons d’huile à 18 000 F',
                      ]
                      .map(
                        (example) => ActionChip(
                          label: Text(example),
                          onPressed: _parsing || _loadingProducts
                              ? null
                              : () {
                                  _text.text = example;
                                  _composerFocus.requestFocus();
                                },
                        ),
                      )
                      .toList(),
            ),
          ],
        ),
      ),
    ),
  );

  Widget _buildProposal(Map<String, dynamic> proposal) {
    final type = proposal['type']?.toString() ?? 'unknown';
    final hasProduct =
        type == 'sale' || type == 'purchase' || type == 'stock_adjust';
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Proposition à vérifier',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 12),
            Text(_summary(proposal)),
            if ((proposal['ambiguities'] as List?)?.isNotEmpty == true) ...[
              const SizedBox(height: 10),
              for (final issue in proposal['ambiguities'] as List)
                Text(
                  '• $issue',
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
            ],
            if (hasProduct) ...[
              const SizedBox(height: 16),
              DropdownButtonFormField<String>(
                initialValue: _selectedProductId,
                decoration: const InputDecoration(
                  labelText: 'Fiche produit du catalogue',
                ),
                items: [
                  for (final product in _products)
                    DropdownMenuItem(
                      value: product['id'] as String,
                      child: Text('${product['name']} — ${product['unit']}'),
                    ),
                ],
                onChanged: (value) => setState(() {
                  _selectedProductId = value;
                  _productSelectedExplicitly = value != null;
                }),
              ),
              TextButton.icon(
                onPressed: _createProduct,
                icon: const Icon(Icons.add_box_outlined),
                label: const Text('Ajouter une fiche au catalogue'),
              ),
            ],
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: _saving || type == 'unknown' ? null : _confirm,
                icon: const Icon(Icons.check),
                label: Text(
                  _saving
                      ? 'Enregistrement…'
                      : type == 'stock_adjust'
                      ? 'Vérifier et mettre à jour le stock'
                      : 'Vérifier et enregistrer',
                ),
              ),
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                TextButton.icon(
                  onPressed: _saving ? null : _reformulateProposal,
                  icon: const Icon(Icons.edit_outlined),
                  label: const Text('Reformuler'),
                ),
                TextButton.icon(
                  onPressed: _saving ? null : _cancelProposal,
                  icon: const Icon(Icons.close),
                  label: const Text('Annuler la proposition'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
