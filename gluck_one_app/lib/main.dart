import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';

const _brandGreen = Color(0xFF064C3D);
const _growthGreen = Color(0xFF3BAE22);
const _brandGold = Color(0xFFFFB900);
const _orange = Color(0xFFFF7A00);
const _uuid = Uuid();
const _supabaseUrl = String.fromEnvironment('SUPABASE_URL');
const _supabaseKey = String.fromEnvironment('SUPABASE_ANON_KEY');
const _authDomain = String.fromEnvironment('AUTH_EMAIL_DOMAIN', defaultValue: 'auth.gluck.local');
const _apiBase = String.fromEnvironment('API_BASE_URL');

/// Convert a quantity stored in thousandths into an integer FCFA line total.
int calculateLineTotal(int quantityMilli, int unitPrice) =>
    quantityMilli * unitPrice ~/ 1000;

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (Platform.isWindows) {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  }
  if (_supabaseUrl.isNotEmpty && _supabaseKey.isNotEmpty) {
    await Supabase.initialize(url: _supabaseUrl, publishableKey: _supabaseKey);
  }
  runApp(const GluckApp());
}

class GluckApp extends StatelessWidget {
  const GluckApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'GLUCK ONE',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          colorScheme: ColorScheme.fromSeed(seedColor: _brandGreen, primary: _brandGreen),
          scaffoldBackgroundColor: const Color(0xFFF5F7F5),
          appBarTheme: const AppBarTheme(backgroundColor: Colors.white, foregroundColor: _brandGreen),
          cardTheme: CardThemeData(color: Colors.white, elevation: 1, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18))),
          useMaterial3: true,
        ),
        home: const AuthGate(),
      );
}

class AuthGate extends StatefulWidget {
  const AuthGate({super.key});
  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> {
  bool _demo = false;
  final bool _configured = _supabaseUrl.isNotEmpty && _supabaseKey.isNotEmpty;

  @override
  Widget build(BuildContext context) {
    if (_demo || !_configured) {
      return HomePage(demo: true, onSignOut: () => setState(() => _demo = false));
    }
    final session = Supabase.instance.client.auth.currentSession;
    if (session != null) {
      return HomePage(demo: false, onSignOut: () async {
        await Supabase.instance.client.auth.signOut();
        if (mounted) setState(() {});
      });
    }
    return LoginPage(onDemo: () => setState(() => _demo = true));
  }
}

class LoginPage extends StatefulWidget {
  const LoginPage({required this.onDemo, super.key});
  final VoidCallback onDemo;
  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final _phone = TextEditingController();
  final _pin = TextEditingController();
  bool _busy = false;
  String? _error;

  String _technicalEmail() {
    var digits = _phone.text.replaceAll(RegExp(r'\D'), '');
    if (digits.startsWith('00226')) digits = digits.substring(2);
    if (digits.startsWith('0') && digits.length == 9) digits = '226${digits.substring(1)}';
    if (!digits.startsWith('226') && digits.length == 8) digits = '226$digits';
    if (!RegExp(r'^226\d{8}$').hasMatch(digits)) throw const FormatException('Entrez un numéro burkinabè à 8 chiffres.');
    return '$digits@$_authDomain';
  }

  Future<void> _submit({required bool create}) async {
    if (_pin.text.length != 6 || !RegExp(r'^\d{6}$').hasMatch(_pin.text)) {
      setState(() => _error = 'Le code PIN doit contenir 6 chiffres.');
      return;
    }
    setState(() { _busy = true; _error = null; });
    try {
      final email = _technicalEmail();
      if (create) {
        final result = await Supabase.instance.client.auth.signUp(email: email, password: _pin.text);
        if (result.session == null) throw const AuthException('Vérifiez que la confirmation email est désactivée dans Supabase.');
      } else {
        await Supabase.instance.client.auth.signInWithPassword(email: email, password: _pin.text);
      }
      if (mounted) setState(() {});
    } on FormatException catch (e) {
      setState(() => _error = e.message);
    } on AuthException catch (e) {
      setState(() => _error = e.message);
    } catch (_) {
      setState(() => _error = 'Connexion impossible. Vérifiez le réseau et réessayez.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        body: Center(child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 460),
          child: Card(margin: const EdgeInsets.all(20), child: Padding(
            padding: const EdgeInsets.all(26), child: Column(mainAxisSize: MainAxisSize.min, children: [
              Image.asset('assets/logo.png', height: 130),
              const SizedBox(height: 8),
              const Text('Gérez simplement votre commerce', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: _brandGreen)),
              const SizedBox(height: 22),
              TextField(controller: _phone, keyboardType: TextInputType.phone, decoration: const InputDecoration(labelText: 'Téléphone burkinabè', prefixText: '+226 ', border: OutlineInputBorder())),
              const SizedBox(height: 12),
              TextField(controller: _pin, obscureText: true, keyboardType: TextInputType.number, maxLength: 6, decoration: const InputDecoration(labelText: 'Code PIN à 6 chiffres', border: OutlineInputBorder())),
              if (_error != null) Text(_error!, style: const TextStyle(color: Colors.red)),
              const SizedBox(height: 10),
              SizedBox(width: double.infinity, child: FilledButton(onPressed: _busy ? null : () => _submit(create: false), child: Text(_busy ? 'Connexion…' : 'Se connecter'))),
              TextButton(onPressed: _busy ? null : () => _submit(create: true), child: const Text('Créer mon compte')),
              TextButton(onPressed: widget.onDemo, child: const Text('Essayer en mode démonstration')),
            ]),
          )),
        )),
      );
}

class LocalStore {
  LocalStore._();
  static final instance = LocalStore._();
  Database? _db;
  String? _scope;
  Database get db => _db!;

