import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

bool isWorkspaceOfflineFailure(Object error) =>
    error is SocketException ||
    error is TimeoutException ||
    error is http.ClientException ||
    error is WorkspaceServiceUnavailableException;

class WorkspaceServiceUnavailableException implements Exception {
  const WorkspaceServiceUnavailableException();
}

/// Stores only the last selected workspace metadata, never auth credentials.
class WorkspaceCache {
  const WorkspaceCache(this.root);

  final Directory root;

  Future<Map<String, dynamic>?> read(String userId) async {
    if (!_validUserId(userId)) return null;
    final file = _file(userId);
    if (!await file.exists()) return null;
    try {
      final decoded = jsonDecode(await file.readAsString());
      if (decoded is! Map<String, dynamic> || decoded['schema_version'] != 1) {
        return null;
      }
      final id = decoded['id'];
      final name = decoded['name'];
      final type = decoded['type'];
      final role = decoded['role'];
      final permissions = decoded['permissions'];
      if (id is! String ||
          id.isEmpty ||
          name is! String ||
          type is! String ||
          role is! String ||
          permissions is! List ||
          permissions.any((permission) => permission is! String)) {
        return null;
      }
      return {
        'id': id,
        'name': name,
        'type': type,
        'role': role,
        'permissions': List<String>.from(permissions),
      };
    } on FormatException {
      return null;
    } on FileSystemException {
      return null;
    }
  }

  Future<void> write(String userId, Map<String, dynamic> workspace) async {
    if (!_validUserId(userId)) {
      throw ArgumentError.value(
        userId,
        'userId',
        'Invalid account identifier.',
      );
    }
    final id = workspace['id'];
    final name = workspace['name'];
    final type = workspace['type'];
    final role = workspace['role'];
    final rawPermissions = workspace['permissions'];
    if (id is! String ||
        id.isEmpty ||
        name is! String ||
        type is! String ||
        role is! String ||
        rawPermissions is! List ||
        rawPermissions.any((permission) => permission is! String)) {
      throw const FormatException('Invalid workspace snapshot.');
    }
    await root.create(recursive: true);
    await _file(userId).writeAsString(
      jsonEncode({
        'schema_version': 1,
        'id': id,
        'name': name,
        'type': type,
        'role': role,
        'permissions': List<String>.from(rawPermissions),
      }),
      flush: true,
    );
  }

  File _file(String userId) =>
      File('${root.path}${Platform.pathSeparator}workspace_$userId.json');

  bool _validUserId(String value) =>
      RegExp(r'^[A-Za-z0-9_-]{1,128}$').hasMatch(value);
}
