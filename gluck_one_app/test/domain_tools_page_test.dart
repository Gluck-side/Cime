import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gluck_one_app/domain_tools_page.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  testWidgets('loads a domain catalog and posts a validated record', (
    tester,
  ) async {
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

    await tester.pumpWidget(
      MaterialApp(
        home: DomainToolsPage(
          apiBase: 'https://api.test',
          workspaceId: 'workspace-1',
          accessToken: 'test-access-token',
          canWrite: true,
          client: client,
        ),
      ),
    );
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
      find.byKey(const ValueKey('domain-record-title')),
      'Budget du mois',
    );
    await tester.tap(find.byKey(const ValueKey('domain-field-category')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Courses').last);
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('domain-field-planned_amount')),
      '18000',
    );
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

  testWidgets(
    'records association contributions and displays totals by source',
    (tester) async {
      Map<String, dynamic>? submitted;
      var contributionTotal = 12500;
      final client = MockClient((request) async {
        if (request.url.path == '/api/v1/domain/catalog') {
          return http.Response(
            jsonEncode({
              'workspace_id': 'group-1',
              'domain': 'association',
              'label': 'Association / tontine',
              'description': 'Cotisations et tontines.',
              'modules': [
                {
                  'code': 'contribution',
                  'label': 'Cotisation / revenu du groupe',
                  'schema': {
                    'type': 'object',
                    'required': [
                      'participant_name',
                      'category',
                      'amount',
                      'paid_on',
                    ],
                    'properties': {
                      'participant_name': {
                        'type': 'string',
                        'minLength': 2,
                        'title': 'Participant Name',
                      },
                      'category': {
                        'type': 'string',
                        'enum': [
                          'membership_fee',
                          'regular',
                          'special',
                          'tontine',
                        ],
                        'title': 'Category',
                      },
                      'amount': {
                        'type': 'integer',
                        'minimum': 1,
                        'title': 'Amount',
                      },
                      'paid_on': {
                        'type': 'string',
                        'format': 'date',
                        'title': 'Paid On',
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
        if (request.url.path == '/api/v1/domain/summary') {
          return http.Response(
            jsonEncode({
              'workspace_id': 'group-1',
              'contributions_by_source': [
                {
                  'category': 'regular',
                  'currency_code': 'XOF',
                  'amount': contributionTotal,
                  'entries': submitted == null ? 1 : 2,
                },
              ],
            }),
            200,
          );
        }
        if (request.url.path == '/api/v1/domain/records' &&
            request.method == 'GET') {
          return http.Response('[]', 200);
        }
        if (request.url.path == '/api/v1/domain/records' &&
            request.method == 'POST') {
          submitted = jsonDecode(request.body) as Map<String, dynamic>;
          contributionTotal = 18500;
          return http.Response(
            jsonEncode({
              'id': 'contribution-1',
              'record_type': 'contribution',
              'title': submitted!['title'],
              'revision': 1,
              'data': submitted!['data'],
            }),
            201,
          );
        }
        return http.Response('Unexpected request', 500);
      });

      await tester.pumpWidget(
        MaterialApp(
          home: DomainToolsPage(
            apiBase: 'https://api.test',
            workspaceId: 'group-1',
            accessToken: 'test-access-token',
            canWrite: true,
            client: client,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Association / tontine'), findsOneWidget);
      expect(find.text('Cotisations et revenus par source'), findsOneWidget);
      expect(find.text('Cotisation régulière'), findsOneWidget);
      expect(find.text('12500 XOF'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('domain-record-type-filter')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cotisation / revenu du groupe').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Ajouter une fiche'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('domain-record-title')),
        'Cotisation de décembre',
      );
      await tester.enterText(
        find.byKey(const ValueKey('domain-field-participant_name')),
        'Aminata',
      );
      await tester.tap(find.byKey(const ValueKey('domain-field-category')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cotisation régulière').last);
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('domain-field-amount')),
        '6000',
      );
      await tester.enterText(
        find.byKey(const ValueKey('domain-field-paid_on')),
        '2026-12-01',
      );
      await tester.tap(find.text('Enregistrer'));
      await tester.pumpAndSettle();

      expect(submitted, isNotNull);
      expect(submitted!['record_type'], 'contribution');
      expect(submitted!['data']['participant_name'], 'Aminata');
      expect(submitted!['data']['category'], 'regular');
      expect(submitted!['data']['amount'], 6000);
      expect(find.text('18500 XOF'), findsOneWidget);
      client.close();
    },
  );

  testWidgets('records a delivery course from its workspace catalog', (
    tester,
  ) async {
    Map<String, dynamic>? submitted;
    final client = MockClient((request) async {
      if (request.url.path == '/api/v1/domain/catalog') {
        return http.Response(
          jsonEncode({
            'workspace_id': 'delivery-1',
            'domain': 'delivery',
            'label': 'Livraison',
            'description': 'Suivi manuel des courses.',
            'modules': [
              {
                'code': 'delivery_order',
                'label': 'Course de livraison',
                'schema': {
                  'type': 'object',
                  'required': [
                    'customer_name',
                    'customer_phone',
                    'pickup_address',
                    'delivery_address',
                    'package_description',
                    'delivery_fee',
                  ],
                  'properties': {
                    'customer_name': {'type': 'string', 'minLength': 2},
                    'customer_phone': {'type': 'string', 'minLength': 6},
                    'pickup_address': {'type': 'string', 'minLength': 3},
                    'delivery_address': {'type': 'string', 'minLength': 3},
                    'package_description': {'type': 'string', 'minLength': 2},
                    'delivery_fee': {'type': 'integer', 'minimum': 0},
                    'status': {
                      'type': 'string',
                      'enum': [
                        'pending',
                        'assigned',
                        'picked_up',
                        'in_transit',
                        'delivered',
                        'cancelled',
                      ],
                      'default': 'pending',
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
        return http.Response('[]', 200);
      }
      if (request.url.path == '/api/v1/domain/records' &&
          request.method == 'POST') {
        submitted = jsonDecode(request.body) as Map<String, dynamic>;
        return http.Response(
          jsonEncode({
            'id': 'delivery-record-1',
            'record_type': 'delivery_order',
            'title': submitted!['title'],
            'revision': 1,
            'data': submitted!['data'],
          }),
          201,
        );
      }
      return http.Response('Unexpected request', 500);
    });

    await tester.pumpWidget(
      MaterialApp(
        home: DomainToolsPage(
          apiBase: 'https://api.test',
          workspaceId: 'delivery-1',
          accessToken: 'test-access-token',
          canWrite: true,
          client: client,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Livraison'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('domain-record-type-filter')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Course de livraison').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ajouter une fiche'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('domain-record-title')),
      'Course DLV-001',
    );
    await tester.enterText(
      find.byKey(const ValueKey('domain-field-customer_name')),
      'Aminata Traoré',
    );
    await tester.enterText(
      find.byKey(const ValueKey('domain-field-customer_phone')),
      '+22670000001',
    );
    await tester.enterText(
      find.byKey(const ValueKey('domain-field-pickup_address')),
      'Marché central',
    );
    await tester.enterText(
      find.byKey(const ValueKey('domain-field-delivery_address')),
      'Secteur 15, rue 42',
    );
    await tester.enterText(
      find.byKey(const ValueKey('domain-field-package_description')),
      'Deux sacs de riz',
    );
    await tester.enterText(
      find.byKey(const ValueKey('domain-field-delivery_fee')),
      '1500',
    );
    await tester.tap(find.text('Enregistrer'));
    await tester.pumpAndSettle();

    expect(submitted, isNotNull);
    expect(submitted!['record_type'], 'delivery_order');
    expect(submitted!['data']['customer_name'], 'Aminata Traoré');
    expect(submitted!['data']['delivery_fee'], 1500);
    client.close();
  });
}