  Future<void> open({String scope = 'demo', Directory? rootOverride}) async {
    if (_db != null && _scope == scope) return;
    await _db?.close();
    final root = rootOverride ?? await getApplicationSupportDirectory();
    final safeScope = scope.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');
    _db = await openDatabase(p.join(root.path, 'gluck_one_$safeScope.sqlite'),
        version: 2, onCreate: (db, _) async {
      await db.execute(
          '''CREATE TABLE products(id TEXT PRIMARY KEY, name TEXT NOT NULL, sku TEXT, category TEXT, unit TEXT NOT NULL, purchase_price INTEGER NOT NULL, average_cost INTEGER NOT NULL, retail_price INTEGER NOT NULL, wholesale_price INTEGER, stock_milli INTEGER NOT NULL, alert_milli INTEGER NOT NULL, archived INTEGER NOT NULL DEFAULT 0, updated_at TEXT NOT NULL)''');
      await db.execute(
          '''CREATE TABLE sales(id TEXT PRIMARY KEY, operation_id TEXT UNIQUE NOT NULL, occurred_at TEXT NOT NULL, total INTEGER NOT NULL, paid INTEGER NOT NULL, payment_method TEXT NOT NULL, customer TEXT, due_date TEXT)''');
      await db.execute(
          '''CREATE TABLE sale_items(id INTEGER PRIMARY KEY AUTOINCREMENT, sale_id TEXT NOT NULL, product_id TEXT NOT NULL, product_name TEXT NOT NULL, quantity_milli INTEGER NOT NULL, unit_price INTEGER NOT NULL, unit_cost INTEGER NOT NULL)''');
      await db.execute(
          '''CREATE TABLE expenses(id TEXT PRIMARY KEY, operation_id TEXT UNIQUE NOT NULL, label TEXT NOT NULL, category TEXT NOT NULL, amount INTEGER NOT NULL, occurred_at TEXT NOT NULL)''');
      await db.execute(
          '''CREATE TABLE purchases(id TEXT PRIMARY KEY, operation_id TEXT UNIQUE NOT NULL, occurred_at TEXT NOT NULL, total INTEGER NOT NULL, paid INTEGER NOT NULL, supplier TEXT)''');
      await db.execute(
          '''CREATE TABLE purchase_items(id INTEGER PRIMARY KEY AUTOINCREMENT, purchase_id TEXT NOT NULL, product_id TEXT NOT NULL, product_name TEXT NOT NULL, quantity_milli INTEGER NOT NULL, unit_cost INTEGER NOT NULL)''');
      await db.execute(
          '''CREATE TABLE outbox(operation_id TEXT PRIMARY KEY, type TEXT NOT NULL, created_at TEXT NOT NULL, payload TEXT NOT NULL, synced INTEGER NOT NULL DEFAULT 0)''');
      await db.execute(
          '''CREATE TABLE sync_state(key TEXT PRIMARY KEY, value TEXT NOT NULL)''');
      await db.execute(
          '''CREATE TABLE sync_conflicts(operation_id TEXT PRIMARY KEY, entity_type TEXT NOT NULL, reason TEXT NOT NULL, status TEXT NOT NULL)''');
    }, onUpgrade: (db, oldVersion, newVersion) async {
      if (oldVersion < 2) {
        await db.execute('ALTER TABLE products ADD COLUMN sku TEXT');
        await db.execute('ALTER TABLE products ADD COLUMN category TEXT');
        await db.execute(
            'ALTER TABLE products ADD COLUMN archived INTEGER NOT NULL DEFAULT 0');
        await db.execute(
            '''CREATE TABLE purchases(id TEXT PRIMARY KEY, operation_id TEXT UNIQUE NOT NULL, occurred_at TEXT NOT NULL, total INTEGER NOT NULL, paid INTEGER NOT NULL, supplier TEXT)''');
        await db.execute(
            '''CREATE TABLE purchase_items(id INTEGER PRIMARY KEY AUTOINCREMENT, purchase_id TEXT NOT NULL, product_id TEXT NOT NULL, product_name TEXT NOT NULL, quantity_milli INTEGER NOT NULL, unit_cost INTEGER NOT NULL)''');
        await db.execute(
            '''CREATE TABLE sync_state(key TEXT PRIMARY KEY, value TEXT NOT NULL)''');
        await db.execute(
            '''CREATE TABLE sync_conflicts(operation_id TEXT PRIMARY KEY, entity_type TEXT NOT NULL, reason TEXT NOT NULL, status TEXT NOT NULL)''');
      }
    });
    _scope = scope;
  }

  static int toMilli(String raw) {
    final value = raw.trim().replaceAll(',', '.');
    if (!RegExp(r'^\d+(\.\d{1,3})?$').hasMatch(value)) throw const FormatException('Quantité invalide. Maximum trois décimales.');
    final parts = value.split('.');
    final fraction = parts.length == 1 ? 0 : int.parse(parts[1].padRight(3, '0'));
    return int.parse(parts[0]) * 1000 + fraction;
  }

  static String fromMilli(int value) {
    final whole = value ~/ 1000;
    final fraction = (value % 1000).toString().padLeft(3, '0').replaceFirst(RegExp(r'0+$'), '');
    return fraction.isEmpty ? '$whole' : '$whole,$fraction';
  }

  Future<List<Map<String, Object?>>> products() async => db.query('products', where: 'archived = 0', orderBy: 'name');
  Future<List<Map<String, Object?>>> sales() async => db.query('sales', orderBy: 'occurred_at DESC', limit: 50);

  Future<List<Map<String, Object?>>> purchases() async =>
      db.query('purchases', orderBy: 'occurred_at DESC', limit: 100);

  Future<void> addPurchase({
    required String productId,
    required int quantity,
    required int unitCost,
    required int paid,
    String? supplier,
  }) async {
    final id = _uuid.v4();
    final now = DateTime.now().toUtc().toIso8601String();
    await db.transaction((txn) async {
      final rows = await txn.query(
        'products',
        where: 'id = ?',
        whereArgs: [productId],
        limit: 1,
      );
      if (rows.isEmpty) throw StateError('Produit introuvable.');
      final product = rows.first;
      if (product['archived'] == 1) {
        throw StateError('Ce produit est archivé.');
      }
      if (quantity <= 0) throw StateError('La quantité doit être positive.');
      if (unitCost < 0) {
        throw StateError('Le coût unitaire ne peut pas être négatif.');
      }
      final total = calculateLineTotal(quantity, unitCost);
      if (paid < 0 || paid > total) {
        throw StateError('Le montant payé dépasse le montant de l’achat.');
      }

      final oldStock = product['stock_milli'] as int;
      final newStock = oldStock + quantity;
      final oldAverageCost = product['average_cost'] as int;
      final newAverageCost = newStock == 0
          ? unitCost
          : (oldStock * oldAverageCost + quantity * unitCost) ~/ newStock;
      final purchasePayload = {
        'operation_id': id,
        'occurred_at': now,
        'items': [
          {
            'product_id': productId,
            'quantity': fromMilli(quantity),
            'unit_cost': unitCost,
          }
        ],
        'amount_paid': paid,
        'supplier_name':
            supplier?.trim().isEmpty == true ? null : supplier?.trim(),
      };

      await txn.insert('purchases', {
        'id': id,
        'operation_id': id,
        'occurred_at': now,
        'total': total,
        'paid': paid,
        'supplier': purchasePayload['supplier_name'],
      });
      await txn.insert('purchase_items', {
        'purchase_id': id,
        'product_id': productId,
        'product_name': product['name'],
        'quantity_milli': quantity,
        'unit_cost': unitCost,
      });
      await txn.update(
        'products',
        {
          'stock_milli': newStock,
          'average_cost': newAverageCost,
          'purchase_price': unitCost,
          'updated_at': now,
        },
        where: 'id = ?',
        whereArgs: [productId],
      );
      await txn.insert('outbox', {
        'operation_id': id,
        'type': 'purchase.create',
        'created_at': now,
        'payload': jsonEncode(purchasePayload),
      });
    });
  }

  Future<String?> get lastPullAt async {
    final rows = await db.query('sync_state',
        columns: ['value'],
        where: 'key = ?',
        whereArgs: ['last_pull_at'],
        limit: 1);
    return rows.isEmpty ? null : rows.first['value'] as String;
  }

