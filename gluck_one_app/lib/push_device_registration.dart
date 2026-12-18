import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart';

/// Registers this Android installation so the CIME backend can send FCM pushes.
/// Android push stays optional if the Firebase config is unavailable.
class PushDeviceRegistration {
  PushDeviceRegistration._();

  static String? _apiBaseUrl;
  static StreamSubscription<String>? _tokenSubscription;

  static Future<void> initializeAndRegister({
    required String apiBaseUrl,
  }) async {
    if (!Platform.isAndroid || apiBaseUrl.trim().isEmpty) return;
    _apiBaseUrl = apiBaseUrl.replaceFirst(RegExp(r'/+$'), '');

    try {
      if (Firebase.apps.isEmpty) await Firebase.initializeApp();
      final messaging = FirebaseMessaging.instance;
      final permission = await messaging.requestPermission(
        alert: true,
        badge: true,
        sound: true,
      );
      if (permission.authorizationStatus != AuthorizationStatus.authorized &&
          permission.authorizationStatus != AuthorizationStatus.provisional) {
        return;
      }

      // The CIME backend currently uses Firebase Admin's registration-token
      // target. Keep FID registration disabled until that server contract is
      // migrated; getToken remains supported by Firebase Messaging.
      // ignore: deprecated_member_use
      final token = await messaging.getToken();
      if (token != null && token.isNotEmpty) await _register(token);
      // ignore: deprecated_member_use
      _tokenSubscription ??= messaging.onTokenRefresh.listen((token) {
        unawaited(_register(token));
      });
    } catch (error) {
      // Missing Firebase project configuration must not block normal CIME use.
      debugPrint('CIME push registration unavailable (${error.runtimeType}).');
    }
  }

  static Future<void> deactivateCurrentDevice({
    required String apiBaseUrl,
  }) async {
    if (!Platform.isAndroid || apiBaseUrl.trim().isEmpty) return;
    try {
      if (Firebase.apps.isEmpty) await Firebase.initializeApp();
      // ignore: deprecated_member_use
      final token = await FirebaseMessaging.instance.getToken();
      if (token == null || token.isEmpty) return;
      final session = Supabase.instance.client.auth.currentSession;
      if (session == null) return;
      await http
          .post(
            Uri.parse(
              '${apiBaseUrl.replaceFirst(RegExp(r'/+$'), '')}'
              '/api/v1/notifications/devices/deactivate',
            ),
            headers: {
              'Authorization': 'Bearer ${session.accessToken}',
              'Content-Type': 'application/json',
            },
            body: jsonEncode({'token': token, 'platform': 'android'}),
          )
          .timeout(const Duration(seconds: 10));
    } catch (error) {
      debugPrint('CIME push deactivation unavailable (${error.runtimeType}).');
    }
  }

  static Future<void> _register(String token) async {
    final baseUrl = _apiBaseUrl;
    final session = Supabase.instance.client.auth.currentSession;
    if (baseUrl == null || session == null) return;
    try {
      final response = await http
          .post(
            Uri.parse('$baseUrl/api/v1/notifications/devices'),
            headers: {
              'Authorization': 'Bearer ${session.accessToken}',
              'Content-Type': 'application/json',
            },
            body: jsonEncode({'token': token, 'platform': 'android'}),
          )
          .timeout(const Duration(seconds: 10));
      if (response.statusCode < 200 || response.statusCode >= 300) {
        debugPrint(
          'CIME push registration returned HTTP ${response.statusCode}.',
        );
      }
    } catch (error) {
      debugPrint('CIME push registration failed (${error.runtimeType}).');
    }
  }
}
