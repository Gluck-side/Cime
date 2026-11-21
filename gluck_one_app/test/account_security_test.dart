import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:gluck_one_app/account_security.dart';

void main() {
  test(
    'classifies temporary connection loss separately from rejected accounts',
    () async {
      final offlineClient = MockClient(
        (_) async => throw const SocketException('offline'),
      );
      final offlineApi = AccountSecurityApi(client: offlineClient);
      await expectLater(
        offlineApi.mustChangeTemporaryPassword(
          apiBaseUrl: 'https://api.example.test',
          accessToken: 'test-access-token',
        ),
        throwsA(isA<AccountSecurityUnavailableException>()),
      );
      offlineApi.close();

      final rejectedClient = MockClient((_) async => http.Response('{}', 401));
      final rejectedApi = AccountSecurityApi(client: rejectedClient);
      await expectLater(
        rejectedApi.mustChangeTemporaryPassword(
          apiBaseUrl: 'https://api.example.test',
          accessToken: 'test-access-token',
        ),
        throwsA(
          isA<AccountSecurityException>().having(
            (error) => error is AccountSecurityUnavailableException,
            'is an availability exception',
            isFalse,
          ),
        ),
      );
      rejectedApi.close();
    },
  );

  test('reads whether a temporary password must be changed', () async {
    final client = MockClient((request) async {
      expect(request.method, 'GET');
      expect(request.url.toString(), 'https://api.example.test/api/v1/me');
      expect(request.headers['Authorization'], 'Bearer test-access-token');
      return http.Response(jsonEncode({'must_change_pin': true}), 200);
    });
    final api = AccountSecurityApi(client: client);

    expect(
      await api.mustChangeTemporaryPassword(
        apiBaseUrl: 'https://api.example.test/',
        accessToken: 'test-access-token',
      ),
      isTrue,
    );
    api.close();
  });

  test('sends password changes only to the authenticated backend', () async {
    final client = MockClient((request) async {
      expect(request.method, 'POST');
      expect(
        request.url.toString(),
        'https://api.example.test/api/v1/me/change-password',
      );
      expect(request.headers['Authorization'], 'Bearer test-access-token');
      expect(jsonDecode(request.body), {'new_password': 'test-password-123'});
      return http.Response(
        jsonEncode({'status': 'updated', 'must_change_pin': false}),
        200,
      );
    });
    final api = AccountSecurityApi(client: client);

    await api.changeTemporaryPassword(
      apiBaseUrl: 'https://api.example.test',
      accessToken: 'test-access-token',
      newPassword: 'test-password-123',
    );
    api.close();
  });

  testWidgets(
    'changes a temporary password then asks the user to sign in again',
    (tester) async {
      final client = MockClient((request) async {
        expect(request.method, 'POST');
        return http.Response(
          jsonEncode({'status': 'updated', 'must_change_pin': false}),
          200,
        );
      });
      final api = AccountSecurityApi(client: client);
      var returnedToLogin = false;
      await tester.pumpWidget(
        MaterialApp(
          home: TemporaryPasswordChangePage(
            api: api,
            apiBaseUrl: 'https://api.example.test',
            accessToken: 'test-access-token',
            onComplete: () async => returnedToLogin = true,
          ),
        ),
      );

      await tester.enterText(find.byType(TextField).at(0), 'test-password-123');
      await tester.enterText(find.byType(TextField).at(1), 'test-password-123');
      await tester.tap(find.text('Mettre à jour le mot de passe'));
      await tester.pumpAndSettle();

      expect(find.text('Mot de passe modifié'), findsOneWidget);
      await tester.tap(find.text('Retour à la connexion'));
      await tester.pumpAndSettle();
      expect(returnedToLogin, isTrue);
      api.close();
    },
  );

  testWidgets('rejects a mismatched confirmation without sending it', (
    tester,
  ) async {
    var sent = false;
    final client = MockClient((_) async {
      sent = true;
      return http.Response('{}', 200);
    });
    final api = AccountSecurityApi(client: client);
    await tester.pumpWidget(
      MaterialApp(
        home: TemporaryPasswordChangePage(
          api: api,
          apiBaseUrl: 'https://api.example.test',
          accessToken: 'test-access-token',
          onComplete: () async {},
        ),
      ),
    );

    await tester.enterText(find.byType(TextField).at(0), 'test-password-123');
    await tester.enterText(find.byType(TextField).at(1), 'different-password');
    await tester.tap(find.text('Mettre à jour le mot de passe'));
    await tester.pumpAndSettle();

    expect(
      find.text('Les mots de passe ne correspondent pas.'),
      findsOneWidget,
    );
    expect(sent, isFalse);
    api.close();
  });
}
