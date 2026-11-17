import 'package:flutter_test/flutter_test.dart';
import 'package:gluck_one_app/secure_auth_storage.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class FakePrivateValueStore implements PrivateValueStore {
  final values = <String, String>{};

  @override
  Future<void> delete(String key) async => values.remove(key);

  @override
  Future<String?> read(String key) async => values[key];

  @override
  Future<void> write(String key, String value) async => values[key] = value;
}

class FakeLegacySessionStore implements LegacySessionValueStore {
  FakeLegacySessionStore(this.value);

  String? value;

  @override
  Future<void> delete() async => value = null;

  @override
  Future<void> initialize() async {}

  @override
  Future<String?> read() async => value;
}

class FakeLegacyPkceStorage extends GotrueAsyncStorage {
  final values = <String, String>{};

  @override
  Future<String?> getItem({required String key}) async => values[key];

  @override
  Future<void> removeItem({required String key}) async => values.remove(key);

  @override
  Future<void> setItem({required String key, required String value}) async =>
      values[key] = value;
}

void main() {
  test(
    'migrates existing Supabase session before removing plain preferences',
    () async {
      final secure = FakePrivateValueStore();
      final legacy = FakeLegacySessionStore(
        '{"access_token":"token","refresh_token":"refresh"}',
      );
      final storage = CimeSecureSessionStorage(
        projectRef: 'staging-ref',
        store: secure,
        legacy: legacy,
      );

      await storage.initialize();

      expect(await storage.hasAccessToken(), isTrue);
      expect(await storage.accessToken(), contains('refresh_token'));
      expect(legacy.value, isNull);
      expect(secure.values.keys, contains('cime.supabase.staging-ref.session'));
    },
  );

  test('deletes secure session on logout', () async {
    final secure = FakePrivateValueStore();
    final storage = CimeSecureSessionStorage(
      projectRef: 'staging-ref',
      store: secure,
      legacy: FakeLegacySessionStore(null),
    );
    await storage.initialize();
    await storage.persistSession('{"refresh_token":"secret"}');
    await storage.removePersistedSession();
    expect(await storage.hasAccessToken(), isFalse);
  });

  test('stores PKCE verifier in the secure value store', () async {
    final secure = FakePrivateValueStore();
    final legacy = FakeLegacyPkceStorage();
    final storage = CimeSecurePkceStorage(
      projectRef: 'staging-ref',
      store: secure,
      legacy: legacy,
    );
    await storage.setItem(key: 'verifier', value: 'high-entropy-value');
    expect(await storage.getItem(key: 'verifier'), 'high-entropy-value');
    expect(
      secure.values.keys,
      contains('cime.supabase.staging-ref.pkce.verifier'),
    );
    await storage.removeItem(key: 'verifier');
    expect(await storage.getItem(key: 'verifier'), isNull);
  });
}
