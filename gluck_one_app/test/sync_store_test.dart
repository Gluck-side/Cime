import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:path/path.dart' as p;
import 'package:gluck_one_app/main.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  late Directory tempDirectory;
  final store = LocalStore.instance;

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  setUp(() async {
    tempDirectory = await Directory.systemTemp.createTemp('gluck-sync-test-');
  });

  tearDown(() async {
    await store.close();
    await tempDirectory.delete(recursive: true);
  });

  test(
    'period report aggregates only operations inside selected dates',
    () async {
      await store.open(scope: 'period-report', rootOverride: tempDirectory);
      await store.db.insert('sales', {
        'id': 'sale-in-range',
        'operation_id': 'sale-in-range',
        'occurred_at': '2026-11-06T00:00:00.000Z',
        'total': 42000,
        'paid': 31000,
        'payment_method': 'orange_money',
        'customer': 'Client A',
        'due_date': null,
      });
      await store.db.insert('sale_items', {
        'sale_id': 'sale-in-range',
        'product_id': 'product-1',
        'product_name': 'Riz',
        'quantity_milli': 3000,
        'unit_price': 10000,
        'unit_cost': 4000,
      });
      await store.db.insert('sales', {
        'id': 'sale-out-of-range',
        'operation_id': 'sale-out-of-range',
        'occurred_at': '2026-11-07T00:00:00.000Z',
        'total': 99,
        'paid': 99,
        'payment_method': 'cash',
        'customer': null,
        'due_date': null,
      });
      await store.db.insert('expenses', {
        'id': 'expense-in-range',
        'operation_id': 'expense-in-range',
        'occurred_at': '2026-11-06T10:00:00.000Z',
        'label': 'Transport',
        'category': 'Logistique',
        'amount': 4500,
      });
      await store.db.insert('expenses', {
        'id': 'expense-out-of-range',
        'operation_id': 'expense-out-of-range',
        'occurred_at': '2026-11-07T00:00:00.000Z',
        'label': 'Hors période',
        'category': 'Autre',
        'amount': 999,
      });

      final report = await store.periodReport(
        startDate: DateTime.utc(2026, 11, 6),
        endDate: DateTime.utc(2026, 11, 6),
      );

      expect(report.summary, {
        'revenue': 42000,
        'cash_received': 31000,
        'receivables': 11000,
        'expenses': 4500,
        'gross_profit': 30000,
        'estimated_profit': 25500,
        'cash_net_flow': 26500,
        'sales_count': 1,
      });
      expect(report.sales.single.customer, 'Client A');
      expect(report.expenses.single.label, 'Transport');
      await expectLater(
        store.periodReport(
          startDate: DateTime.utc(2025, 1, 1),
          endDate: DateTime.utc(2026, 1, 2),
        ),
        throwsArgumentError,
      );
    },
  );

  test(
    'pull applies products, sales, purchases, expenses and cursor idempotently',
    () async {
      await store.open(scope: 'pull', rootOverride: tempDirectory);
      final response = <String, dynamic>{
        'server_time': '2026-11-03T10:00:00+00:00',
        'has_more': {
          'products': false,
          'sales': false,
          'purchases': false,
          'expenses': false,
          'conflicts': false,
        },
        'next_cursors': {
          'products': null,
          'sales': null,
          'purchases': null,
          'expenses': null,
          'conflicts': null,
        },
        'products': [
          {
            'id': 'product-1',
            'name': 'Riz',
            'sku': 'RIZ-01',
            'category': 'Alimentation',
            'unit': 'sac',
            'purchase_price': 8000,
            'average_cost': 7900,
            'retail_price': 10000,
            'wholesale_price': null,
            'stock_quantity': '12.500',
            'alert_threshold': '2.000',
            'archived': false,
            'updated_at': '2026-11-03T09:00:00+00:00',
          },
        ],
        'sales': [
          {
            'id': 'server-sale-1',
            'operation_id': 'operation-sale-1',
            'customer_name': 'Client',
            'due_date': null,
            'total_amount': 10000,
            'amount_paid': 4000,
            'balance_due': 6000,
            'payment_method': 'cash',
            'occurred_at': '2026-11-03T09:10:00+00:00',
            'items': [
              {
                'product_id': 'product-1',
                'product_name': 'Riz',
                'quantity': '1.500',
                'unit_price': 10000,
                'unit_cost': 7900,
              },
            ],
          },
        ],
        'purchases': [
          {
            'id': 'server-purchase-1',
            'operation_id': 'operation-purchase-1',
            'supplier_name': 'Fournisseur',
            'total_amount': 8000,
            'amount_paid': 5000,
            'balance_due': 3000,
            'occurred_at': '2026-11-03T08:00:00+00:00',
            'items': [
              {
                'product_id': 'product-1',
                'product_name': 'Riz',
                'quantity': '1.000',
                'unit_cost': 8000,
              },
            ],
          },
        ],
        'expenses': [
          {
            'id': 'server-expense-1',
            'operation_id': 'operation-expense-1',
            'label': 'Transport',
            'category': 'Logistique',
            'amount': 500,
            'note': null,
            'occurred_at': '2026-11-03T07:00:00+00:00',
          },
        ],
        'conflicts': [
          {
            'operation_id': 'operation-conflict-1',
            'entity_type': 'stock.adjust',
            'reason': 'Stock insuffisant',
            'status': 'needs_review',
          },
        ],
      };

      await store.applyRemoteChanges(response);
      await store.applyRemoteChanges(response);

      expect((await store.products()).single['stock_milli'], 12500);
      expect((await store.db.query('sales')).length, 1);
      expect(
        (await store.db.query('sale_items')).single['quantity_milli'],
        1500,
      );
      expect(
        (await store.db.query('purchases')).single['supplier'],
        'Fournisseur',
      );
      expect(
        (await store.db.query('purchase_items')).single['unit_cost'],
        8000,
      );
      expect(
        (await store.db.query('expenses')).single['category'],
        'Logistique',
      );
      expect(
        (await store.db.query('sync_conflicts')).single['status'],
        'needs_review',
      );
      expect(await store.lastPullAt, '2026-11-03T10:00:00+00:00');

      final incomplete = Map<String, dynamic>.from(response)
        ..['server_time'] = '2026-11-03T11:00:00+00:00'
        ..['has_more'] = {
          'products': true,
          'sales': false,
          'purchases': false,
          'expenses': false,
          'conflicts': false,
        };
      expect(await store.applyRemoteChanges(incomplete), isTrue);
      expect(await store.lastPullAt, '2026-11-03T10:00:00+00:00');
    },
  );

  test(
    'sync transport pushes before pulling and commits cursor after local apply',
    () async {
      await store.open(scope: 'transport', rootOverride: tempDirectory);
      await store.addProduct(
        name: 'Tomate',
        unit: 'kg',
        cost: 400,
        price: 600,
        stock: 2000,
        alert: 500,
      );
      final product = (await store.products()).single;
      final requests = <http.Request>[];
      final transport = MockClient((request) async {
        requests.add(request);
        if (request.method == 'POST' &&
            request.url.path.endsWith('/sync/push')) {
          final body = jsonDecode(request.body) as Map<String, dynamic>;
          final operations = body['operations'] as List;
          return http.Response(
            jsonEncode({
              'results': operations
                  .map(
                    (operation) => {
                      'operation_id': operation['operation_id'],
                      'acknowledged': true,
                    },
                  )
                  .toList(),
              'unacknowledged': 0,
              'subscription_status': 'active',
            }),
            200,
          );
        }
        if (request.method == 'GET' &&
            request.url.path.endsWith('/sync/pull')) {
          return http.Response(
            jsonEncode({
              'server_time': '2026-11-03T10:30:00+00:00',
              'has_more': {
                'products': false,
                'sales': false,
                'purchases': false,
                'expenses': false,
                'conflicts': false,
              },
              'next_cursors': {
                'products': null,
                'sales': null,
                'purchases': null,
                'expenses': null,
                'conflicts': null,
              },
              'products': [
                {
                  'id': product['id'],
                  'name': 'Tomate',
                  'sku': null,
                  'category': null,
                  'unit': 'kg',
                  'purchase_price': 400,
                  'average_cost': 400,
                  'retail_price': 600,
                  'wholesale_price': null,
                  'stock_quantity': '2.000',
                  'alert_threshold': '0.500',
                  'archived': false,
                  'updated_at': '2026-11-03T10:29:00+00:00',
                },
              ],
              'sales': [],
              'purchases': [],
              'expenses': [],
              'conflicts': [],
            }),
            200,
          );
        }
        return http.Response('unexpected request', 500);
      });

      await store.syncWithTransport(
        apiBase: 'https://api.example.test/',
        accessToken: 'test-access-token',
        workspaceId: 'workspace-test-id',
        transport: transport,
      );

      expect(requests.map((request) => request.method), ['POST', 'GET']);
      expect(
        requests.every(
          (request) =>
              request.headers['Authorization'] == 'Bearer test-access-token',
        ),
        isTrue,
      );
      expect(
        requests.every(
          (request) => request.headers['X-Workspace-ID'] == 'workspace-test-id',
        ),
        isTrue,
      );
      expect(requests.last.url.queryParameters['limit'], '500');
      expect(await store.pendingCount(), 0);
      expect(await store.lastPullAt, '2026-11-03T10:30:00+00:00');
      expect((await store.products()).single['stock_milli'], 2000);
    },
  );

  test(
    'sync paginates one stable server snapshot before committing cursor',
    () async {
      await store.open(scope: 'pagination', rootOverride: tempDirectory);
      final requests = <http.Request>[];
      final transport = MockClient((request) async {
        requests.add(request);
        final firstPage =
            request.url.queryParameters['products_after_id'] == null;
        return http.Response(
          jsonEncode({
            'server_time': '2026-11-03T12:00:00+00:00',
            'has_more': {
              'products': firstPage,
              'sales': false,
              'purchases': false,
              'expenses': false,
              'conflicts': false,
            },
            'next_cursors': {
              'products': firstPage
                  ? {
                      'timestamp': '2026-11-03T12:00:00+00:00',
                      'id': 'product-500',
                    }
                  : null,
              'sales': null,
              'purchases': null,
              'expenses': null,
              'conflicts': null,
            },
            'products': [],
            'sales': [],
            'purchases': [],
            'expenses': [],
            'conflicts': [],
          }),
          200,
        );
      });

      await store.syncWithTransport(
        apiBase: 'https://api.example.test',
        accessToken: 'test-access-token',
        transport: transport,
      );

      expect(requests, hasLength(2));
      expect(
        requests.last.url.queryParameters['products_after_id'],
        'product-500',
      );
      expect(
        requests.last.url.queryParameters['snapshot'],
        '2026-11-03T12:00:00+00:00',
      );
      expect(await store.lastPullAt, '2026-11-03T12:00:00+00:00');
    },
  );

  test('fresh device pulls its workspace data without a local push', () async {
    await store.open(
      scope: 'new-device-workspace',
      workspaceId: 'workspace-existing-account',
      rootOverride: tempDirectory,
    );
    final requests = <http.Request>[];
    final transport = MockClient((request) async {
      requests.add(request);
      return http.Response(
        jsonEncode({
          'server_time': '2026-11-08T12:00:00+00:00',
          'history_visible_since': '2026-10-09T12:00:00+00:00',
          'has_more': {
            'products': false,
            'sales': false,
            'purchases': false,
            'expenses': false,
            'conflicts': false,
          },
          'next_cursors': {
            'products': null,
            'sales': null,
            'purchases': null,
            'expenses': null,
            'conflicts': null,
          },
          'products': [
            {
              'id': 'server-product-1',
              'name': 'Riz',
              'sku': null,
              'category': 'Alimentation',
              'unit': 'sac',
              'purchase_price': 8000,
              'average_cost': 7900,
              'retail_price': 10000,
              'wholesale_price': null,
              'stock_quantity': '12.500',
              'alert_threshold': '2.000',
              'archived': false,
              'updated_at': '2026-11-08T11:45:00+00:00',
            },
          ],
          'sales': [
            {
              'operation_id': 'server-sale-1',
              'occurred_at': '2026-11-08T11:30:00+00:00',
              'total_amount': 20000,
              'amount_paid': 5000,
              'payment_method': 'cash',
              'customer_name': 'Client ancien téléphone',
              'due_date': '2026-11-15T00:00:00+00:00',
              'items': [
                {
                  'product_id': 'server-product-1',
                  'product_name': 'Riz',
                  'quantity': '2.000',
                  'unit_price': 10000,
                  'unit_cost': 7900,
                },
              ],
            },
          ],
          'purchases': [
            {
              'operation_id': 'server-purchase-1',
              'occurred_at': '2026-11-08T11:20:00+00:00',
              'total_amount': 5000,
              'amount_paid': 2000,
              'supplier_name': 'Grossiste',
              'items': [
                {
                  'product_id': 'server-product-1',
                  'product_name': 'Riz',
                  'quantity': '0.500',
                  'unit_cost': 10000,
                },
              ],
            },
          ],
          'expenses': [
            {
              'operation_id': 'server-expense-1',
              'label': 'Transport',
              'category': 'Logistique',
              'amount': 1200,
              'occurred_at': '2026-11-08T11:10:00+00:00',
            },
          ],
          'conflicts': [
            {
              'operation_id': 'server-conflict-1',
              'entity_type': 'stock.adjust',
              'reason': 'Stock modifié sur un autre appareil',
              'status': 'needs_review',
            },
          ],
        }),
        200,
      );
    });

    await store.syncWithTransport(
      apiBase: 'https://api.example.test',
      accessToken: 'test-access-token',
      workspaceId: 'workspace-existing-account',
      transport: transport,
    );

    expect(requests, hasLength(1));
    expect(requests.single.method, 'GET');
    expect(requests.single.url.queryParameters.containsKey('since'), isFalse);
    expect(
      requests.single.headers['Authorization'],
      'Bearer test-access-token',
    );
    expect(
      requests.single.headers['X-Workspace-ID'],
      'workspace-existing-account',
    );
    expect((await store.products()).single['id'], 'server-product-1');
    expect((await store.products()).single['stock_milli'], 12500);
    expect(
      (await store.db.query('sales')).single['customer'],
      'Client ancien téléphone',
    );
    expect((await store.db.query('sale_items')).single['quantity_milli'], 2000);
    expect((await store.db.query('purchases')).single['supplier'], 'Grossiste');
    expect(
      (await store.db.query('purchase_items')).single['quantity_milli'],
      500,
    );
    expect((await store.db.query('expenses')).single['label'], 'Transport');
    expect(
      (await store.db.query('sync_conflicts')).single['status'],
      'needs_review',
    );
    expect(await store.pendingCount(), 0);
    expect(await store.lastPullAt, '2026-11-08T12:00:00+00:00');
  });

  test(
    'purchase updates stock and weighted cost and remains queued for sync',
    () async {
      await store.open(scope: 'purchase', rootOverride: tempDirectory);
      await store.addProduct(
        name: 'Huile',
        unit: 'bidon',
        cost: 600,
        price: 900,
        stock: 1000,
        alert: 0,
      );
      final product = (await store.products()).single;

      await store.addPurchase(
        productId: product['id'] as String,
        quantity: 2500,
        unitCost: 700,
        paid: 1000,
        supplier: 'Dépôt',
      );

      final updatedProduct = (await store.products()).single;
      expect(updatedProduct['stock_milli'], 3500);
      expect(updatedProduct['average_cost'], 671);
      final purchase = (await store.purchases()).single;
      expect(purchase['total'], 1750);
      expect(purchase['paid'], 1000);
      expect(purchase['supplier'], 'Dépôt');
      expect(
        (await store.db.query('purchase_items')).single['quantity_milli'],
        2500,
      );
      final queued = await store.db.query(
        'outbox',
        orderBy: 'created_at, rowid',
      );
      expect(queued.map((row) => row['type']), [
        'product.create',
        'purchase.create',
      ]);
      final purchaseOperation = queued.singleWhere(
        (row) => row['type'] == 'purchase.create',
      );
      expect(purchaseOperation['synced'], 0);
    },
  );

  test(
    'recorded sale cancellation disappears from revenue and nets the refund',
    () async {
      await store.open(scope: 'cancel-sale', rootOverride: tempDirectory);
      const operationId = 'sale-return-1';
      const saleAt = '2026-11-16T10:00:00.000Z';
      await store.db.insert('sales', {
        'id': operationId,
        'operation_id': operationId,
        'occurred_at': saleAt,
        'total': 30000,
        'paid': 20000,
        'payment_method': 'cash',
        'customer': 'Aminata',
        'due_date': null,
      });
      await store.db.insert('sale_items', {
        'sale_id': operationId,
        'product_id': 'rice',
        'product_name': 'Riz',
        'quantity_milli': 2000,
        'unit_price': 15000,
        'unit_cost': 10000,
      });
      await store.markCancelled(
        kind: 'sale',
        id: operationId,
        cancelledAt: saleAt,
        refundAmount: 5000,
      );

      final report = await store.periodReport(
        startDate: DateTime.utc(2026, 11, 16),
        endDate: DateTime.utc(2026, 11, 16),
      );
      expect(report.summary['revenue'], 0);
      expect(report.summary['cash_received'], 15000);
      expect(report.summary['sales_count'], 0);
      expect(report.sales, isEmpty);
      expect((await store.sales()).single['cancelled_at'], saleAt);
    },
  );

  test(
    'product edits and stock adjustments stay local and queue for sync',
    () async {
      await store.open(
        scope: 'product-maintenance',
        rootOverride: tempDirectory,
      );
      await store.addProduct(
        name: 'Café',
        unit: 'sac',
        cost: 1000,
        price: 1500,
        stock: 5000,
        alert: 1000,
      );
      final product = (await store.products()).single;
      final productId = product['id'] as String;

      await store.updateProduct(
        productId: productId,
        name: 'Café torréfié',
        unit: 'paquet',
        cost: 1100,
        price: 1700,
        alert: 1500,
      );
      await store.adjustStock(
        productId: productId,
        quantityDelta: -500,
        note: 'Inventaire physique',
      );

      final updated = (await store.products()).single;
      expect(updated['name'], 'Café torréfié');
      expect(updated['unit'], 'paquet');
      expect(updated['purchase_price'], 1100);
      expect(updated['retail_price'], 1700);
      expect(updated['stock_milli'], 4500);
      expect(updated['alert_milli'], 1500);
      final outbox = await store.db.query('outbox', orderBy: 'rowid');
      expect(outbox.map((row) => row['type']), [
        'product.create',
        'product.update',
        'stock.adjust',
      ]);
      final adjustment =
          jsonDecode(outbox.last['payload'] as String) as Map<String, dynamic>;
      expect(adjustment['quantity_delta'], '-0.5');
      expect(adjustment['note'], 'Inventaire physique');
    },
  );

  test('stock adjustment cannot reduce inventory below zero', () async {
    await store.open(scope: 'product-stock-floor', rootOverride: tempDirectory);
    await store.addProduct(
      name: 'Farine',
      unit: 'sac',
      cost: 500,
      price: 700,
      stock: 1000,
      alert: 0,
    );
    final product = (await store.products()).single;

    await expectLater(
      store.adjustStock(
        productId: product['id'] as String,
        quantityDelta: -1500,
        note: 'Correction',
      ),
      throwsStateError,
    );

    expect((await store.products()).single['stock_milli'], 1000);
    expect(await store.pendingCount(), 1);
  });

  test('invalid purchase payment leaves local stock unchanged', () async {
    await store.open(scope: 'purchase-reject', rootOverride: tempDirectory);
    await store.addProduct(
      name: 'Sucre',
      unit: 'sac',
      cost: 500,
      price: 700,
      stock: 1000,
      alert: 0,
    );
    final product = (await store.products()).single;

    await expectLater(
      store.addPurchase(
        productId: product['id'] as String,
        quantity: 1000,
        unitCost: 500,
        paid: 501,
      ),
      throwsStateError,
    );

    expect((await store.products()).single['stock_milli'], 1000);
    expect(await store.purchases(), isEmpty);
  });

  test(
    'version one local database is upgraded without losing existing products',
    () async {
      final path = p.join(tempDirectory.path, 'gluck_one_upgrade.sqlite');
      final oldDb = await databaseFactory.openDatabase(
        path,
        options: OpenDatabaseOptions(
          version: 1,
          onCreate: (db, _) async {
            await db.execute(
              '''CREATE TABLE products(id TEXT PRIMARY KEY, name TEXT NOT NULL, unit TEXT NOT NULL, purchase_price INTEGER NOT NULL, average_cost INTEGER NOT NULL, retail_price INTEGER NOT NULL, wholesale_price INTEGER, stock_milli INTEGER NOT NULL, alert_milli INTEGER NOT NULL, updated_at TEXT NOT NULL)''',
            );
            await db.execute(
              '''CREATE TABLE sales(id TEXT PRIMARY KEY, operation_id TEXT UNIQUE NOT NULL, occurred_at TEXT NOT NULL, total INTEGER NOT NULL, paid INTEGER NOT NULL, payment_method TEXT NOT NULL, customer TEXT, due_date TEXT)''',
            );
            await db.execute(
              '''CREATE TABLE sale_items(id INTEGER PRIMARY KEY AUTOINCREMENT, sale_id TEXT NOT NULL, product_id TEXT NOT NULL, product_name TEXT NOT NULL, quantity_milli INTEGER NOT NULL, unit_price INTEGER NOT NULL, unit_cost INTEGER NOT NULL)''',
            );
            await db.execute(
              '''CREATE TABLE expenses(id TEXT PRIMARY KEY, operation_id TEXT UNIQUE NOT NULL, label TEXT NOT NULL, category TEXT NOT NULL, amount INTEGER NOT NULL, occurred_at TEXT NOT NULL)''',
            );
            await db.execute(
              '''CREATE TABLE outbox(operation_id TEXT PRIMARY KEY, type TEXT NOT NULL, created_at TEXT NOT NULL, payload TEXT NOT NULL, synced INTEGER NOT NULL DEFAULT 0)''',
            );
            await db.insert('products', {
              'id': 'existing-product',
              'name': 'Stock conservé',
              'unit': 'pièce',
              'purchase_price': 100,
              'average_cost': 100,
              'retail_price': 200,
              'wholesale_price': null,
              'stock_milli': 4000,
              'alert_milli': 1000,
              'updated_at': '2026-11-01T00:00:00+00:00',
            });
          },
        ),
      );
      await oldDb.close();

      await store.open(scope: 'upgrade', rootOverride: tempDirectory);
      final product = (await store.products()).single;
      expect(product['id'], 'existing-product');
      expect(product['stock_milli'], 4000);
      expect(product['archived'], 0);
      expect(await store.lastPullAt, isNull);
    },
  );

  test(
    'VIGIE history persists locally and stays scoped to its workspace',
    () async {
      await store.open(
        scope: 'vigie-history-workspace-a',
        workspaceId: 'workspace-a',
        rootOverride: tempDirectory,
      );
      await store.createConversation(
        id: 'conversation-a',
        title: 'Vente de riz',
        createdAt: '2026-11-16T10:00:00Z',
      );
      await store.addMessage(
        id: 'message-a',
        conversationId: 'conversation-a',
        role: 'user',
        content: 'J’ai vendu trois sacs de riz',
        status: 'sent',
        createdAt: '2026-11-16T10:00:00Z',
      );
      expect((await store.listConversations()).single['title'], 'Vente de riz');

      await store.close();
      await store.open(
        scope: 'vigie-history-workspace-a',
        workspaceId: 'workspace-a',
        rootOverride: tempDirectory,
      );
      expect(
        (await store.listMessages('conversation-a')).single['content'],
        'J’ai vendu trois sacs de riz',
      );

      await store.close();
      await store.open(
        scope: 'vigie-history-workspace-b',
        workspaceId: 'workspace-b',
        rootOverride: tempDirectory,
      );
      expect(await store.listConversations(), isEmpty);
    },
  );
}
