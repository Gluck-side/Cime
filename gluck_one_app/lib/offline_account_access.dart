import 'dart:convert';

import 'secure_auth_storage.dart';

class OfflineAccountGrant {
  const OfflineAccountGrant({
    required this.userId,
    required this.verifiedAt,
    required this.mustChangePassword,
  });

  final String userId;
  final DateTime verifiedAt;
  final bool mustChangePassword;

  bool canUnlock({
    required String userId,
    required DateTime now,
    Duration maxAge = OfflineAccountAccessStore.maxAge,
  }) {
    final age = now.difference(verifiedAt);
    return this.userId == userId &&
        !mustChangePassword &&
        !age.isNegative &&
        age <= maxAge;
  }
}

/// Remembers only a recent successful account-security check, never a password
/// or bearer token. This grants local access only; the backend still validates
/// every online operation independently.
class OfflineAccountAccessStore {
  OfflineAccountAccessStore({
    required this.projectRef,
    PrivateValueStore? store,
  }) : _store = store ?? DevicePrivateValueStore();

  static const maxAge = Duration(days: 7);

  final String projectRef;
  final PrivateValueStore _store;

  String _key(String userId) => 'cime.$projectRef.offline-account.$userId';

  Future<void> remember({
    required String userId,
    required bool mustChangePassword,
    DateTime? verifiedAt,
  }) async {
    if (!_validId(userId)) throw ArgumentError.value(userId, 'userId');
    await _store.write(
      _key(userId),
      jsonEncode({
        'schema_version': 1,
        'user_id': userId,
        'verified_at': (verifiedAt ?? DateTime.now().toUtc())
            .toUtc()
            .toIso8601String(),
        'must_change_password': mustChangePassword,
      }),
    );
  }

  Future<OfflineAccountGrant?> read(String userId) async {
    if (!_validId(userId)) return null;
    final value = await _store.read(_key(userId));
    if (value == null) return null;
    try {
      final decoded = jsonDecode(value);
      if (decoded is! Map<String, dynamic> ||
          decoded['schema_version'] != 1 ||
          decoded['user_id'] != userId ||
          decoded['verified_at'] is! String ||
          decoded['must_change_password'] is! bool) {
        return null;
      }
      final verifiedAt = DateTime.tryParse(decoded['verified_at'] as String);
      if (verifiedAt == null) return null;
      return OfflineAccountGrant(
        userId: userId,
        verifiedAt: verifiedAt.toUtc(),
        mustChangePassword: decoded['must_change_password'] as bool,
      );
    } on FormatException {
      return null;
    }
  }

  Future<void> clear(String userId) async {
    if (_validId(userId)) await _store.delete(_key(userId));
  }

  bool _validId(String value) =>
      RegExp(r'^[A-Za-z0-9_-]{1,128}$').hasMatch(value) &&
      projectRef.isNotEmpty &&
      RegExp(r'^[A-Za-z0-9_-]{1,128}$').hasMatch(projectRef);
}
