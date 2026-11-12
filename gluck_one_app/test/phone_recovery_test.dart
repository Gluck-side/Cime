import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gluck_one_app/l10n/generated/app_localizations.dart';
import 'package:gluck_one_app/phone_recovery.dart';

class FakePhoneRecoveryGateway implements PhoneRecoveryGateway {
  String? changedPhone;
  String? changedToken;
  String? whatsappPhone;
  String? whatsappToken;
  bool phoneChangeValid = true;
  bool whatsappCodeValid = true;

  @override
  Future<void> requestPhoneChange(String phone) async {
    changedPhone = phone;
  }

  @override
  Future<bool> verifyPhoneChange(String phone, String token) async {
    changedPhone = phone;
    changedToken = token;
    return phoneChangeValid;
  }

  @override
  Future<void> requestWhatsAppOtp(String phone) async {
    whatsappPhone = phone;
  }

  @override
  Future<bool> verifyWhatsAppOtp(String phone, String token) async {
    whatsappPhone = phone;
    whatsappToken = token;
    return whatsappCodeValid;
  }
}

void main() {
  group('PhoneRecoveryService', () {
    test('normalizes Burkina Faso and international numbers', () {
      expect(
        PhoneRecoveryService.normalizePhone('70 12 34 56'),
        '+22670123456',
      );
      expect(
        PhoneRecoveryService.normalizePhone('00226 70 12 34 56'),
        '+22670123456',
      );
      expect(
        PhoneRecoveryService.normalizePhone('+33 6 12 34 56 78'),
        '+33612345678',
      );
    });

    test('sends WhatsApp recovery to the normalized phone', () async {
      final gateway = FakePhoneRecoveryGateway();
      final service = PhoneRecoveryService(gateway);

      final phone = await service.requestWhatsAppRecovery('70 12 34 56');

      expect(phone, '+22670123456');
      expect(gateway.whatsappPhone, '+22670123456');
    });

    test('rejects invalid phone numbers before requesting a code', () async {
      final gateway = FakePhoneRecoveryGateway();
      final service = PhoneRecoveryService(gateway);

      await expectLater(
        service.requestWhatsAppRecovery('123'),
        throwsA(isA<FormatException>()),
      );
      expect(gateway.whatsappPhone, isNull);
    });

    test('links a phone only after a valid phone-change code', () async {
      final gateway = FakePhoneRecoveryGateway();
      final service = PhoneRecoveryService(gateway);

      final phone = await service.requestPhoneLink('70 12 34 56');
      await service.verifyPhoneLink(phone, '123456');

      expect(gateway.changedPhone, '+22670123456');
      expect(gateway.changedToken, '123456');
    });

    test('rejects malformed OTPs before contacting Supabase', () async {
      final gateway = FakePhoneRecoveryGateway();
      final service = PhoneRecoveryService(gateway);

      await expectLater(
        service.verifyWhatsAppRecovery('+22670123456', '12x'),
        throwsA(isA<FormatException>()),
      );
      expect(gateway.whatsappToken, isNull);
    });

    test('does not accept a rejected recovery code', () async {
      final gateway = FakePhoneRecoveryGateway()..whatsappCodeValid = false;
      final service = PhoneRecoveryService(gateway);

      await expectLater(
        service.verifyWhatsAppRecovery('+22670123456', '123456'),
        throwsA(isA<PhoneRecoveryException>()),
      );
    });
  });

  testWidgets(
    'WhatsApp recovery screen gates account recovery on a valid OTP',
    (tester) async {
      final gateway = FakePhoneRecoveryGateway();
      var recoveryPending = false;
      var recoveryAuthenticated = false;

      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('fr'),
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          home: Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: TextButton(
                  onPressed: () => Navigator.of(context).push<void>(
                    MaterialPageRoute<void>(
                      builder: (_) => WhatsAppPasswordRecoveryPage(
                        service: PhoneRecoveryService(gateway),
                        onPendingChanged: (pending) =>
                            recoveryPending = pending,
                        onRecoveryAuthenticated: () {
                          recoveryAuthenticated = true;
                          recoveryPending = false;
                        },
                      ),
                    ),
                  ),
                  child: const Text('Open recovery'),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open recovery'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).first, '70 12 34 56');
      await tester.tap(find.text('Recevoir un code WhatsApp'));
      await tester.pumpAndSettle();

      expect(gateway.whatsappPhone, '+22670123456');
      expect(recoveryPending, isTrue);
      expect(find.text('Saisissez le code WhatsApp'), findsOneWidget);

      await tester.enterText(find.byType(TextField).first, '123456');
      await tester.tap(find.text('Vérifier le code et continuer'));
      await tester.pumpAndSettle();

      expect(gateway.whatsappToken, '123456');
      expect(recoveryAuthenticated, isTrue);
      expect(recoveryPending, isFalse);
      expect(find.text('Open recovery'), findsOneWidget);
    },
  );

  testWidgets('WhatsApp recovery entry follows the selected language', (
    tester,
  ) async {
    const labels = {
      'fr': ('Récupération WhatsApp', 'Recevoir un code WhatsApp'),
      'en': ('WhatsApp recovery', 'Receive a WhatsApp code'),
      'de': ('WhatsApp-Kontowiederherstellung', 'WhatsApp-Code erhalten'),
      'it': ('Recupero tramite WhatsApp', 'Ricevi un codice WhatsApp'),
      'es': ('Recuperación por WhatsApp', 'Recibir un código de WhatsApp'),
      'pt': ('Recuperação pelo WhatsApp', 'Receber um código do WhatsApp'),
    };

    for (final entry in labels.entries) {
      await tester.pumpWidget(
        MaterialApp(
          locale: Locale(entry.key),
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          home: WhatsAppPasswordRecoveryPage(
            service: PhoneRecoveryService(FakePhoneRecoveryGateway()),
            onPendingChanged: (_) {},
            onRecoveryAuthenticated: () {},
          ),
        ),
      );
      expect(find.text(entry.value.$1), findsOneWidget, reason: entry.key);
      expect(find.text(entry.value.$2), findsOneWidget, reason: entry.key);
      expect(tester.takeException(), isNull, reason: entry.key);
    }
  });
}
