import 'package:flutter_test/flutter_test.dart';
import 'package:gluck_one_app/auth_identity.dart';

void main() {
  group('resolveAuthEmail', () {
    test('new accounts use a real normalized email address', () {
      expect(
        resolveAuthEmail(
          identifier: '  Merchant@Example.COM ',
          creatingAccount: true,
        ),
        'merchant@example.com',
      );
    });

    test('existing phone logins keep the legacy Supabase alias', () {
      expect(
        resolveAuthEmail(identifier: '70 12 34 56', creatingAccount: false),
        '22670123456@auth.gluck.local',
      );
    });

    test('registration rejects phone-only identifiers', () {
      expect(
        () => resolveAuthEmail(
          identifier: '+226 70 12 34 56',
          creatingAccount: true,
        ),
        throwsA(isA<FormatException>()),
      );
    });

    test('registration rejects the legacy technical email domain', () {
      expect(
        () => resolveAuthEmail(
          identifier: 'merchant@auth.gluck.local',
          creatingAccount: true,
        ),
        throwsA(isA<FormatException>()),
      );
    });

    test('email login rejects malformed email addresses', () {
      expect(
        () =>
            resolveAuthEmail(identifier: 'bad@address', creatingAccount: false),
        throwsA(isA<FormatException>()),
      );
    });
  });
}