  static int _number(dynamic value) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    throw const FormatException('Nombre reçu du serveur invalide.');
  }

  Future<bool> applyRemoteChanges(Map<String, dynamic> changes) async {
    final serverTime = changes['server_time'];
    if (serverTime is! String) {
      throw const FormatException('Horodatage serveur absent.');
    }
    DateTime.parse(serverTime);
    List<Map<String, dynamic>> rows(String key) {
      final value = changes[key];
      if (value is! List) throw FormatException('Liste $key absente.');
      return value.map((row) {
        if (row is! Map) throw FormatException('Élément $key invalide.');
        return Map<String, dynamic>.from(row);
      }).toList();
    }

    final products = rows('products');
    final sales = rows('sales');
    final purchases = rows('purchases');
    final expenses = rows('expenses');
    final conflicts = rows('conflicts');
    final rawHasMore = changes['has_more'];
    if (rawHasMore is! Map<String, dynamic> ||
        !['products', 'sales', 'purchases', 'expenses', 'conflicts']
            .every((key) => rawHasMore[key] is bool)) {
      throw const FormatException('Indicateurs de pagination serveur absents ou invalides.');
    }
    final hasMore = rawHasMore.values.any((value) => value == true);

    await db.transaction((txn) async {
      for (final product in products) {
        await txn.insert(
            'products',
            {
              'id': product['id'],
              'name': product['name'],
              'sku': product['sku'],
              'category': product['category'],
              'unit': product['unit'],
              'purchase_price': _number(product['purchase_price']),
              'average_cost':
                  _number(product['average_cost'] ?? product['purchase_price']),
              'retail_price': _number(product['retail_price']),
              'wholesale_price': product['wholesale_price'] == null
                  ? null
                  : _number(product['wholesale_price']),
              'stock_milli': toMilli(product['stock_quantity'].toString()),
              'alert_milli':
                  toMilli((product['alert_threshold'] ?? '0').toString()),
              'archived': product['archived'] == true ? 1 : 0,
              'updated_at': product['updated_at'],
            },
            conflictAlgorithm: ConflictAlgorithm.replace);
      }

      for (final sale in sales) {
        final operationId = sale['operation_id'] as String;
        await txn.insert(
            'sales',
            {
              'id': operationId,
              'operation_id': operationId,
              'occurred_at': sale['occurred_at'],
              'total': _number(sale['total_amount']),
              'paid': _number(sale['amount_paid']),
              'payment_method': sale['payment_method'],
              'customer': sale['customer_name'],
              'due_date': sale['due_date'],
            },
            conflictAlgorithm: ConflictAlgorithm.replace);
        await txn.delete('sale_items',
            where: 'sale_id = ?', whereArgs: [operationId]);
        for (final rawItem in sale['items'] as List) {
          final item = Map<String, dynamic>.from(rawItem as Map);
          await txn.insert('sale_items', {
            'sale_id': operationId,
            'product_id': item['product_id'],
            'product_name': item['product_name'],
            'quantity_milli': toMilli(item['quantity'].toString()),
            'unit_price': _number(item['unit_price']),
            'unit_cost': _number(item['unit_cost']),
          });
        }
      }

      for (final purchase in purchases) {
        final operationId = purchase['operation_id'] as String;
        await txn.insert(
            'purchases',
            {
              'id': operationId,
              'operation_id': operationId,
              'occurred_at': purchase['occurred_at'],
              'total': _number(purchase['total_amount']),
              'paid': _number(purchase['amount_paid']),
              'supplier': purchase['supplier_name'],
            },
            conflictAlgorithm: ConflictAlgorithm.replace);
        await txn.delete('purchase_items',
            where: 'purchase_id = ?', whereArgs: [operationId]);
        for (final rawItem in purchase['items'] as List) {
          final item = Map<String, dynamic>.from(rawItem as Map);
          await txn.insert('purchase_items', {
            'purchase_id': operationId,
            'product_id': item['product_id'],
            'product_name': item['product_name'],
            'quantity_milli': toMilli(item['quantity'].toString()),
            'unit_cost': _number(item['unit_cost']),
          });
        }
      }

      for (final expense in expenses) {
        await txn.insert(
            'expenses',
            {
              'id': expense['operation_id'],
              'operation_id': expense['operation_id'],
              'label': expense['label'],
              'category': expense['category'],
              'amount': _number(expense['amount']),
              'occurred_at': expense['occurred_at'],
            },
            conflictAlgorithm: ConflictAlgorithm.replace);
      }

      for (final conflict in conflicts) {
        await txn.insert(
            'sync_conflicts',
            {
              'operation_id': conflict['operation_id'],
              'entity_type': conflict['entity_type'],
              'reason': conflict['reason'],
              'status': conflict['status'],
            },
            conflictAlgorithm: ConflictAlgorithm.replace);
      }
      if (!hasMore) {
        await txn.insert(
            'sync_state', {'key': 'last_pull_at', 'value': serverTime},
            conflictAlgorithm: ConflictAlgorithm.replace);
      }
    });
    return hasMore;
  }

  Future<void> close() async {
    await _db?.close();
    _db = null;
    _scope = null;
  }


  Future<void> addProduct({required String name, required String unit, required int cost,
    required int price, required int stock, required int alert}) async {
    final id = _uuid.v4();
    final now = DateTime.now().toUtc().toIso8601String();
    final payload = {'id': id, 'name': name.trim(), 'unit': unit.trim(), 'purchase_price': cost,
      'retail_price': price, 'wholesale_price': null, 'stock_quantity': fromMilli(stock), 'alert_threshold': fromMilli(alert)};
    await db.transaction((txn) async {
      await txn.insert('products', {'id': id, 'name': name.trim(), 'unit': unit.trim(),
        'purchase_price': cost, 'average_cost': cost, 'retail_price': price, 'wholesale_price': null,
        'stock_milli': stock, 'alert_milli': alert, 'updated_at': now});
      await txn.insert('outbox', {'operation_id': id, 'type': 'product.create', 'created_at': now, 'payload': jsonEncode(payload)});
    });
  }

  Future<void> addExpense({required String label, required String category, required int amount}) async {
    final id = _uuid.v4();
    final now = DateTime.now().toUtc().toIso8601String();
    final payload = {'operation_id': id, 'label': label, 'category': category, 'amount': amount, 'occurred_at': now};
    await db.transaction((txn) async {
      await txn.insert('expenses', {'id': id, 'operation_id': id, 'label': label, 'category': category, 'amount': amount, 'occurred_at': now});
      await txn.insert('outbox', {'operation_id': id, 'type': 'expense.create', 'created_at': now, 'payload': jsonEncode(payload)});
    });
  }

  Future<void> addSale({required String productId, required int quantity,
    required int unitPrice, required int paid, required String paymentMethod,
    String? customer, String? dueDate}) async {
    final id = _uuid.v4();
    final now = DateTime.now().toUtc().toIso8601String();
    await db.transaction((txn) async {
      final rows = await txn.query('products', where: 'id = ?', whereArgs: [productId], limit: 1);
      if (rows.isEmpty) throw StateError('Produit introuvable.');
      final product = rows.first;
      final stock = product['stock_milli'] as int;
      if (product['archived'] == 1) throw StateError('Ce produit est archivé.');
      if (quantity <= 0 || quantity > stock) throw StateError('Le stock disponible est insuffisant.');
      final total = quantity * unitPrice ~/ 1000;
      if (paid > total) throw StateError('Le montant reçu dépasse le total.');
      if (paid < total && (customer == null || customer.trim().isEmpty || dueDate == null)) {
        throw StateError('Pour une vente à crédit, indiquez le client et l’échéance.');
      }
      final payload = {'operation_id': id, 'occurred_at': now, 'items': [
        {'product_id': productId, 'quantity': fromMilli(quantity), 'unit_price': unitPrice}],
        'amount_paid': paid, 'payment_method': paymentMethod, 'customer_name': customer, 'due_date': dueDate};
      await txn.insert('sales', {'id': id, 'operation_id': id, 'occurred_at': now, 'total': total,
        'paid': paid, 'payment_method': paymentMethod, 'customer': customer, 'due_date': dueDate});
      await txn.insert('sale_items', {'sale_id': id, 'product_id': productId, 'product_name': product['name'],
        'quantity_milli': quantity, 'unit_price': unitPrice, 'unit_cost': product['average_cost']});
      await txn.update('products', {'stock_milli': stock - quantity, 'updated_at': now}, where: 'id = ?', whereArgs: [productId]);
      await txn.insert('outbox', {'operation_id': id, 'type': 'sale.create', 'created_at': now, 'payload': jsonEncode(payload)});
    });
  }

  Future<Map<String, int>> dailySummary() async {
    final now = DateTime.now().toUtc();
    final start = DateTime.utc(now.year, now.month, now.day).toIso8601String();
    final end = DateTime.utc(now.year, now.month, now.day + 1).toIso8601String();
    final sales = await db.query('sales', where: 'occurred_at >= ? AND occurred_at < ?', whereArgs: [start, end]);
    final expenses = await db.query('expenses', where: 'occurred_at >= ? AND occurred_at < ?', whereArgs: [start, end]);
    var revenue = 0, cash = 0, costs = 0, expenseTotal = 0;
    for (final sale in sales) {
      revenue += sale['total'] as int;
      cash += sale['paid'] as int;
      final items = await db.query('sale_items', where: 'sale_id = ?', whereArgs: [sale['id']]);
      for (final item in items) { costs += ((item['quantity_milli'] as int) * (item['unit_cost'] as int)) ~/ 1000; }
    }
    for (final expense in expenses) { expenseTotal += expense['amount'] as int; }
    final gross = revenue - costs;
    return {'revenue': revenue, 'cash_received': cash, 'receivables': revenue - cash,
      'expenses': expenseTotal, 'gross_profit': gross, 'estimated_profit': gross - expenseTotal,
      'cash_net_flow': cash - expenseTotal, 'sales_count': sales.length};
  }

  Future<int> pendingCount() async {
    final result = await db.rawQuery('SELECT COUNT(*) AS count FROM outbox WHERE synced = 0');
    return result.first['count'] as int;
  }

  Future<void> syncQueue() async {
    if (_apiBase.isEmpty || _supabaseUrl.isEmpty || _supabaseKey.isEmpty) {
      throw StateError('Configurez le backend et Supabase pour synchroniser.');
    }
    final token = Supabase.instance.client.auth.currentSession?.accessToken;
    if (token == null) {
      throw StateError('Connectez-vous avant de synchroniser.');
    }
    await syncWithTransport(apiBase: _apiBase, accessToken: token);
  }

  Future<void> syncWithTransport({
    required String apiBase,
    required String accessToken,
    http.Client? transport,
  }) async {
    final client = transport ?? http.Client();
    final base = apiBase.replaceFirst(RegExp(r'/+$'), '');
    try {
      while (true) {
        final queue = await db.query(
          'outbox',
          where: 'synced = 0',
          orderBy: 'created_at, rowid',
          limit: 100,
        );
        if (queue.isEmpty) break;
        final operations = queue
            .map((row) => {
                  'operation_id': row['operation_id'],
                  'type': row['type'],
                  'created_at': row['created_at'],
                  'payload': jsonDecode(row['payload'] as String)
                })
            .toList();
        final response = await client.post(
          Uri.parse('$base/api/v1/sync/push'),
          headers: {
            'Authorization': 'Bearer $accessToken',
            'Content-Type': 'application/json'
          },
          body: jsonEncode({'operations': operations}),
        );
        if (response.statusCode != 200) {
          final statusCode = response.statusCode;
          throw StateError('Synchronisation refusée ($statusCode).');
        }
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        final results = data['results'] as List;
        final accepted = results
            .where((result) => result['acknowledged'] == true)
            .map((result) => result['operation_id'] as String)
            .toSet();
        await db.transaction((txn) async {
          for (final id in accepted) {
            await txn.update('outbox', {'synced': 1},
                where: 'operation_id = ?', whereArgs: [id]);
          }
        });
        final unacknowledged =
            data['unacknowledged'] as int? ?? queue.length - accepted.length;
        if (unacknowledged > 0 || accepted.length != queue.length) {
          final status = data['subscription_status'] ?? '';
          throw StateError(
              '$unacknowledged opération(s) restent en attente. $status');
        }
      }

      final since = await lastPullAt;
      const cursorTimeKeys = <String, String>{
        'products': 'products_after_updated_at',
        'sales': 'sales_after_created_at',
        'purchases': 'purchases_after_created_at',
        'expenses': 'expenses_after_created_at',
        'conflicts': 'conflicts_after_created_at',
      };
      final cursors = <String, Map<String, String?>>{
        for (final key in cursorTimeKeys.keys) key: {'timestamp': null, 'id': null}
      };
      String? snapshot;
      while (true) {
        final query = <String, String>{
          'limit': '500',
          if (since != null) 'since': since,
          if (snapshot != null) 'snapshot': snapshot,
          for (final entry in cursorTimeKeys.entries)
            if (cursors[entry.key]!['timestamp'] != null) ...{
              entry.value: cursors[entry.key]!['timestamp']!,
              '${entry.key}_after_id': cursors[entry.key]!['id']!,
            },
        };
        final response = await client.get(
          Uri.parse('$base/api/v1/sync/pull').replace(queryParameters: query),
          headers: {'Authorization': 'Bearer $accessToken'},
        );
        if (response.statusCode != 200) {
          final statusCode = response.statusCode;
          throw StateError('Récupération serveur refusée ($statusCode).');
        }
        final body = jsonDecode(response.body);
        if (body is! Map<String, dynamic>) {
          throw const FormatException('Réponse de synchronisation invalide.');
        }
        snapshot ??= body['server_time'] as String?;
        final hasMore = await applyRemoteChanges(body);
        if (!hasMore) break;
        final next = body['next_cursors'];
        if (next is! Map<String, dynamic>) {
          throw const FormatException('Curseurs de pagination serveur absents.');
        }
        for (final key in cursors.keys) {
          final more = (body['has_more'] as Map<String, dynamic>)[key] == true;
          final rawCursor = next[key];
          if (rawCursor == null) {
            if (more) throw FormatException('Curseur de pagination $key absent.');
            continue;
          }
          if (rawCursor is! Map || rawCursor['timestamp'] is! String || rawCursor['id'] is! String) {
            throw FormatException('Curseur de pagination $key invalide.');
          }
          final oldCursor = cursors[key]!;
          if (oldCursor['timestamp'] == rawCursor['timestamp'] && oldCursor['id'] == rawCursor['id']) {
            throw FormatException('La pagination $key ne progresse pas.');
          }
          cursors[key] = {
            'timestamp': rawCursor['timestamp'] as String,
            'id': rawCursor['id'] as String,
          };
        }
      }
    } finally {
      if (transport == null) client.close();
    }
  }
}

