import 'package:http/http.dart' as http;

class AuthSessionApi {
  AuthSessionApi({http.Client? client}) : _client = client ?? http.Client();

  final http.Client _client;

  Future<bool> revokeCurrentSession({
    required String apiBaseUrl,
    required String accessToken,
  }) async {
    if (apiBaseUrl.trim().isEmpty || accessToken.trim().isEmpty) return false;
    try {
      final response = await _client
          .post(
            Uri.parse(
              '${apiBaseUrl.trim().replaceFirst(RegExp(r'/+$'), '')}/api/v1/auth/logout',
            ),
            headers: {
              'Authorization': 'Bearer $accessToken',
              'Content-Type': 'application/json',
            },
          )
          .timeout(const Duration(seconds: 8));
      return response.statusCode == 200;
    } catch (_) {
      return false;
    }
  }

  void close() => _client.close();
}
