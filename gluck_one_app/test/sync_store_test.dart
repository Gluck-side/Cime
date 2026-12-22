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
      'pull applies products, sales, purchases, expenses and cursor idempotently',
      () async {
    await store.open(scope: 'pull', rootOverride: tempDirectory);
    final response = <String, dynamic>{
      'server_time': '2026-11-03T10:00:00+00:00',
      'has_more': {'products': false, 'sales': false, 'purchases': false, 'expenses': false, 'conflicts': false},
      'next_cursors': {'products': null, 'sales': null, 'purchases': null, 'expenses': null, 'conflicts': null},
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
    expect((await store.db.query('sale_items')).single['quantity_milli'], 1500);
    expect(
        (await store.db.query('purchases')).single['supplier'], 'Fournisseur');
    expect((await store.db.query('purchase_items')).single['unit_cost'], 8000);
    expect((await store.db.query('expenses')).single['category'], 'Logistique');
    expect((await store.db.query('sync_conflicts')).single['status'],
        'needs_review');
    expect(await store.lastPullAt, '2026-11-03T10:00:00+00:00');

    final incomplete = Map<String, dynamic>.from(response)
      ..['server_time'] = '2026-11-03T11:00:00+00:00'
      ..['has_more'] = {'products': true, 'sales': false, 'purchases': false, 'expenses': false, 'conflicts': false};
    expect(await store.applyRemoteChanges(incomplete), isTrue);
    expect(await store.lastPullAt, '2026-11-03T10:00:00+00:00');
  });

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
      if (request.method == 'POST' && request.url.path.endsWith('/sync/push')) {
        final body = jsonDecode(request.body) as Map<String, dynamic>;
        final operations = body['operations'] as List;
        return http.Response(
          jsonEncode({
            'results': operations
                .map((operation) => {
                      'operation_id': operation['operation_id'],
                      'acknowledged': true,
                    })
                .toList(),
            'unacknowledged': 0,
            'subscription_status': 'active',
          }),
          200,
        );
      }
      if (request.method == 'GET' && request.url.path.endsWith('/sync/pull')) {
        return http.Response(
          jsonEncode({
            'server_time': '2026-11-03T10:30:00+00:00',
            'has_more': {'products': false, 'sales': false, 'purchases': false, 'expenses': false, 'conflicts': false},
            'next_cursors': {'products': null, 'sales': null, 'purchases': null, 'expenses': null, 'conflicts': null},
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
              }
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
      requests.every((request) =>
          request.headers['Authorization'] == 'Bearer test-access-token'),
      isTrue,
    );
    expect(requests.every((request) =>
        request.headers['X-Workspace-ID'] == 'workspace-test-id'), isTrue);
    expect(requests.last.url.queryParameters['limit'], '500');
    expect(await store.pendingCount(), 0);
    expect(await store.lastPullAt, '2026-11-03T10:30:00+00:00');
    expect((await store.products()).single['stock_milli'], 2000);
  });

  test('sync paginates one stable server snapshot before committing cursor',
      () async {
    await store.open(scope: 'pagination', rootOverride: tempDirectory);
    final requests = <http.Request>[];
    final transport = MockClient((request) async {
      requests.add(request);
      final firstPage = request.url.queryParameters['products_after_id'] == null;
      return http.Response(jsonEncode({
        'server_time': '2026-11-03T12:00:00+00:00',
        'has_more': {
          'products': firstPage,
          'sales': false,
          'purchases': false,
          'expenses': false,
          'conflicts': false,
        },
        'next_cursors': {
          'products': firstPage ? {'timestamp': '2026-11-03T12:00:00+00:00', 'id': 'product-500'} : null,
          'sales': null, 'purchases': null, 'expenses': null, 'conflicts': null,
        },
        'products': [], 'sales': [], 'purchases': [], 'expenses': [], 'conflicts': [],
      }), 200);
    });

    await store.syncWithTransport(
      apiBase: 'https://api.example.test',
      accessToken: 'test-access-token',
      transport: transport,
    );

    expect(requests, hasLength(2));
    expect(requests.last.url.queryParameters['products_after_id'], 'product-500');
    expect(requests.last.url.queryParameters['snapshot'],
        '2026-11-03T12:00:00+00:00');
    expect(await store.lastPullAt, '2026-11-03T12:00:00+00:00');
  });

  test('purchase updates stock and weighted cost and remains queued for sync',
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
    expect((await store.db.query('purchase_items')).single['quantity_milli'],
        2500);
    final queued = await store.db.query(
      'outbox',
      orderBy: 'created_at, rowid',
    );
    expect(queued.map((row) => row['type']),
        ['product.create', 'purchase.create']);
    final purchaseOperation =
        queued.singleWhere((row) => row['type'] == 'purchase.create');
    expect(purchaseOperation['synced'], 0);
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
              '''CREATE TABLE products(id TEXT PRIMARY KEY, name TEXT NOT NULL, unit TEXT NOT NULL, purchase_price INTEGER NOT NULL, average_cost INTEGER NOT NULL, retail_price INTEGER NOT NULL, wholesale_price INTEGER, stock_milli INTEGER NOT NULL, alert_milli INTEGER NOT NULL, updated_at TEXT NOT NULL)''');
          await db.execute(
              '''CREATE TABLE sales(id TEXT PRIMARY KEY, operation_id TEXT UNIQUE NOT NULL, occurred_at TEXT NOT NULL, total INTEGER NOT NULL, paid INTEGER NOT NULL, payment_method TEXT NOT NULL, customer TEXT, due_date TEXT)''');
          await db.execute(
              '''CREATE TABLE sale_items(id INTEGER PRIMARY KEY AUTOINCREMENT, sale_id TEXT NOT NULL, product_id TEXT NOT NULL, product_name TEXT NOT NULL, quantity_milli INTEGER NOT NULL, unit_price INTEGER NOT NULL, unit_cost INTEGER NOT NULL)''');
          await db.execute(
              '''CREATE TABLE expenses(id TEXT PRIMARY KEY, operation_id TEXT UNIQUE NOT NULL, label TEXT NOT NULL, category TEXT NOT NULL, amount INTEGER NOT NULL, occurred_at TEXT NOT NULL)''');
          await db.execute(
              '''CREATE TABLE outbox(operation_id TEXT PRIMARY KEY, type TEXT NOT NULL, created_at TEXT NOT NULL, payload TEXT NOT NULL, synced INTEGER NOT NULL DEFAULT 0)''');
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
  });
}