class HomePage extends StatefulWidget {
  const HomePage({required this.demo, required this.onSignOut, super.key});
  final bool demo;
  final VoidCallback onSignOut;
  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  late final Future<void> _databaseReady = LocalStore.instance.open(
    scope: widget.demo ? 'demo' : Supabase.instance.client.auth.currentUser!.id,
  );
  int _tab = 0;
  String? _notice;
  Future<void> _refresh() async { if (mounted) setState(() {}); }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<void>(
      future: _databaseReady,
      builder: (context, snapshot) {
        if (snapshot.hasError) return Scaffold(body: Center(child: Text('Ouverture des données impossible : ${snapshot.error}')));
        if (snapshot.connectionState != ConnectionState.done) return const Scaffold(body: Center(child: CircularProgressIndicator()));
        return _buildHome(context);
      },
    );
  }

  Widget _buildHome(BuildContext context) {
    final pages = [DashboardPage(notice: _notice), ProductsPage(onChanged: _refresh),
      SalesPage(onChanged: _refresh), const PurchasesPage(),
      ExpensesPage(onChanged: _refresh), ReportsPage(),
      SubscriptionPage(demo: widget.demo)];
    return Scaffold(
      appBar: AppBar(title: Row(children: [Image.asset('assets/logo.png', width: 102, height: 46, fit: BoxFit.contain), const Spacer(), IconButton(tooltip: 'Synchroniser', onPressed: widget.demo ? null : () async {
        try { await LocalStore.instance.syncQueue(); setState(() => _notice = 'Synchronisation terminée.'); }
        catch (e) { setState(() => _notice = e.toString()); }
        await _refresh();
      }, icon: const Icon(Icons.sync)), IconButton(tooltip: 'Déconnexion', onPressed: widget.onSignOut, icon: const Icon(Icons.account_circle_outlined))]),
        bottom: widget.demo ? const PreferredSize(preferredSize: Size.fromHeight(28), child: ColoredBox(color: Color(0xFFFFF1CC), child: SizedBox(height: 28, child: Center(child: Text('Démonstration locale — aucune donnée n’est synchronisée'))))) : null),
      body: pages[_tab],
      bottomNavigationBar: NavigationBar(selectedIndex: _tab, onDestinationSelected: (value) => setState(() => _tab = value),
        destinations: const [NavigationDestination(icon: Icon(Icons.dashboard_outlined), label: 'Accueil'),
          NavigationDestination(icon: Icon(Icons.inventory_2_outlined), label: 'Produits'),
          NavigationDestination(icon: Icon(Icons.point_of_sale_outlined), label: 'Ventes'),
          NavigationDestination(icon: Icon(Icons.shopping_cart_outlined), label: 'Achats'),
          NavigationDestination(icon: Icon(Icons.receipt_long_outlined), label: 'Dépenses'),
          NavigationDestination(icon: Icon(Icons.bar_chart_outlined), label: 'Rapports'),
          NavigationDestination(icon: Icon(Icons.card_membership_outlined), label: 'Abonnement')]),
      floatingActionButton: _tab == 2
          ? FloatingActionButton.extended(onPressed: () => _saleDialog(context), icon: const Icon(Icons.add), label: const Text('Nouvelle vente'))
          : _tab == 3
              ? FloatingActionButton.extended(onPressed: () => _purchaseDialog(context), icon: const Icon(Icons.add), label: const Text('Nouvel achat'))
              : null,
    );
  }

  Future<void> _purchaseDialog(BuildContext context) async {
    final products = await LocalStore.instance.products();
    if (!context.mounted) return;
    if (products.isEmpty) {
      setState(() => _notice = 'Ajoutez d’abord un produit.');
      return;
    }
    String selected = products.first['id'] as String;
    final quantity = TextEditingController(text: '1');
    final unitCost = TextEditingController(
        text: (products.first['purchase_price'] as int).toString());
    final paid = TextEditingController();
    final supplier = TextEditingController();
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, refresh) => AlertDialog(
          title: const Text('Enregistrer un achat'),
          content: SizedBox(
            width: 420,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<String>(
                  initialValue: selected,
                  items: products
                      .map((product) => DropdownMenuItem(
                            value: product['id'] as String,
                            child: Text(product['name'] as String),
                          ))
                      .toList(),
                  onChanged: (value) {
                    if (value != null) {
                      refresh(() {
                        selected = value;
                        final product =
                            products.firstWhere((row) => row['id'] == value);
                        unitCost.text =
                            (product['purchase_price'] as int).toString();
                      });
                    }
                  },
                  decoration: const InputDecoration(labelText: 'Produit'),
                ),
                TextField(
                  controller: supplier,
                  decoration: const InputDecoration(
                      labelText: 'Fournisseur (facultatif)'),
                ),
                TextField(
                  controller: quantity,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                      labelText: 'Quantité (maximum 3 décimales)'),
                ),
                TextField(
                  controller: unitCost,
                  keyboardType: TextInputType.number,
                  decoration:
                      const InputDecoration(labelText: 'Coût unitaire en FCFA'),
                ),
                TextField(
                  controller: paid,
                  keyboardType: TextInputType.number,
                  decoration:
                      const InputDecoration(labelText: 'Montant payé en FCFA'),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Annuler'),
            ),
            FilledButton(
              onPressed: () async {
                try {
                  final product = products.firstWhere(
                    (row) => row['id'] == selected,
                  );
                  final qty = LocalStore.toMilli(quantity.text);
                  final cost = int.parse(unitCost.text);
                  final total = calculateLineTotal(qty, cost);
                  await LocalStore.instance.addPurchase(
                    productId: selected,
                    quantity: qty,
                    unitCost: cost,
                    paid:
                        paid.text.trim().isEmpty ? total : int.parse(paid.text),
                    supplier: supplier.text,
                  );
                  if (!dialogContext.mounted) return;
                  Navigator.pop(dialogContext);
                  await _refresh();
                  if (mounted) {
                    final productName = product['name'] as String;
                    setState(() => _notice =
                        'Achat enregistré; stock mis à jour pour $productName.');
                  }
                } catch (error) {
                  if (mounted) setState(() => _notice = error.toString());
                }
              },
              child: const Text('Enregistrer l’achat'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _saleDialog(BuildContext context) async {
    final products = await LocalStore.instance.products();
    if (!context.mounted) return;
    if (products.isEmpty) { setState(() => _notice = 'Ajoutez d’abord un produit.'); return; }
    String selected = products.first['id'] as String;
    final quantity = TextEditingController(text: '1');
    final paid = TextEditingController();
    final customer = TextEditingController();
    final due = TextEditingController();
    final form = GlobalKey<FormState>();
    await showDialog<void>(context: context, builder: (dialogContext) => StatefulBuilder(builder: (context, refresh) => AlertDialog(
      title: const Text('Enregistrer une vente'), content: SizedBox(width: 420, child: Form(key: form, child: Column(mainAxisSize: MainAxisSize.min, children: [
        DropdownButtonFormField<String>(initialValue: selected, items: products.map((x) => DropdownMenuItem(value: x['id'] as String, child: Text('${x['name']} (${LocalStore.fromMilli(x['stock_milli'] as int)})'))).toList(), onChanged: (v) { if (v != null) refresh(() => selected = v); }, decoration: const InputDecoration(labelText: 'Produit')),
        TextFormField(controller: quantity, decoration: const InputDecoration(labelText: 'Quantité'), keyboardType: TextInputType.number),
        TextFormField(controller: paid, decoration: const InputDecoration(labelText: 'Montant reçu (FCFA)'), keyboardType: TextInputType.number),
        TextField(controller: customer, decoration: const InputDecoration(labelText: 'Client (si crédit)')),
        TextField(controller: due, decoration: const InputDecoration(labelText: 'Échéance (AAAA-MM-JJ, si crédit)')),
      ]))), actions: [TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('Annuler')),
        FilledButton(onPressed: () async {
          try {
            final product = products.firstWhere((x) => x['id'] == selected);
            final qty = LocalStore.toMilli(quantity.text);
            final price = product['retail_price'] as int;
            final total = calculateLineTotal(qty, price);
            await LocalStore.instance.addSale(productId: selected, quantity: qty, unitPrice: price,
              paid: int.tryParse(paid.text) ?? total, paymentMethod: 'cash',
              customer: customer.text.isEmpty ? null : customer.text,
              dueDate: due.text.isEmpty ? null : '${due.text}T00:00:00Z');
            if (dialogContext.mounted) Navigator.pop(dialogContext);
            await _refresh();
          } catch (e) { setState(() => _notice = e.toString()); }
        }, child: const Text('Confirmer la vente'))])));
  }
}

class DashboardPage extends StatelessWidget {
  const DashboardPage({this.notice, super.key});
  final String? notice;
  @override
  Widget build(BuildContext context) => FutureBuilder<Map<String, int>>(
    future: LocalStore.instance.dailySummary(), builder: (context, snapshot) {
      final data = snapshot.data ?? {};
      return ListView(padding: const EdgeInsets.all(20), children: [
        Text('Bonjour 👋', style: Theme.of(context).textTheme.headlineMedium?.copyWith(color: _brandGreen, fontWeight: FontWeight.bold)),
        const Text('Voici les chiffres de votre commerce aujourd’hui.'),
        if (notice != null) Padding(padding: const EdgeInsets.only(top: 12), child: Text(notice!, style: const TextStyle(color: _brandGreen))),
        const SizedBox(height: 16),
        FutureBuilder<int>(future: LocalStore.instance.pendingCount(), builder: (_, pending) => _MetricCard(title: 'À synchroniser', value: '${pending.data ?? 0}', icon: Icons.cloud_upload_outlined, color: _brandGold)),
        Wrap(spacing: 12, runSpacing: 12, children: [
          _MetricCard(title: 'Chiffre d’affaires', value: _money(data['revenue'] ?? 0), icon: Icons.trending_up, color: _growthGreen),
          _MetricCard(title: 'Argent reçu', value: _money(data['cash_received'] ?? 0), icon: Icons.payments_outlined, color: _brandGreen),
          _MetricCard(title: 'Créances créées', value: _money(data['receivables'] ?? 0), icon: Icons.person_outline, color: _orange),
          _MetricCard(title: 'Dépenses', value: _money(data['expenses'] ?? 0), icon: Icons.receipt_long, color: Colors.redAccent),
          _MetricCard(title: 'Marge brute estimée', value: _money(data['gross_profit'] ?? 0), icon: Icons.show_chart, color: _brandGreen),
          _MetricCard(title: 'Bénéfice estimé', value: _money(data['estimated_profit'] ?? 0), icon: Icons.savings_outlined, color: _growthGreen),
        ]),
        const SizedBox(height: 12),
        Card(child: Padding(padding: const EdgeInsets.all(16), child: Text('Trésorerie nette du jour : ${_money(data['cash_net_flow'] ?? 0)}\nC’est le mouvement de trésorerie enregistré aujourd’hui, pas le solde total en caisse.', style: const TextStyle(height: 1.5)))),
        const SizedBox(height: 12),
        Card(child: ListTile(leading: const Icon(Icons.inventory_2_outlined, color: _brandGreen), title: const Text('Produits en stock'), trailing: FutureBuilder<List<Map<String, Object?>>>(future: LocalStore.instance.products(), builder: (_, value) => Text('${value.data?.length ?? 0}')))),
        Text('Les estimations dépendent des coûts d’achat saisis.', style: Theme.of(context).textTheme.bodySmall),
      ]);
    });
}

class _MetricCard extends StatelessWidget {
  const _MetricCard({required this.title, required this.value, required this.icon, required this.color});
  final String title, value;
  final IconData icon;
  final Color color;
  @override
  Widget build(BuildContext context) => SizedBox(width: 245, child: Card(child: Padding(padding: const EdgeInsets.all(16), child: Row(children: [
    CircleAvatar(backgroundColor: color.withValues(alpha: .12), child: Icon(icon, color: color)), const SizedBox(width: 12),
    Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(title, style: const TextStyle(color: Colors.black54)), const SizedBox(height: 4), Text(value, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: _brandGreen))]))]))));
}

