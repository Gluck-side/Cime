import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gluck_one_app/domain_tools_page.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  testWidgets('loads a domain catalog and posts a validated record',
      (tester) async {
    Map<String, dynamic>? submitted;
    var filteredRequestSeen = false;
    final client = MockClient((request) async {
      expect(request.headers['authorization'], 'Bearer test-access-token');
      expect(request.headers['x-workspace-id'], 'workspace-1');
      if (request.url.path == '/api/v1/domain/catalog') {
        return http.Response(
          jsonEncode({
            'workspace_id': 'workspace-1',
            'domain': 'family',
            'label': 'Famille',
            'description': 'Budgets et tâches du foyer.',
            'modules': [
              {
                'code': 'budget',
                'label': 'Budget familial',
                'schema': {
                  'type': 'object',
                  'required': ['category', 'planned_amount'],
                  'properties': {
                    'category': {
                      'type': 'string',
                      'enum': ['shopping', 'care'],
                      'title': 'Category',
                    },
                    'planned_amount': {
                      'type': 'integer',
                      'minimum': 0,
                      'title': 'Planned Amount',
                    },
                    'currency_code': {
                      'type': 'string',
                      'default': 'XOF',
                      'title': 'Currency Code',
                    },
                  },
                },
              },
            ],
          }),
          200,
        );
      }
      if (request.url.path == '/api/v1/domain/records' &&
          request.method == 'GET') {
        filteredRequestSeen =
            request.url.queryParameters['record_type'] == 'budget';
        if (!filteredRequestSeen) return http.Response('[]', 200);
        return http.Response(
          jsonEncode([
            {
              'id': 'record-1',
              'record_type': 'budget',
              'title': 'Courses de novembre',
              'revision': 1,
              'data': {'category': 'shopping', 'planned_amount': 12000},
            },
          ]),
          200,
        );
      }
      if (request.url.path == '/api/v1/domain/records' &&
          request.method == 'POST') {
        submitted = jsonDecode(request.body) as Map<String, dynamic>;
        return http.Response(
          jsonEncode({
            'id': 'record-2',
            'record_type': 'budget',
            'title': submitted!['title'],
            'revision': 1,
            'data': submitted!['data'],
          }),
          201,
        );
      }
      return http.Response('Unexpected request', 500);
    });

    await tester.pumpWidget(MaterialApp(
      home: DomainToolsPage(
        apiBase: 'https://api.test',
        workspaceId: 'workspace-1',
        accessToken: 'test-access-token',
        canWrite: true,
        client: client,
      ),
    ));
    await tester.pumpAndSettle();

    expect(find.text('Famille'), findsOneWidget);
    expect(find.text('Aucune fiche pour le moment.'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('domain-record-type-filter')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Budget familial').last);
    await tester.pumpAndSettle();

    expect(filteredRequestSeen, isTrue);
    expect(find.text('Courses de novembre'), findsOneWidget);
    await tester.tap(find.text('Ajouter une fiche'));
    await tester.pumpAndSettle();
    await tester.enterText(
        find.byKey(const ValueKey('domain-record-title')), 'Budget du mois');
    await tester.tap(find.byKey(const ValueKey('domain-field-category')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Courses').last);
    await tester.pumpAndSettle();
    await tester.enterText(
        find.byKey(const ValueKey('domain-field-planned_amount')), '18000');
    await tester.tap(find.text('Enregistrer'));
    await tester.pumpAndSettle();

    expect(submitted, isNotNull);
    expect(submitted!['record_type'], 'budget');
    expect(submitted!['title'], 'Budget du mois');
    expect(submitted!['data'], {
      'category': 'shopping',
      'planned_amount': 18000,
      'currency_code': 'XOF',
    });
    expect(submitted!['idempotency_key'], isNotEmpty);
    client.close();
  });
}
