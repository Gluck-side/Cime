import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:gluck_one_app/workspace_cache.dart';

void main() {
  late Directory directory;
  late WorkspaceCache cache;

  setUp(() async {
    directory = await Directory.systemTemp.createTemp('gluck-workspaces-');
    cache = WorkspaceCache(directory);
  });

  tearDown(() async {
    if (await directory.exists()) await directory.delete(recursive: true);
  });

  test('keeps only the last workspace snapshot for its account', () async {
    await cache.write('user-1', {
      'id': 'workspace-1',
      'name': 'Commerce',
      'type': 'business',
      'role': 'owner',
      'permissions': ['products.read', 'products.write'],
      'billing_secret': 'must-not-be-cached',
    });

    expect(await cache.read('user-1'), {
      'id': 'workspace-1',
      'name': 'Commerce',
      'type': 'business',
      'role': 'owner',
      'permissions': ['products.read', 'products.write'],
    });
    expect(await cache.read('user-2'), isNull);
    final content = await File(
      '${directory.path}${Platform.pathSeparator}workspace_user-1.json',
    ).readAsString();
    expect(content, isNot(contains('must-not-be-cached')));
  });

  test('ignores invalid snapshots and account identifiers', () async {
    await directory.create(recursive: true);
    await File(
      '${directory.path}${Platform.pathSeparator}workspace_user.json',
    ).writeAsString('{not json');

    expect(await cache.read('../user'), isNull);
    expect(await cache.read('user'), isNull);
  });

  test('refuses to write malformed workspace data', () async {
    await expectLater(
      cache.write('user-1', {'id': '../outside'}),
      throwsFormatException,
    );
  });

  test('allows offline fallback only for transient availability failures', () {
    expect(isWorkspaceOfflineFailure(const SocketException('offline')), isTrue);
    expect(isWorkspaceOfflineFailure(TimeoutException('timeout')), isTrue);
    expect(
      isWorkspaceOfflineFailure(http.ClientException('connection failed')),
      isTrue,
    );
    expect(
      isWorkspaceOfflineFailure(const WorkspaceServiceUnavailableException()),
      isTrue,
    );
    expect(isWorkspaceOfflineFailure(StateError('HTTP 401')), isFalse);
    expect(isWorkspaceOfflineFailure(StateError('HTTP 403')), isFalse);
  });
}