class ProductsPage extends StatefulWidget {
  const ProductsPage({required this.onChanged, super.key});
  final Future<void> Function() onChanged;
  @override
  State<ProductsPage> createState() => _ProductsPageState();
}

class _ProductsPageState extends State<ProductsPage> {
  Future<void> _add() async {
    final name = TextEditingController(), unit = TextEditingController(text: 'unité'), cost = TextEditingController(text: '0'), price = TextEditingController(text: '0'), stock = TextEditingController(text: '0'), alert = TextEditingController(text: '0');
    final key = GlobalKey<FormState>();
    await showDialog<void>(context: context, builder: (context) => AlertDialog(title: const Text('Ajouter un produit'), content: SizedBox(width: 400, child: Form(key: key, child: Column(mainAxisSize: MainAxisSize.min, children: [
      TextFormField(controller: name, decoration: const InputDecoration(labelText: 'Nom du produit'), validator: (v) => (v == null || v.trim().isEmpty) ? 'Nom obligatoire' : null),
      TextFormField(controller: unit, decoration: const InputDecoration(labelText: 'Unité (sac, carton…)')),
      TextFormField(controller: cost, decoration: const InputDecoration(labelText: 'Prix d’achat (FCFA)'), keyboardType: TextInputType.number),
      TextFormField(controller: price, decoration: const InputDecoration(labelText: 'Prix de vente détail (FCFA)'), keyboardType: TextInputType.number),
      TextFormField(controller: stock, decoration: const InputDecoration(labelText: 'Stock initial'), keyboardType: TextInputType.number),
      TextFormField(controller: alert, decoration: const InputDecoration(labelText: 'Seuil d’alerte'), keyboardType: TextInputType.number),
    ]))), actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('Annuler')), FilledButton(onPressed: () async {
      if (!key.currentState!.validate()) return;
      try { await LocalStore.instance.addProduct(name: name.text, unit: unit.text, cost: int.parse(cost.text), price: int.parse(price.text), stock: LocalStore.toMilli(stock.text), alert: LocalStore.toMilli(alert.text)); if (!context.mounted) return; Navigator.pop(context); await widget.onChanged(); if (!mounted) return; setState(() {}); }
      catch (e) { if (!context.mounted) return; ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString()))); }
    }, child: const Text('Enregistrer'))]));
  }
  @override
  Widget build(BuildContext context) => Scaffold(floatingActionButton: FloatingActionButton.extended(onPressed: _add, icon: const Icon(Icons.add), label: const Text('Ajouter un produit')), body: FutureBuilder<List<Map<String, Object?>>>(future: LocalStore.instance.products(), builder: (context, snapshot) {
    if (snapshot.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
    final rows = snapshot.data ?? [];
    if (rows.isEmpty) return const Center(child: Text('Aucun produit. Ajoutez votre premier article.'));
    return ListView(padding: const EdgeInsets.all(16), children: [Text('Mes produits', style: Theme.of(context).textTheme.headlineSmall), ...rows.map((x) => Card(child: ListTile(title: Text(x['name'] as String), subtitle: Text('${x['unit']} • Achat ${_money(x['purchase_price'] as int)} • Vente ${_money(x['retail_price'] as int)}'), trailing: Text('${LocalStore.fromMilli(x['stock_milli'] as int)}\n${x['unit']}', textAlign: TextAlign.end))))]);
  }));
}

