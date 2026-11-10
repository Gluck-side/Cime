import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gluck_one_app/marketplace_page.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  testWidgets('basic users can browse products and services only', (
    tester,
  ) async {
    final requests = <http.Request>[];
    final client = MockClient((request) async {
      requests.add(request);
      if (request.url.path.endsWith('/listings')) {
        final kind = request.url.queryParameters['listing_kind'];
        final listing = kind == 'product'
            ? {
                'id': 'listing-rice',
                'title': 'Riz local',
                'price': 25000,
                'currency_code': 'XOF',
                'unit': 'sac',
                'status': 'active',
                'seller_name': 'Commerce A',
              }
            : {
                'id': 'listing-delivery',
                'title': 'Livraison express',
                'price': 5000,
                'currency_code': 'XOF',
                'unit': 'course',
                'status': 'active',
                'seller_name': 'Transport B',
              };
        return http.Response(jsonEncode([listing]), 200);
      }
      if (request.url.path.endsWith('/conversations')) {
        return http.Response('[]', 200);
      }
      return http.Response('Not found', 404);
    });
    addTearDown(client.close);

    await tester.pumpWidget(
      MaterialApp(
        home: MarketplacePage(
          apiBase: 'https://api.example.test',
          workspaceId: 'workspace-basic',
          accessToken: 'access-test',
          canManageListings: false,
          canManageDirectory: false,
          workspaceName: 'Commerce A',
          httpClient: client,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Riz local'), findsOneWidget);
    expect(find.text('Mes annonces'), findsNothing);
    expect(find.text('Clients'), findsNothing);

    await tester.tap(find.widgetWithText(ChoiceChip, 'Prestations'));
    await tester.pumpAndSettle();
    expect(find.text('Livraison express'), findsOneWidget);

    expect(requests, hasLength(3));
    expect(
      requests.every(
        (request) =>
            request.headers['Authorization'] == 'Bearer access-test' &&
            request.headers['X-Workspace-ID'] == 'workspace-basic',
      ),
      isTrue,
    );
    expect(
      requests.map((request) => request.url.queryParameters['listing_kind']),
      containsAll(['product', 'service']),
    );
  });
}
