import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gluck_one_app/quick_entry_page.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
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
      await tester.tap(find.text('Analyser la phrase'));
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
        matching: find.byType(TextField),
      );
      await tester.enterText(paidAmountField, '50000');
      await tester.tap(find.widgetWithText(FilledButton, 'Enregistrer'));
      await tester.pumpAndSettle();

      final confirmation = requests.singleWhere(
        (request) => request.url.path.endsWith('/confirm'),
      );
      final body = jsonDecode(confirmation.body) as Map<String, dynamic>;
      expect(body['operation_type'], 'sale');
      expect((body['sale'] as Map<String, dynamic>)['amount_paid'], 50000);
      expect(confirmation.headers['X-Workspace-ID'], 'workspace-basic');
    },
  );
}