class SalesPage extends StatelessWidget {
  const SalesPage({required this.onChanged, super.key});
  final Future<void> Function() onChanged;
  @override
  Widget build(BuildContext context) => FutureBuilder<List<Map<String, Object?>>>(future: LocalStore.instance.sales(), builder: (context, snapshot) {
    final rows = snapshot.data ?? [];
    return ListView(padding: const EdgeInsets.all(16), children: [Text('Ventes récentes', style: Theme.of(context).textTheme.headlineSmall), if (rows.isEmpty) const Padding(padding: EdgeInsets.all(20), child: Text('Aucune vente enregistrée.')), ...rows.map((sale) => Card(child: ListTile(leading: const Icon(Icons.point_of_sale, color: _growthGreen), title: Text(_money(sale['total'] as int)), subtitle: Text('${DateTime.parse(sale['occurred_at'] as String).toLocal()} • reçu ${_money(sale['paid'] as int)}'), trailing: Text((sale['total'] as int) == (sale['paid'] as int) ? 'Payée' : 'Crédit'))))]);
  });
}

class PurchasesPage extends StatelessWidget {
  const PurchasesPage({super.key});

  @override
  Widget build(BuildContext context) =>
      FutureBuilder<List<Map<String, Object?>>>(
        future: LocalStore.instance.purchases(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            final errorText = snapshot.error.toString();
            return Center(child: Text('Achats indisponibles : $errorText'));
          }
          final rows = snapshot.data ?? [];
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Text('Achats et approvisionnements',
                  style: Theme.of(context).textTheme.headlineSmall),
              if (rows.isEmpty)
                const Padding(
                  padding: EdgeInsets.all(20),
                  child: Text('Aucun achat enregistré.'),
                ),
              ...rows.map((purchase) {
                final total = purchase['total'] as int;
                final paid = purchase['paid'] as int;
                final supplier = purchase['supplier'] as String?;
                final supplierLabel = supplier?.isNotEmpty == true
                    ? supplier!
                    : 'Fournisseur non renseigné';
                final paidText = _money(paid);
                final debtText = _money(total - paid);
                return Card(
                  child: ListTile(
                    leading: const Icon(Icons.shopping_cart_outlined,
                        color: _growthGreen),
                    title: Text(_money(total)),
                    subtitle: Text('$supplierLabel • reçu $paidText'),
                    trailing: Text(total == paid ? 'Payé' : 'Dette $debtText'),
                  ),
                );
              }),
            ],
          );
        },
      );
}

