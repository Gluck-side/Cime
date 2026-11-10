import 'package:flutter_test/flutter_test.dart';
import 'package:gluck_one_app/app_configuration.dart';

void main() {
  test('requires Supabase URL, public key, and backend URL', () {
    expect(
      hasRequiredClientConfiguration(
        supabaseUrl: 'https://staging.supabase.co',
        supabaseAnonKey: 'public-test-key',
        apiBaseUrl: 'https://api-staging.example.test',
      ),
      isTrue,
    );
    expect(
      hasRequiredClientConfiguration(
        supabaseUrl: 'https://staging.supabase.co',
        supabaseAnonKey: 'public-test-key',
        apiBaseUrl: '',
      ),
      isFalse,
    );
    expect(
      hasRequiredClientConfiguration(
        supabaseUrl: ' ',
        supabaseAnonKey: 'public-test-key',
        apiBaseUrl: 'https://api-staging.example.test',
      ),
      isFalse,
    );
  });

  test('blocks a release build with missing backend configuration', () {
    expect(
      shouldBlockClientFallback(isReleaseMode: true, isConfigured: false),
      isTrue,
    );
  });

  test('allows demo fallback in debug mode', () {
    expect(
      shouldBlockClientFallback(isReleaseMode: false, isConfigured: false),
      isFalse,
    );
  });

  test('allows a configured release build', () {
    expect(
      shouldBlockClientFallback(isReleaseMode: true, isConfigured: true),
      isFalse,
    );
  });
}
