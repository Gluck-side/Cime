import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gluck_one_app/l10n/generated/app_localizations.dart';
import 'package:gluck_one_app/main.dart' show PasswordRecoveryPage;

void main() {
  testWidgets('requires a valid matching password before completing recovery', (
    tester,
  ) async {
    String? changedPassword;
    var completed = false;

    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('fr'),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        home: PasswordRecoveryPage(
          changePassword: (password) async {
            changedPassword = password;
          },
          onComplete: () {
            completed = true;
          },
        ),
      ),
    );

    final fields = find.byType(TextField);
    await tester.enterText(fields.at(0), 'short');
    await tester.enterText(fields.at(1), 'short');
    await tester.tap(find.text('Enregistrer'));
    await tester.pumpAndSettle();

    expect(changedPassword, isNull);
    expect(completed, isFalse);
    expect(find.text('Utilisez au moins 8 caractères.'), findsOneWidget);

    await tester.enterText(fields.at(0), 'nouveau-pass-123');
    await tester.enterText(fields.at(1), 'autre-pass-123');
    await tester.tap(find.text('Enregistrer'));
    await tester.pumpAndSettle();

    expect(changedPassword, isNull);
    expect(completed, isFalse);
    expect(
      find.text('Les mots de passe ne correspondent pas.'),
      findsOneWidget,
    );

    await tester.enterText(fields.at(1), 'nouveau-pass-123');
    await tester.tap(find.text('Enregistrer'));
    await tester.pumpAndSettle();

    expect(changedPassword, 'nouveau-pass-123');
    expect(completed, isTrue);
    expect(find.text('Votre mot de passe a été mis à jour.'), findsOneWidget);
  });
}