class ExpensesPage extends StatefulWidget {
  const ExpensesPage({required this.onChanged, super.key});
  final Future<void> Function() onChanged;
  @override
  State<ExpensesPage> createState() => _ExpensesPageState();
}

class _ExpensesPageState extends State<ExpensesPage> {
  Future<void> _add() async {
    final label = TextEditingController(), amount = TextEditingController();
    await showDialog<void>(context: context, builder: (context) => AlertDialog(title: const Text('Nouvelle dépense'), content: Column(mainAxisSize: MainAxisSize.min, children: [TextField(controller: label, decoration: const InputDecoration(labelText: 'Motif (transport, loyer…)')), TextField(controller: amount, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Montant en FCFA'))]), actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('Annuler')), FilledButton(onPressed: () async { try { await LocalStore.instance.addExpense(label: label.text, category: 'autre', amount: int.parse(amount.text)); if (!context.mounted) return; Navigator.pop(context); await widget.onChanged(); if (!mounted) return; setState(() {}); } catch (e) { if (!context.mounted) return; ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString()))); } }, child: const Text('Enregistrer'))]));
  }
  @override
  Widget build(BuildContext context) => Scaffold(floatingActionButton: FloatingActionButton.extended(onPressed: _add, icon: const Icon(Icons.add), label: const Text('Ajouter une dépense')), body: FutureBuilder<List<Map<String, Object?>>>(future: LocalStore.instance.db.query('expenses', orderBy: 'occurred_at DESC', limit: 100), builder: (context, snapshot) {
    final rows = snapshot.data ?? [];
    return ListView(padding: const EdgeInsets.all(16), children: [Text('Dépenses', style: Theme.of(context).textTheme.headlineSmall), if (rows.isEmpty) const Text('Aucune dépense enregistrée.'), ...rows.map((x) => Card(child: ListTile(title: Text(x['label'] as String), subtitle: Text(x['category'] as String), trailing: Text(_money(x['amount'] as int)))))]);
  }));
}

class ReportsPage extends StatelessWidget {
  const ReportsPage({super.key});
  @override
  Widget build(BuildContext context) => FutureBuilder<Map<String, int>>(future: LocalStore.instance.dailySummary(), builder: (context, snapshot) {
    final data = snapshot.data ?? {};
    return ListView(padding: const EdgeInsets.all(20), children: [Text('Résumé du jour', style: Theme.of(context).textTheme.headlineSmall), const SizedBox(height: 12),
      _ReportLine(label: 'Ventes (chiffre d’affaires)', value: _money(data['revenue'] ?? 0)),
      _ReportLine(label: 'Argent effectivement reçu', value: _money(data['cash_received'] ?? 0)),
      _ReportLine(label: 'Coût des produits vendus', value: _money((data['revenue'] ?? 0) - (data['gross_profit'] ?? 0))),
      _ReportLine(label: 'Marge brute estimée', value: _money(data['gross_profit'] ?? 0)),
      _ReportLine(label: 'Dépenses courantes', value: _money(data['expenses'] ?? 0)),
      _ReportLine(label: 'Bénéfice estimé', value: _money(data['estimated_profit'] ?? 0)),
      const SizedBox(height: 12), const Text('Rapport local simple. Les PDF/CSV et périodes détaillées sont à connecter aux routes Standard/Basique du backend.')]);
  });
}

class _ReportLine extends StatelessWidget {
  const _ReportLine({required this.label, required this.value});
  final String label, value;
  @override
  Widget build(BuildContext context) => Card(child: ListTile(title: Text(label), trailing: Text(value, style: const TextStyle(fontWeight: FontWeight.bold, color: _brandGreen))));
}

class SubscriptionPage extends StatefulWidget {
  const SubscriptionPage({required this.demo, super.key});
  final bool demo;
  @override
  State<SubscriptionPage> createState() => _SubscriptionPageState();
}

class _SubscriptionPageState extends State<SubscriptionPage> {
  Map<String, dynamic>? _subscription;
  List<dynamic> _plans = [];
  List<dynamic> _payments = [];
  bool _loading = false;
  String? _error;
  String _method = 'orange_money';
  String? _planCode;
  int _months = 1;
  final _reference = TextEditingController();

  @override
  void initState() {
    super.initState();
    if (!widget.demo) { _load(); }
  }

  @override
  void dispose() { _reference.dispose(); super.dispose(); }

  Future<Map<String, dynamic>> _get(String path) async {
    if (_apiBase.isEmpty) throw StateError('Le backend n’est pas configuré (API_BASE_URL).');
    final token = Supabase.instance.client.auth.currentSession?.accessToken;
    if (token == null) throw StateError('Session utilisateur absente.');
    final response = await http.get(Uri.parse('$_apiBase/api/v1/$path'),
      headers: {'Authorization': 'Bearer $token'});
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw StateError('Backend (${response.statusCode}) : ${response.body}');
    }
    return jsonDecode(response.body) as Map<String, dynamic>;
  }

  Future<void> _load() async {
    setState(() { _loading = true; _error = null; });
    try {
      final results = await Future.wait([
        _get('subscription/me'), _get('subscription/plans'),
        _getList('subscription/payments/me'),
      ]);
      if (!mounted) return;
      setState(() {
        _subscription = results[0] as Map<String, dynamic>;
        _plans = (results[1] as Map<String, dynamic>)['plans'] as List<dynamic>? ?? [];
        _payments = results[2] as List<dynamic>;
        _planCode ??= (_plans.cast<Map<String, dynamic>>().where((p) => p['code'] != 'discovery').firstOrNull?['code'] as String?);
      });
    } catch (error) {
      if (mounted) setState(() => _error = error.toString());
    } finally { if (mounted) setState(() => _loading = false); }
  }

  Future<List<dynamic>> _getList(String path) async {
    if (_apiBase.isEmpty) throw StateError('Le backend n’est pas configuré (API_BASE_URL).');
    final token = Supabase.instance.client.auth.currentSession?.accessToken;
    if (token == null) throw StateError('Session utilisateur absente.');
    final response = await http.get(Uri.parse('$_apiBase/api/v1/$path'),
      headers: {'Authorization': 'Bearer $token'});
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw StateError('Backend (${response.statusCode}) : ${response.body}');
    }
    return jsonDecode(response.body) as List<dynamic>;
  }

  Future<void> _submitPaymentRequest() async {
    final plan = _plans.cast<Map<String, dynamic>>().where((p) => p['code'] == _planCode).firstOrNull;
    if (plan == null || _reference.text.trim().length < 4) {
      setState(() => _error = 'Choisissez une formule et saisissez la référence fournie après le paiement.');
      return;
    }
    final amount = (plan['monthly_price'] as num).toInt() * _months;
    final confirmed = await showDialog<bool>(context: context, builder: (context) => AlertDialog(
      title: const Text('Déclarer le paiement'),
      content: Text('Confirmez-vous avoir payé $amount FCFA pour ${plan['label']} ($_months mois) ? Vérifiez les coordonnées marchand GLUCK ONE avant tout transfert. Cette demande restera en attente de vérification.'),
      actions: [TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Annuler')),
        FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Confirmer'))],
    ));
    if (confirmed != true || !mounted) return;
    setState(() { _loading = true; _error = null; });
    try {
      final token = Supabase.instance.client.auth.currentSession?.accessToken;
      if (_apiBase.isEmpty || token == null) throw StateError('Backend ou session utilisateur indisponible.');
      final response = await http.post(Uri.parse('$_apiBase/api/v1/subscription/payment-requests'),
        headers: {'Authorization': 'Bearer $token', 'Content-Type': 'application/json'},
        body: jsonEncode({'plan_code': _planCode, 'months': _months, 'amount': amount,
          'payment_method': _method, 'reference': _reference.text.trim()}));
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw StateError('Backend (${response.statusCode}) : ${response.body}');
      }
      _reference.clear();
      await _load();
    } catch (error) { if (mounted) setState(() => _error = error.toString()); }
    finally { if (mounted) setState(() => _loading = false); }
  }

  @override
  Widget build(BuildContext context) {
    if (widget.demo) {
      return ListView(padding: const EdgeInsets.all(20), children: [
        Text('Abonnement', style: Theme.of(context).textTheme.headlineSmall),
        const Card(child: ListTile(leading: Icon(Icons.info_outline), title: Text('Données d’abonnement non disponibles en démonstration'),
          subtitle: Text('La démo locale ne contacte pas le backend et ne présente aucun droit ou paiement simulé.'))),
      ]);
    }
    final current = _subscription;
    final quota = (current?['quota_usage'] as Map<String, dynamic>?) ?? {};
    final features = (current?['feature_access'] as List<dynamic>?) ?? [];
    final selectedPlan = _plans.cast<Map<String, dynamic>>().where((p) => p['code'] == _planCode).firstOrNull;
    return RefreshIndicator(onRefresh: _load, child: ListView(padding: const EdgeInsets.all(16), children: [
      Row(children: [Expanded(child: Text('Abonnement', style: Theme.of(context).textTheme.headlineSmall)),
        IconButton(onPressed: _loading ? null : _load, tooltip: 'Actualiser', icon: const Icon(Icons.refresh))]),
      if (_loading) const LinearProgressIndicator(),
      if (_error != null) Card(color: Colors.red.shade50, child: Padding(padding: const EdgeInsets.all(12), child: Text(_error!))),
      if (current == null && _error != null) const Text('Les données réelles de formule ne sont pas chargées.'),
      if (current != null) ...[
        Card(child: ListTile(leading: const Icon(Icons.card_membership, color: _brandGreen),
          title: Text('${(current['plan'] as Map<String, dynamic>)['label']} · ${_money(((current['plan'] as Map<String, dynamic>)['monthly_price'] as num).toInt())}/mois'),
          subtitle: Text('État : ${current['status']}\nÉchéance : ${current['expires_at'] ?? 'aucune'} · Délai de grâce : ${current['grace_days']} jours'), isThreeLine: true)),
        Text('Quotas utilisés', style: Theme.of(context).textTheme.titleLarge),
        ...quota.entries.map((entry) { final value = entry.value as Map<String, dynamic>; return Card(child: ListTile(
          title: Text(_quotaLabel(entry.key)), trailing: Text(value['used'] == null ? 'Suivi indisponible' : '${value['used']} / ${value['limit']}'),
          subtitle: Text(value['remaining'] == null ? '${value['status']}' : 'Restant : ${value['remaining']}'))); }),
        Text('Fonctionnalités', style: Theme.of(context).textTheme.titleLarge),
        ...features.map((raw) { final item = raw as Map<String, dynamic>; final implemented = item['technical_status'] == 'available'; final entitled = item['plan_entitled'] == true;
          return ListTile(dense: true, leading: Icon(implemented && entitled ? Icons.check_circle : Icons.info_outline,
              color: implemented && entitled ? _growthGreen : Colors.grey), title: Text(item['description'] as String),
            subtitle: Text('${entitled ? 'Incluse' : 'Non incluse'} · ${item['status_message']}')); }),
      ],
      const Divider(height: 32), Text('Demander une formule payante', style: Theme.of(context).textTheme.titleLarge),
      const Text('Effectuez le paiement auprès du marchand officiel et renseignez sa référence. Ne transférez aucun fonds sans avoir confirmé les coordonnées GLUCK ONE.'),
      if (_plans.isNotEmpty) DropdownButtonFormField<String>(initialValue: _planCode,
        decoration: const InputDecoration(labelText: 'Formule'),
        items: _plans.cast<Map<String, dynamic>>().where((p) => p['code'] != 'discovery' && p['active'] == true)
          .map((p) => DropdownMenuItem(value: p['code'] as String, child: Text('${p['label']} · ${_money((p['monthly_price'] as num).toInt())}/mois'))).toList(),
        onChanged: (value) => setState(() => _planCode = value)),
      DropdownButtonFormField<int>(initialValue: _months, decoration: const InputDecoration(labelText: 'Durée'),
        items: List.generate(12, (i) => i + 1).map((m) => DropdownMenuItem(value: m, child: Text('$m mois'))).toList(),
        onChanged: (value) => setState(() => _months = value ?? 1)),
      DropdownButtonFormField<String>(initialValue: _method, decoration: const InputDecoration(labelText: 'Moyen utilisé'),
        items: const {'orange_money':'Orange Money','moov_money':'Moov Money','telecel_money':'Telecel Money','wave':'Wave'}.entries
          .map((e) => DropdownMenuItem(value: e.key, child: Text(e.value))).toList(), onChanged: (value) => setState(() => _method = value ?? _method)),
      TextFormField(controller: _reference, decoration: const InputDecoration(labelText: 'Référence de transaction'), maxLength: 120),
      if (selectedPlan != null) Text('Montant à déclarer : ${_money((selectedPlan['monthly_price'] as num).toInt() * _months)}'),
      FilledButton.icon(onPressed: _loading ? null : _submitPaymentRequest,
        icon: const Icon(Icons.receipt_long), label: const Text('Déclarer un paiement déjà effectué')),
      Text('Historique des demandes', style: Theme.of(context).textTheme.titleLarge),
      if (_payments.isEmpty) const Text('Aucune demande enregistrée.'),
      ..._payments.map((raw) { final payment = raw as Map<String, dynamic>; return Card(child: ListTile(
        title: Text('${payment['plan_code'] ?? '—'} · ${_money((payment['amount'] as num).toInt())}'),
        subtitle: Text('${payment['payment_method']} · ${payment['reference']} · ${payment['created_at']}'),
        trailing: Text(payment['status'] as String))); }),
    ]));
  }

  String _quotaLabel(String key) => switch (key) {
    'products' => 'Produits', 'operations_month' => 'Opérations ce mois-ci',
    'open_credits' => 'Crédits clients ouverts', 'history_days' => 'Historique',
    'voice_minutes' => 'Minutes vocales', _ => key,
  };
}

String _money(int value) => '${value.toString().replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => ' ')} FCFA';

