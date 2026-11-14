import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gluck_one_app/l10n/generated/app_localizations.dart';
import 'package:gluck_one_app/support_page.dart';

void main() {
  testWidgets('support page follows the selected language', (tester) async {
    const labels = {
      'fr': ('Assistance et Support', 'Préparez votre demande'),
      'en': ('Help and support', 'Prepare your request'),
      'de': ('Hilfe und Support', 'Anfrage vorbereiten'),
      'it': ('Assistenza e supporto', 'Prepara la tua richiesta'),
      'es': ('Ayuda y soporte', 'Prepara tu solicitud'),
      'pt': ('Ajuda e suporte', 'Prepare sua solicitação'),
    };

    for (final entry in labels.entries) {
      await tester.pumpWidget(
        MaterialApp(
          locale: Locale(entry.key),
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          home: const AssistanceSupportPage(
            apiBase: '',
            workspaceName: 'CIME demo',
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text(entry.value.$1), findsOneWidget, reason: entry.key);
      expect(find.text(entry.value.$2), findsOneWidget, reason: entry.key);
      expect(tester.takeException(), isNull, reason: entry.key);
    }
  });
}
