import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gluck_one_app/l10n/generated/app_localizations.dart';
import 'package:gluck_one_app/main.dart';
import 'package:gluck_one_app/quick_entry_page.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  testWidgets('dashboard request reaches VIGIE and requires confirmation', (
    tester,
  ) async {
    final requests = <http.Request>[];
    const productId = 'rice-product-id';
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
              'stock_quantity': 12,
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
              'product_id': productId,
              'product': 'Riz',
              'quantity': '3',
              'unit': 'sac',
              'unit_price': 25000,
              'total': 75000,
              'amount_paid': 75000,
              'confidence': 0.95,
              'ambiguities': <String>[],
            },
            'saved': false,
            'message': 'Vérifiez la proposition. Rien n’a été enregistré.',
            'assistant': {
              'name': 'VIGIE',
              'provider': 'local_rules',
              'external': false,
            },
          }),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }
      if (request.method == 'POST' && request.url.path.endsWith('/confirm')) {
        return http.Response('{"type":"sale"}', 200);
      }
      return http.Response('Not found', 404);
    });
    addTearDown(client.close);

    bool? returnedSaved;
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('fr'),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        home: Builder(
          builder: (context) => Scaffold(
            body: DashboardPage(
              summaryFuture: Future.value({}),
              pendingCountFuture: Future.value(0),
              productsFuture: Future.value([]),
              onOpenVigie: (text) {
                Navigator.of(context)
                    .push<bool>(
                      MaterialPageRoute(
                        builder: (_) => QuickEntryPage(
                          apiBase: 'https://api.example.test',
                          workspaceId: 'workspace-test',
                          accessToken: 'test-access-token',
                          initialText: text,
                          httpClient: client,
                        ),
                      ),
                    )
                    .then((saved) => returnedSaved = saved);
              },
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    const requestText = 'J’ai vendu 3 sacs de riz à 25 000 F chacun';
    await tester.enterText(find.byType(TextField).first, requestText);
    await tester.tap(find.widgetWithText(FilledButton, 'VIGIE'));
    await tester.pumpAndSettle();
    expect(find.text(requestText), findsNWidgets(2));

    await tester.tap(find.byTooltip('Envoyer'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Total : 75000 FCFA'), findsOneWidget);
    expect(
      requests.any((request) => request.url.path.endsWith('/confirm')),
      isFalse,
    );

    final confirm = find.text('Vérifier et enregistrer');
    await tester.ensureVisible(confirm);
    await tester.tap(confirm);
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Enregistrer'));
    await tester.pumpAndSettle();

    final confirmation = requests.singleWhere(
      (request) => request.url.path.endsWith('/confirm'),
    );
    final body = jsonDecode(confirmation.body) as Map<String, dynamic>;
    expect(body['operation_type'], 'sale');
    expect((body['sale'] as Map<String, dynamic>)['operation_id'], isNotEmpty);
    expect(
      find.text('Opération enregistrée après confirmation.'),
      findsOneWidget,
    );

    await tester.tap(find.byTooltip('Retour'));
    await tester.pumpAndSettle();
    expect(returnedSaved, isTrue);
  });
}
