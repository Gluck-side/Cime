import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gluck_one_app/quick_entry_page.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

class _MemoryVigieHistory implements VigieConversationHistory {
  final conversations = <Map<String, Object?>>[];
  final messages = <Map<String, Object?>>[];

  @override
  Future<void> createConversation({
    required String id,
    required String title,
    required String createdAt,
  }) async {
    conversations.add({
      'id': id,
      'title': title,
      'created_at': createdAt,
      'updated_at': createdAt,
    });
  }

  @override
  Future<void> touchConversation({
    required String id,
    required String updatedAt,
  }) async {
    final conversation = conversations.singleWhere((item) => item['id'] == id);
    conversation['updated_at'] = updatedAt;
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
  }) async {
    messages.add({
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
  Future<List<Map<String, Object?>>> listConversations() async =>
      conversations.reversed.toList();

  @override
  Future<List<Map<String, Object?>>> listMessages(
    String conversationId,
  ) async => messages
      .where((message) => message['conversation_id'] == conversationId)
      .toList();

  @override
  Future<void> updateMessage({
    required String id,
    required String status,
    String? metadataJson,
  }) async {
    final message = messages.singleWhere((item) => item['id'] == id);
    message['status'] = status;
    if (metadataJson != null) message['metadata_json'] = metadataJson;
  }
}

void main() {
  testWidgets('VIGIE composer fits phone and Windows desktop layouts', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 800);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final client = MockClient((request) async => http.Response('[]', 200));
    addTearDown(client.close);

    await tester.pumpWidget(
      MaterialApp(
        home: QuickEntryPage(
          apiBase: 'https://api.example.test',
          workspaceId: 'workspace-test',
          accessToken: 'test-token',
          httpClient: client,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(TextField), findsOneWidget);
    expect(find.byTooltip('Envoyer'), findsOneWidget);
    expect(tester.takeException(), isNull);

    tester.view.physicalSize = const Size(1366, 768);
    await tester.pumpAndSettle();
    expect(find.byType(TextField), findsOneWidget);
    expect(find.byTooltip('Envoyer'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Windows VIGIE explains when French speech is unavailable', (
    tester,
  ) async {
    const speechChannel = MethodChannel('plugin.csdcorp.com/speech_to_text');
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(speechChannel, (call) async {
          if (call.method == 'initialize') return true;
          if (call.method == 'locales') {
            return [
              'en-US:English (United States)',
              'en-GB:English (United Kingdom)',
            ];
          }
          return null;
        });
    addTearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(speechChannel, null);
    });
    final client = MockClient((request) async => http.Response('[]', 200));
    addTearDown(client.close);

    await tester.pumpWidget(
      MaterialApp(
        home: QuickEntryPage(
          apiBase: 'https://api.example.test',
          workspaceId: 'workspace-test',
          accessToken: 'test-token',
          httpClient: client,
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Dicter'));
    await tester.pumpAndSettle();

    expect(
      find.textContaining('La dictée en français n’est pas disponible'),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
    debugDefaultTargetPlatformOverride = null;
  });

  testWidgets('VIGIE starts new chats and resumes the saved history', (
    tester,
  ) async {
    final history = _MemoryVigieHistory();
    var parseCount = 0;
    final client = MockClient((request) async {
      if (request.method == 'GET' && request.url.path.endsWith('/products')) {
        return http.Response('[]', 200);
      }
      if (request.method == 'POST' && request.url.path.endsWith('/parse')) {
        parseCount++;
        return http.Response(
          jsonEncode({
            'proposal': {
              'type': 'unknown',
              'product_id': null,
              'product': null,
              'quantity': '1',
              'unit': null,
              'unit_price': null,
              'total': null,
              'amount_paid': null,
              'confidence': 0.2,
              'ambiguities': ['Demande non reconnue.'],
            },
            'saved': false,
            'assistant': {
              'name': 'VIGIE',
              'provider': 'local_rules',
              'external': false,
            },
          }),
          200,
        );
      }
      return http.Response('Not found', 404);
    });
    addTearDown(client.close);

    await tester.pumpWidget(
      MaterialApp(
        home: QuickEntryPage(
          apiBase: 'https://api.example.test',
          workspaceId: 'workspace-test',
          accessToken: 'test-token',
          initialText: 'Explique mes ventes',
          httpClient: client,
          historyStore: history,
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Envoyer'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Je n’ai pas reconnu'), findsOneWidget);
    expect(history.conversations, hasLength(1));
    expect(history.messages, hasLength(2));

    await tester.tap(find.byTooltip('Nouvelle conversation'));
    await tester.pumpAndSettle();
    expect(find.text('Comment puis-je vous aider ?'), findsOneWidget);
    await tester.enterText(find.byType(TextField).last, 'Demande de suivi');
    await tester.tap(find.byTooltip('Historique des conversations'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Explique mes ventes'));
    await tester.pumpAndSettle();
    expect(find.text('Explique mes ventes'), findsOneWidget);

    await tester.enterText(find.byType(TextField).last, 'Une autre demande');
    await tester.tap(find.byTooltip('Envoyer'));
    await tester.pumpAndSettle();
    expect(parseCount, 2);
    expect(history.messages, hasLength(4));
    expect(
      history.messages.last['conversation_id'],
      history.messages.first['conversation_id'],
    );
  });

  testWidgets('VIGIE lets the user reformulate or cancel a proposal', (
    tester,
  ) async {
    var parses = 0;
    final client = MockClient((request) async {
      if (request.method == 'GET' && request.url.path.endsWith('/products')) {
        return http.Response(
          jsonEncode([
            {
              'id': 'rice-product',
              'name': 'Riz',
              'unit': 'sac',
              'retail_price': 25000,
              'purchase_price': 18000,
              'stock_quantity': 12,
            },
          ]),
          200,
        );
      }
      if (request.method == 'POST' && request.url.path.endsWith('/parse')) {
        parses++;
        return http.Response(
          jsonEncode({
            'proposal': {
              'type': 'sale',
              'product_id': 'rice-product',
              'product': 'Riz',
              'quantity': parses == 1 ? '2' : '3',
              'unit': 'sac',
              'unit_price': 25000,
              'total': parses == 1 ? 50000 : 75000,
              'amount_paid': parses == 1 ? 50000 : 75000,
              'confidence': 0.95,
              'ambiguities': <String>[],
            },
            'saved': false,
            'assistant': {
              'name': 'VIGIE',
              'provider': 'local_rules',
              'external': false,
            },
          }),
          200,
        );
      }
      return http.Response('Not found', 404);
    });
    addTearDown(client.close);
    final history = _MemoryVigieHistory();

    await tester.pumpWidget(
      MaterialApp(
        home: QuickEntryPage(
          apiBase: 'https://api.example.test',
          workspaceId: 'workspace-test',
          accessToken: 'test-token',
          initialText: 'J’ai vendu 2 sacs de riz',
          httpClient: client,
          historyStore: history,
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Envoyer'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Reformuler'));
    await tester.pumpAndSettle();
    expect(
      tester.widget<TextField>(find.byType(TextField).last).controller!.text,
      'J’ai vendu 2 sacs de riz',
    );

    await tester.enterText(
      find.byType(TextField).last,
      'J’ai vendu 3 sacs de riz',
    );
    await tester.tap(find.byTooltip('Envoyer'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Total : 75000 FCFA'), findsOneWidget);
    await tester.tap(find.text('Annuler la proposition'));
    await tester.pumpAndSettle();

    expect(find.text('Proposition annulée'), findsOneWidget);
    expect(
      history.messages.any((message) => message['status'] == 'cancelled'),
      isTrue,
    );
  });

  testWidgets('purchase and expense proposals are editable before saving', (
    tester,
  ) async {
    final confirmations = <Map<String, dynamic>>[];
    final client = MockClient((request) async {
      if (request.method == 'GET' && request.url.path.endsWith('/products')) {
        return http.Response(
          jsonEncode([
            {
              'id': 'rice-product',
              'name': 'Riz',
              'unit': 'sac',
              'retail_price': 25000,
              'purchase_price': 18000,
              'stock_quantity': 12,
            },
          ]),
          200,
        );
      }
      if (request.method == 'POST' && request.url.path.endsWith('/parse')) {
        final text = (jsonDecode(request.body) as Map)['text'].toString();
        final isPurchase = text.toLowerCase().contains('achat');
        return http.Response(
          jsonEncode({
            'proposal': isPurchase
                ? {
                    'type': 'purchase',
                    'product_id': 'rice-product',
                    'product': 'Riz',
                    'quantity': '2',
                    'unit': 'sac',
                    'unit_price': 18000,
                    'total': 36000,
                    'amount_paid': null,
                    'confidence': 0.9,
                    'ambiguities': <String>[],
                  }
                : {
                    'type': 'expense',
                    'product_id': null,
                    'product': 'Transport',
                    'quantity': '1',
                    'unit': null,
                    'unit_price': null,
                    'total': 10000,
                    'amount_paid': null,
                    'confidence': 0.9,
                    'ambiguities': <String>[],
                  },
            'saved': false,
            'assistant': {
              'name': 'VIGIE',
              'provider': 'local_rules',
              'external': false,
            },
          }),
          200,
        );
      }
      if (request.method == 'POST' && request.url.path.endsWith('/confirm')) {
        confirmations.add(
          (jsonDecode(request.body) as Map).cast<String, dynamic>(),
        );
        return http.Response('{"type":"ok"}', 200);
      }
      return http.Response('Not found', 404);
    });
    addTearDown(client.close);

    await tester.pumpWidget(
      MaterialApp(
        home: QuickEntryPage(
          apiBase: 'https://api.example.test',
          workspaceId: 'workspace-test',
          accessToken: 'test-token',
          initialText: 'J’ai fait un achat de 2 sacs de riz',
          httpClient: client,
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Envoyer'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Vérifier et enregistrer'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.byWidgetPredicate(
          (widget) =>
              widget is TextField && widget.decoration?.labelText == 'Quantité',
        ),
      ),
      '3',
    );
    await tester.enterText(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.byWidgetPredicate(
          (widget) =>
              widget is TextField &&
              widget.decoration?.labelText == 'Coût unitaire d’achat (FCFA)',
        ),
      ),
      '20000',
    );
    await tester.enterText(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.byWidgetPredicate(
          (widget) =>
              widget is TextField &&
              widget.decoration?.labelText == 'Montant réellement payé (FCFA)',
        ),
      ),
      '35000',
    );
    await tester.tap(find.widgetWithText(FilledButton, 'Enregistrer'));
    await tester.pumpAndSettle();
    final purchase = confirmations.single['purchase'] as Map<String, dynamic>;
    expect(purchase['amount_paid'], 35000);
    expect((purchase['items'] as List).single['quantity'], '3.0');
    expect((purchase['items'] as List).single['unit_cost'], 20000);

    await tester.enterText(
      find.byType(TextField).last,
      'J’ai payé le transport',
    );
    await tester.testTextInput.receiveAction(TextInputAction.send);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Vérifier et enregistrer'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.byWidgetPredicate(
          (widget) =>
              widget is TextField &&
              widget.decoration?.labelText == 'Motif ou libellé de la dépense',
        ),
      ),
      'Carburant',
    );
    await tester.enterText(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.byWidgetPredicate(
          (widget) =>
              widget is TextField &&
              widget.decoration?.labelText == 'Montant de la dépense (FCFA)',
        ),
      ),
      '12000',
    );
    await tester.tap(find.widgetWithText(FilledButton, 'Enregistrer'));
    await tester.pumpAndSettle();
    final expense = confirmations.last['expense'] as Map<String, dynamic>;
    expect(expense['label'], 'Carburant');
    expect(expense['amount'], 12000);
  });

  testWidgets('stock entry is previewed and only saved after confirmation', (
    tester,
  ) async {
    final requests = <http.Request>[];
    const productId = 'f18c0e3a-09f9-4abe-8c69-1e3df12c83a0';
    final client = MockClient((request) async {
      requests.add(request);
      if (request.method == 'GET' && request.url.path.endsWith('/products')) {
        return http.Response(
          jsonEncode([
            {
              'id': productId,
              'name': 'Riz',
              'unit': 'sac',
              'retail_price': 25000,
              'purchase_price': 18000,
              'stock_quantity': 20,
            },
          ]),
          200,
        );
      }
      if (request.method == 'POST' && request.url.path.endsWith('/parse')) {
        return http.Response(
          jsonEncode({
            'proposal': {
              'type': 'stock_adjust',
              'product_id': productId,
              'product': 'Riz',
              'quantity': '5',
              'unit': 'sac',
              'unit_price': null,
              'total': null,
              'confidence': 0.95,
              'ambiguities': <String>[],
            },
            'saved': false,
          }),
          200,
        );
      }
      if (request.method == 'POST' && request.url.path.endsWith('/confirm')) {
        return http.Response('{"type":"stock_adjust"}', 200);
      }
      return http.Response('Not found', 404);
    });
    addTearDown(client.close);

    await tester.pumpWidget(
      MaterialApp(
        home: QuickEntryPage(
          apiBase: 'https://api.example.test',
          workspaceId: 'workspace-basic',
          accessToken: 'access-test',
          httpClient: client,
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byType(TextField).first,
      'Ajoute 5 sacs de riz au stock.',
    );
    await tester.tap(find.byTooltip('Envoyer'));
    await tester.pumpAndSettle();

    expect(find.textContaining('Entrée de stock'), findsOneWidget);
    expect(find.textContaining('Stock actuel : 20'), findsOneWidget);
    expect(find.textContaining('Après mouvement : 25'), findsOneWidget);
    expect(
      requests.any((request) => request.url.path.endsWith('/confirm')),
      isFalse,
    );

    final confirmButton = find.text('Vérifier et mettre à jour le stock');
    await tester.ensureVisible(confirmButton);
    await tester.pumpAndSettle();
    await tester.tap(confirmButton);
    await tester.pumpAndSettle();
    expect(find.text('Confirmer le mouvement de stock'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.byType(TextField),
      ),
      findsOneWidget,
    );
    await tester.enterText(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.byWidgetPredicate(
          (widget) =>
              widget is TextField &&
              widget.decoration?.labelText == 'Quantité à ajouter ou retirer',
        ),
      ),
      '7',
    );
    await tester.tap(find.text('Enregistrer le mouvement'));
    await tester.pumpAndSettle();

    expect(
      requests.map((request) => request.url.path),
      contains('/api/v1/assistant/confirm'),
    );
    final confirmation = requests.singleWhere(
      (request) => request.url.path.endsWith('/confirm'),
    );
    final body = jsonDecode(confirmation.body) as Map<String, dynamic>;
    expect(body['operation_type'], 'stock_adjust');
    expect(
      (body['stock_adjustment'] as Map<String, dynamic>)['quantity_delta'],
      '7.0',
    );
    expect(confirmation.headers['X-Workspace-ID'], 'workspace-basic');
  });

  testWidgets(
    'VIGIE proposes and explicitly confirms a customer debt payment',
    (tester) async {
      final requests = <http.Request>[];
      final client = MockClient((request) async {
        requests.add(request);
        if (request.method == 'POST' && request.url.path.endsWith('/parse')) {
          return http.Response(
            jsonEncode({
              'proposal': {
                'type': 'sale_payment',
                'sale_id': 'sale-aminata',
                'customer_name': 'Aminata',
                'product': 'Riz',
                'total': 150000,
                'amount_paid': 50000,
                'balance_due': 50000,
                'candidates': [
                  {
                    'sale_id': 'sale-aminata',
                    'customer_name': 'Aminata',
                    'products': 'Riz',
                    'total': 150000,
                    'amount_paid': 100000,
                    'balance_due': 50000,
                  },
                ],
                'confidence': 0.95,
                'ambiguities': <String>[],
              },
              'saved': false,
              'message': 'Rien enregistre.',
              'assistant': {
                'name': 'VIGIE',
                'provider': 'local_rules',
                'external': false,
              },
            }),
            200,
          );
        }
        if (request.method == 'POST' && request.url.path.endsWith('/confirm')) {
          return http.Response('{"type":"sale_payment"}', 200);
        }
        return http.Response('[]', 200);
      });
      addTearDown(client.close);

      await tester.pumpWidget(
        MaterialApp(
          home: QuickEntryPage(
            apiBase: 'https://api.example.test',
            workspaceId: 'workspace-basic',
            accessToken: 'access-test',
            httpClient: client,
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byType(TextField).first,
        'Le client doit 50 000 et vient de régler sa dette',
      );
      await tester.tap(find.byTooltip('Envoyer'));
      await tester.pumpAndSettle();

      expect(
        requests.map((request) => request.url.path),
        contains('/api/v1/assistant/parse'),
      );
      expect(find.text('Proposition à vérifier'), findsOneWidget);
      expect(
        requests.any((request) => request.url.path.endsWith('/confirm')),
        isFalse,
        reason: 'La proposition de dette ne doit rien enregistrer seule.',
      );
      await tester.tap(find.text('Vérifier et enregistrer'));
      await tester.pumpAndSettle();
      expect(find.text('Confirmer le règlement client'), findsOneWidget);
      expect(find.text('Solde restant : 50000 FCFA'), findsOneWidget);
      await tester.tap(find.text('Vérifier et enregistrer').last);
      await tester.pumpAndSettle();

      final confirmation = requests.singleWhere(
        (request) => request.url.path.endsWith('/confirm'),
      );
      final body = jsonDecode(confirmation.body) as Map<String, dynamic>;
      expect(body['operation_type'], 'sale_payment');
      expect(
        (body['sale_payment'] as Map<String, dynamic>)['sale_id'],
        'sale-aminata',
      );
      expect((body['sale_payment'] as Map<String, dynamic>)['amount'], 50000);
    },
  );

  testWidgets(
    'quick entry requires confirmation and preserves partial payment',
    (tester) async {
      final requests = <http.Request>[];
      final client = MockClient((request) async {
        requests.add(request);
        if (request.method == 'GET' && request.url.path.endsWith('/products')) {
          return http.Response(
            jsonEncode([
              {
                'id': 'product-rice',
                'name': 'Riz',
                'unit': 'sac',
                'retail_price': 25000,
                'purchase_price': 18000,
                'stock_quantity': 20,
              },
            ]),
            200,
          );
        }
        if (request.method == 'POST' && request.url.path.endsWith('/parse')) {
          return http.Response(
            jsonEncode({
              'proposal': {
                'type': 'sale',
                'product_id': 'product-rice',
                'product': 'Riz',
                'quantity': '5',
                'unit': 'sac',
                'unit_price': 25000,
                'total': 125000,
                'confidence': 0.95,
                'ambiguities': <String>[],
              },
              'saved': false,
            }),
            200,
          );
        }
        if (request.method == 'POST' && request.url.path.endsWith('/confirm')) {
          return http.Response('{"type":"sale"}', 200);
        }
        return http.Response('Not found', 404);
      });
      addTearDown(client.close);

      await tester.pumpWidget(
        MaterialApp(
          home: QuickEntryPage(
            apiBase: 'https://api.example.test',
            workspaceId: 'workspace-basic',
            accessToken: 'access-test',
            httpClient: client,
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byType(TextField).first,
        'J’ai vendu 5 sacs de riz à 25 000 francs l’unité.',
      );
      await tester.tap(find.byTooltip('Envoyer'));
      await tester.pumpAndSettle();

      expect(find.textContaining('Total : 125000 FCFA'), findsOneWidget);
      expect(find.textContaining('intégralement en espèces'), findsNothing);
      expect(
        requests.any((request) => request.url.path.endsWith('/confirm')),
        isFalse,
        reason: 'L’analyse seule ne doit pas enregistrer la vente.',
      );

      final confirmButton = find.text('Vérifier et enregistrer');
      await tester.ensureVisible(confirmButton);
      await tester.pumpAndSettle();
      await tester.tap(confirmButton);
      await tester.pumpAndSettle();
      final paidAmountField = find.descendant(
        of: find.byType(AlertDialog),
        matching: find.byWidgetPredicate(
          (widget) =>
              widget is TextField &&
              widget.decoration?.labelText == 'Montant réellement reçu (FCFA)',
        ),
      );
      await tester.enterText(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.byWidgetPredicate(
            (widget) =>
                widget is TextField &&
                widget.decoration?.labelText == 'Quantité',
          ),
        ),
        '6',
      );
      await tester.enterText(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.byWidgetPredicate(
            (widget) =>
                widget is TextField &&
                widget.decoration?.labelText == 'Prix unitaire de vente (FCFA)',
          ),
        ),
        '20000',
      );
      await tester.enterText(paidAmountField, '50000');
      await tester.enterText(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.byWidgetPredicate(
            (widget) =>
                widget is TextField &&
                widget.decoration?.labelText ==
                    'Nom du client (obligatoire si paiement partiel)',
          ),
        ),
        'Aminata',
      );
      await tester.tap(find.widgetWithText(FilledButton, 'Enregistrer'));
      await tester.pumpAndSettle();

      final confirmation = requests.singleWhere(
        (request) => request.url.path.endsWith('/confirm'),
      );
      final body = jsonDecode(confirmation.body) as Map<String, dynamic>;
      expect(body['operation_type'], 'sale');
      final sale = body['sale'] as Map<String, dynamic>;
      expect(sale['amount_paid'], 50000);
      expect((sale['items'] as List).single['quantity'], '6.0');
      expect((sale['items'] as List).single['unit_price'], 20000);
      expect(
        (body['sale'] as Map<String, dynamic>)['customer_name'],
        'Aminata',
      );
      expect((body['sale'] as Map<String, dynamic>)['due_date'], isNotNull);
      expect(confirmation.headers['X-Workspace-ID'], 'workspace-basic');
    },
  );
}
