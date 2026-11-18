import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gluck_one_app/display_settings.dart';
import 'package:gluck_one_app/language_settings.dart';
import 'package:gluck_one_app/l10n/generated/app_localizations.dart';
import 'package:gluck_one_app/main.dart';
import 'package:gluck_one_app/responsive_dialog_body.dart';

void main() {
  testWidgets('commercial login does not offer the seeded demo workspace', (
    tester,
  ) async {
    final displaySettings = DisplaySettingsController.memory();
    final languageSettings = LanguageSettingsController.memory();
    addTearDown(displaySettings.dispose);
    addTearDown(languageSettings.dispose);
    await tester.pumpWidget(
      GluckApp(
        displaySettings: displaySettings,
        languageSettings: languageSettings,
        home: LoginPage(
          onDemo: () {},
          showDemo: false,
          displaySettings: displaySettings,
          languageSettings: languageSettings,
          onPhoneRecoveryPending: (_) {},
          onPhoneRecoveryAuthenticated: () {},
        ),
      ),
    );

    final localizations = AppLocalizations.of(
      tester.element(find.byType(LoginPage)),
    )!;
    expect(find.text(localizations.demoMode), findsNothing);
  });

  testWidgets('login form scrolls on a short phone with the keyboard open', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 480);
    tester.view.viewInsets = const FakeViewPadding(bottom: 220);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetViewInsets);

    final displaySettings = DisplaySettingsController.memory();
    final languageSettings = LanguageSettingsController.memory();
    addTearDown(displaySettings.dispose);
    addTearDown(languageSettings.dispose);
    await tester.pumpWidget(
      GluckApp(
        displaySettings: displaySettings,
        languageSettings: languageSettings,
        home: LoginPage(
          onDemo: () {},
          displaySettings: displaySettings,
          languageSettings: languageSettings,
          onPhoneRecoveryPending: (_) {},
          onPhoneRecoveryAuthenticated: () {},
        ),
      ),
    );

    expect(tester.takeException(), isNull);
    await tester.ensureVisible(find.byType(TextField).first);
    await tester.tap(find.byType(TextField).first);
    await tester.pump();
    expect(tester.takeException(), isNull);
  });

  for (final size in const [Size(320, 480), Size(360, 640), Size(640, 360)]) {
    testWidgets('dialog form fits ${size.width}x${size.height}', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = size;
      tester.view.viewInsets = const FakeViewPadding(bottom: 180);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetViewInsets);

      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: TextButton(
                  onPressed: () => showDialog<void>(
                    context: context,
                    builder: (dialogContext) => AlertDialog(
                      title: const Text('Ajouter un élément'),
                      content: ResponsiveDialogBody(
                        maxWidth: 420,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: List.generate(
                            7,
                            (index) => TextField(
                              decoration: InputDecoration(
                                labelText: 'Champ $index',
                              ),
                            ),
                          ),
                        ),
                      ),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.pop(dialogContext),
                          child: const Text('Annuler'),
                        ),
                        FilledButton(
                          onPressed: () => Navigator.pop(dialogContext),
                          child: const Text('Enregistrer'),
                        ),
                      ],
                    ),
                  ),
                  child: const Text('Ouvrir'),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Ouvrir'));
      await tester.pumpAndSettle();

      expect(find.byType(AlertDialog), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}
