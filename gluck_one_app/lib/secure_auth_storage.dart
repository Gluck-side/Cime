import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

abstract interface class PrivateValueStore {
  Future<String?> read(String key);
  Future<void> write(String key, String value);
  Future<void> delete(String key);
}

class DevicePrivateValueStore implements PrivateValueStore {
  DevicePrivateValueStore([FlutterSecureStorage? storage])
    : _storage = storage ?? const FlutterSecureStorage();

  final FlutterSecureStorage _storage;

  @override
  Future<String?> read(String key) => _storage.read(key: key);

  @override
  Future<void> write(String key, String value) =>
      _storage.write(key: key, value: value);

  @override
  Future<void> delete(String key) => _storage.delete(key: key);
}

abstract interface class LegacySessionValueStore {
  Future<void> initialize();
  Future<String?> read();
  Future<void> delete();
}

class SharedPreferencesSessionValueStore implements LegacySessionValueStore {
  SharedPreferencesSessionValueStore(this.projectRef);

  final String projectRef;
  late final SharedPreferencesLocalStorage _storage;

  @override
  Future<void> initialize() async {
    _storage = SharedPreferencesLocalStorage(
      persistSessionKey: 'sb-$projectRef-auth-token',
    );
    await _storage.initialize();
  }

  @override
  Future<String?> read() => _storage.accessToken();

  @override
  Future<void> delete() => _storage.removePersistedSession();
}

/// Supabase's complete session JSON is stored in the platform secure vault.
/// On first start, migrate an existing SharedPreferences session and erase the
/// unencrypted copy only after secure storage confirms the write.
class CimeSecureSessionStorage extends LocalStorage {
  CimeSecureSessionStorage({
    required this.projectRef,
    PrivateValueStore? store,
    LegacySessionValueStore? legacy,
  }) : _store = store ?? DevicePrivateValueStore(),
       _legacy = legacy ?? SharedPreferencesSessionValueStore(projectRef);

  final String projectRef;
  final PrivateValueStore _store;
  final LegacySessionValueStore _legacy;
  String get _key => 'cime.supabase.$projectRef.session';
  String? _session;

  @override
  Future<void> initialize() async {
    _session = await _store.read(_key);
    await _legacy.initialize();
    if (_session != null) {
      await _legacy.delete();
    } else {
      final previous = await _legacy.read();
      if (previous != null && previous.isNotEmpty) {
        await _store.write(_key, previous);
        _session = await _store.read(_key);
        if (_session == previous) await _legacy.delete();
      }
    }
  }

  @override
  Future<bool> hasAccessToken() async => await _store.read(_key) != null;

  @override
  Future<String?> accessToken() => _store.read(_key);

  @override
  Future<void> persistSession(String persistSessionString) async {
    await _store.write(_key, persistSessionString);
    _session = await _store.read(_key);
    if (_session != persistSessionString) {
      throw StateError('La session Supabase n’a pas pu être sécurisée.');
    }
  }

  @override
  Future<void> removePersistedSession() async {
    await _store.delete(_key);
    _session = null;
  }
}

/// PKCE verifiers are credentials too; keep them in the same OS-backed vault.
class CimeSecurePkceStorage extends GotrueAsyncStorage {
  CimeSecurePkceStorage({
    required this.projectRef,
    PrivateValueStore? store,
    GotrueAsyncStorage? legacy,
  }) : _store = store ?? DevicePrivateValueStore(),
       _injectedLegacy = legacy;

  final String projectRef;
  final PrivateValueStore _store;
  final GotrueAsyncStorage? _injectedLegacy;
  GotrueAsyncStorage? _legacy;
  String _key(String key) => 'cime.supabase.$projectRef.pkce.$key';

  @override
  Future<String?> getItem({required String key}) async {
    final stored = await _store.read(_key(key));
    if (stored != null) {
      final legacy = _legacy ??=
          _injectedLegacy ?? SharedPreferencesGotrueAsyncStorage();
      await legacy.removeItem(key: key);
      return stored;
    }
    final legacy = _legacy ??=
        _injectedLegacy ?? SharedPreferencesGotrueAsyncStorage();
    final previous = await legacy.getItem(key: key);
    if (previous == null) return null;
    await _store.write(_key(key), previous);
    final migrated = await _store.read(_key(key));
    if (migrated == previous) await legacy.removeItem(key: key);
    return migrated;
  }

  @override
  Future<void> setItem({required String key, required String value}) =>
      _store.write(_key(key), value);

  @override
  Future<void> removeItem({required String key}) async {
    await _store.delete(_key(key));
    if (_legacy != null) await _legacy!.removeItem(key: key);
  }
}
