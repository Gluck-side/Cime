import 'package:flutter_test/flutter_test.dart';
import 'package:gluck_one_app/offline_account_access.dart';
import 'package:gluck_one_app/secure_auth_storage.dart';

class MemoryPrivateStore implements PrivateValueStore {
  final values = <String, String>{};

  @override
  Future<void> delete(String key) async => values.remove(key);

  @override
  Future<String?> read(String key) async => values[key];

  @override
  Future<void> write(String key, String value) async => values[key] = value;
}

void main() {
  test(
    'permits recently verified account only on the same device account',
    () async {
      final vault = MemoryPrivateStore();
      final store = OfflineAccountAccessStore(
        projectRef: 'cime-staging',
        store: vault,
      );
      final now = DateTime.utc(2026, 11, 20, 12);
      await store.remember(
        userId: 'user-1',
        mustChangePassword: false,
        verifiedAt: now.subtract(const Duration(days: 2)),
      );

      final grant = await store.read('user-1');
      expect(grant, isNotNull);
      expect(grant!.canUnlock(userId: 'user-1', now: now), isTrue);
      expect(grant.canUnlock(userId: 'user-2', now: now), isFalse);
    },
  );

  test(
    'refuses offline access after seven days or when password change is due',
    () async {
      final store = OfflineAccountAccessStore(
        projectRef: 'cime-staging',
        store: MemoryPrivateStore(),
      );
      final now = DateTime.utc(2026, 11, 20, 12);
      await store.remember(
        userId: 'user-1',
        mustChangePassword: false,
        verifiedAt: now.subtract(const Duration(days: 8)),
      );
      expect(
        (await store.read('user-1'))!.canUnlock(userId: 'user-1', now: now),
        isFalse,
      );

      await store.remember(
        userId: 'user-1',
        mustChangePassword: true,
        verifiedAt: now,
      );
      expect(
        (await store.read('user-1'))!.canUnlock(userId: 'user-1', now: now),
        isFalse,
      );
    },
  );

  test(
    'rejects future timestamps and clears a remembered local grant',
    () async {
      final vault = MemoryPrivateStore();
      final store = OfflineAccountAccessStore(
        projectRef: 'cime-staging',
        store: vault,
      );
      final now = DateTime.utc(2026, 11, 20, 12);
      await store.remember(
        userId: 'user-1',
        mustChangePassword: false,
        verifiedAt: now.add(const Duration(minutes: 1)),
      );
      expect(
        (await store.read('user-1'))!.canUnlock(userId: 'user-1', now: now),
        isFalse,
      );
      await store.clear('user-1');
      expect(await store.read('user-1'), isNull);
    },
  );

  test(
    'never stores a password or access token in the offline grant',
    () async {
      final vault = MemoryPrivateStore();
      final store = OfflineAccountAccessStore(
        projectRef: 'cime-staging',
        store: vault,
      );
      await store.remember(userId: 'user-1', mustChangePassword: false);
      final saved = vault.values.values.single;
      expect(saved, isNot(contains('access_token')));
      expect(saved, isNot(contains('"password"')));
    },
  );

  test('requires valid account and project identifiers', () async {
    final store = OfflineAccountAccessStore(
      projectRef: 'cime-staging',
      store: MemoryPrivateStore(),
    );
    await expectLater(
      store.remember(userId: '../other-user', mustChangePassword: false),
      throwsArgumentError,
    );
    expect(await store.read('../other-user'), isNull);
  });
}
