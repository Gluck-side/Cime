import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:speech_to_text/speech_to_text.dart';
import 'package:uuid/uuid.dart';

class QuickEntryPage extends StatefulWidget {
  const QuickEntryPage({
    required this.apiBase,
    required this.workspaceId,
    required this.accessToken,
    this.httpClient,
    super.key,
  });
  final String apiBase;
  final String workspaceId;
  final String accessToken;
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
  List<Map<String, dynamic>> _products = [];
  Map<String, dynamic>? _proposal;
  String? _selectedProductId;
  bool _productSelectedExplicitly = false;
  String? _error;
  bool _loadingProducts = true;
  bool _parsing = false;
  bool _saving = false;
  bool _listening = false;
  bool _speechAvailable = false;
  String? _frenchLocale;

  String get _base => widget.apiBase.replaceFirst(RegExp(r'/+$'), '');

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

  Future<void> _parse() async {
    final text = _text.text.trim();
    if (text.length < 2) {
      setState(
        () => _error =
            'Décrivez une vente, un achat, une dépense ou un mouvement de stock.',
      );
      return;
    }
    setState(() {
      _parsing = true;
      _error = null;
      _proposal = null;
    });
    try {
      final response = await _send(
        'POST',
        '/api/v1/assistant/parse',
        body: {'text': text},
      );
      if (response.statusCode != 200) throw StateError(_errorMessage(response));
      final data = jsonDecode(response.body) as Map<String, dynamic>;
      final proposal = data['proposal'] as Map<String, dynamic>;
      if (mounted) {
        setState(() {
          _proposal = proposal;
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
      if (mounted) {
        setState(
          () => _error = error.toString().replaceFirst('Bad state: ', ''),
        );
      }
    } finally {
      if (mounted) setState(() => _parsing = false);
    }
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
    if (kind == 'expense' && ((proposal['total'] as num?)?.toInt() ?? 0) <= 0) {
      setState(
        () => _error =
            'Indiquez un montant de dépense valide puis réanalysez la phrase.',
      );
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
      final parsedQuantity =
          double.tryParse(proposal['quantity']?.toString() ?? '') ?? 0;
      if ((kind == 'sale' || kind == 'purchase') &&
          (proposal['unit_price'] == null ||
              ((proposal['total'] as num?)?.toInt() ?? 0) <= 0)) {
        setState(
          () =>
              _error = 'Le prix manque. Corrigez votre phrase puis réessayez.',
        );
        return;
      }
      if (parsedQuantity == 0) {
        setState(
          () => _error =
              'La quantité est absente ou nulle. Corrigez la phrase puis réessayez.',
        );
        return;
      }
      if (kind == 'stock_adjust') {
        final selected = _products.where(
          (item) => item['id']?.toString() == _selectedProductId,
        );
        final current = selected.isEmpty
            ? null
            : double.tryParse(
                selected.first['stock_quantity']?.toString() ?? '',
              );
        if (current != null && current + parsedQuantity < 0) {
          setState(
            () => _error =
                'Cette sortie dépasserait le stock disponible (${current.toStringAsFixed(3)}).',
          );
          return;
        }
      }
    }
    final totalAmount = (proposal['total'] as num?)?.toInt() ?? 0;
    var paidText = '';
    var paymentError = '';
    final confirmedPaidAmount = await showDialog<int>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => AlertDialog(
          title: Text(
            kind == 'stock_adjust'
                ? 'Confirmer le mouvement de stock'
                : 'Confirmer l’opération',
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(_summary(proposal)),
              if (kind == 'sale' || kind == 'purchase') ...[
                const SizedBox(height: 16),
                TextField(
                  keyboardType: TextInputType.number,
                  onChanged: (value) => paidText = value,
                  decoration: InputDecoration(
                    labelText: kind == 'sale'
                        ? 'Montant réellement reçu (FCFA)'
                        : 'Montant réellement payé (FCFA)',
                    hintText: 'Entre 0 et $totalAmount',
                    errorText: paymentError.isEmpty ? null : paymentError,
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
                  final paid = int.tryParse(paidText.trim());
                  if (paid == null || paid < 0 || paid > totalAmount) {
                    setDialogState(
                      () => paymentError =
                          'Saisissez un montant de 0 à $totalAmount FCFA.',
                    );
                    return;
                  }
                  Navigator.pop(dialogContext, paid);
                } else {
                  Navigator.pop(dialogContext, totalAmount);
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
    if (confirmedPaidAmount == null) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final id = _uuid.v4();
      final quantity = proposal['quantity']?.toString() ?? '1';
      final amount = totalAmount;
      final unitPrice = (proposal['unit_price'] as num?)?.toInt() ?? amount;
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
          'label': proposal['product']?.toString().trim().isNotEmpty == true
              ? proposal['product']
              : 'Dépense saisie par commande vocale',
          'amount': amount > 0 ? amount : null,
        };
      } else if (kind == 'stock_adjust') {
        final phrase = _text.text.trim();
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
        Navigator.pop(context, true);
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
      _ => 'Opération',
    };
    final quantity = proposal['quantity']?.toString() ?? '';
    final product = proposal['product']?.toString() ?? '';
    final unit = proposal['unit']?.toString() ?? '';
    final price = proposal['unit_price']?.toString() ?? '—';
    final total = proposal['total']?.toString() ?? '—';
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

  String _formatQuantity(double value) => value
      .toStringAsFixed(3)
      .replaceFirst(RegExp(r'0+$'), '')
      .replaceFirst(RegExp(r'\.$'), '');

  @override
  void initState() {
    super.initState();
    _httpClient = widget.httpClient ?? http.Client();
    _ownsHttpClient = widget.httpClient == null;
    _loadProducts();
  }

  @override
  void dispose() {
    _text.dispose();
    if (_ownsHttpClient) _httpClient.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Saisie rapide')),
    body: _loadingProducts
        ? const Center(child: CircularProgressIndicator())
        : ListView(
            padding: const EdgeInsets.all(16),
            children: [
              const Text(
                'Décrivez une vente, un achat, une dépense ou un mouvement de stock. Exemple : « ajoute 5 sacs de riz au stock ». VIGIE prépare la saisie; vous vérifiez avant de confirmer.',
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _text,
                minLines: 3,
                maxLines: 6,
                maxLength: 1000,
                textCapitalization: TextCapitalization.sentences,
                decoration: InputDecoration(
                  hintText: 'Ex. : Ajoute 5 sacs de riz au stock.',
                  border: const OutlineInputBorder(),
                  suffixIcon: IconButton(
                    onPressed: _toggleDictation,
                    tooltip: _listening
                        ? 'Arrêter la dictée'
                        : 'Dicter en français',
                    icon: Icon(
                      _listening ? Icons.mic : Icons.mic_none,
                      color: _listening ? Colors.red : null,
                    ),
                  ),
                ),
              ),
              Align(
                alignment: Alignment.centerRight,
                child: FilledButton.icon(
                  onPressed: _parsing || _saving ? null : _parse,
                  icon: const Icon(Icons.auto_awesome),
                  label: Text(_parsing ? 'Analyse…' : 'Analyser la phrase'),
                ),
              ),
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    _error!,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ),
              if (_proposal != null) ...[
                const SizedBox(height: 20),
                _buildProposal(_proposal!),
              ],
            ],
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
          ],
        ),
      ),
    );
  }
}
