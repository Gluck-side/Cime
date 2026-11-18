import 'package:flutter_test/flutter_test.dart';

import 'package:gluck_one_app/support_message.dart';

void main() {
  test(
    'support message includes editable context and user-authored text only',
    () {
      final message = buildSupportMessage(
        workspaceName: 'Épicerie Centrale',
        topic: 'Problème technique',
        message: 'La synchronisation reste en attente.',
      );
      expect(message, contains('Entreprise : Épicerie Centrale'));
      expect(message, contains('Objet : Problème technique'));
      expect(
        message,
        contains('Mon message :\nLa synchronisation reste en attente.'),
      );
      expect(message, isNot(contains('access_token')));
    },
  );

  test(
    'WhatsApp Click-to-Chat URL uses international digits and encodes message',
    () {
      final uri = whatsappClickToChatUri(
        phoneNumber: '+226 70 12 34 56',
        message: 'Bonjour CIME\nVentes & stocks ?',
      );
      expect(uri.host, 'wa.me');
      expect(uri.path, '/22670123456');
      expect(uri.queryParameters['text'], 'Bonjour CIME\nVentes & stocks ?');
      expect(uri.toString(), contains('%0A'));
    },
  );

  test(
    'invalid WhatsApp numbers are rejected instead of invented or normalized loosely',
    () {
      expect(
        () => whatsappClickToChatUri(
          phoneNumber: '0700000000',
          message: 'Bonjour',
        ),
        throwsFormatException,
      );
      expect(
        () => whatsappClickToChatUri(
          phoneNumber: '+00000000',
          message: 'Bonjour',
        ),
        throwsFormatException,
      );
    },
  );
}
