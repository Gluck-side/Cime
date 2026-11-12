import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gluck_one_app/display_settings.dart';
import 'package:gluck_one_app/language_settings.dart';
import 'package:gluck_one_app/l10n/generated/app_localizations.dart';
import 'package:gluck_one_app/main.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('language selection persists across controller reloads', () async {
    final directory = await Directory.systemTemp.createTemp(
      'gluck-language-settings-',
    );
    addTearDown(() => directory.delete(recursive: true));

    final settings = await LanguageSettingsController.load(
      directoryProvider: () async => directory,
    );
    addTearDown(settings.dispose);
    expect(settings.language, AppLanguage.french);

    expect(await settings.setLanguage(AppLanguage.german), isTrue);
    expect(settings.locale, const Locale('de'));

    final restored = await LanguageSettingsController.load(
      directoryProvider: () async => directory,
    );
    addTearDown(restored.dispose);
    expect(restored.language, AppLanguage.german);
  });

  test('unknown stored language falls back to French', () async {
    final directory = await Directory.systemTemp.createTemp(
      'gluck-language-settings-',
    );
    addTearDown(() => directory.delete(recursive: true));
    await File(
      '${directory.path}${Platform.pathSeparator}app_language.txt',
    ).writeAsString('xx');

    final settings = await LanguageSettingsController.load(
      directoryProvider: () async => directory,
    );
    addTearDown(settings.dispose);
    expect(settings.language, AppLanguage.french);
  });

  testWidgets('changing language updates the app immediately', (tester) async {
    final displaySettings = DisplaySettingsController.memory();
    final languageSettings = LanguageSettingsController.memory();
    addTearDown(displaySettings.dispose);
    addTearDown(languageSettings.dispose);

    await tester.pumpWidget(
      GluckApp(
        displaySettings: displaySettings,
        languageSettings: languageSettings,
        home: Builder(
          builder: (context) => Text(AppLocalizations.of(context)!.signIn),
        ),
      ),
    );
    expect(find.text('Se connecter'), findsOneWidget);

    await languageSettings.setLanguage(AppLanguage.italian);
    await tester.pumpAndSettle();
    expect(find.text('Accedi'), findsOneWidget);
    expect(
      tester.widget<MaterialApp>(find.byType(MaterialApp)).locale,
      const Locale('it'),
    );
  });
}
