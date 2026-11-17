import 'package:flutter_test/flutter_test.dart';
import 'package:gluck_one_app/auth_session_api.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  test('posts current bearer to the API revocation endpoint', () async {
    http.Request? captured;
    final api = AuthSessionApi(
      client: MockClient((request) async {
        captured = request;
        return http.Response('{"revoked":true}', 200);
      }),
    );

    expect(
      await api.revokeCurrentSession(
        apiBaseUrl: 'https://staging.example.com/',
        accessToken: 'test-access-token',
      ),
      isTrue,
    );
    expect(
      captured!.url.toString(),
      'https://staging.example.com/api/v1/auth/logout',
    );
    expect(captured!.headers['Authorization'], 'Bearer test-access-token');
    api.close();
  });

  test('fails closed when the server does not confirm revocation', () async {
    final api = AuthSessionApi(
      client: MockClient((_) async => http.Response('', 503)),
    );
    expect(
      await api.revokeCurrentSession(
        apiBaseUrl: 'https://staging.example.com',
        accessToken: 'test-access-token',
      ),
      isFalse,
    );
    api.close();
  });
}
