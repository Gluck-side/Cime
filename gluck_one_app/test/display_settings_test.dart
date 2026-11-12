import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gluck_one_app/display_settings.dart';
import 'package:gluck_one_app/language_settings.dart';
import 'package:gluck_one_app/main.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<Directory> createPreferencesDirectory() async {
    final directory = await Directory.systemTemp.createTemp(
      'gluck-display-settings-',
    );
    addTearDown(() => directory.delete(recursive: true));
    return directory;
  }

  test(
    'uses the system theme by default and persists a selected theme',
    () async {
      final directory = await createPreferencesDirectory();
      final settings = await DisplaySettingsController.load(
        directoryProvider: () async => directory,
      );
      addTearDown(settings.dispose);

      expect(settings.preference, DisplayPreference.system);
      expect(settings.themeMode, ThemeMode.system);

      expect(await settings.setPreference(DisplayPreference.dark), isTrue);
      expect(settings.themeMode, ThemeMode.dark);

      final restored = await DisplaySettingsController.load(
        directoryProvider: () async => directory,
      );
      addTearDown(restored.dispose);
      expect(restored.preference, DisplayPreference.dark);
    },
  );

  test('falls back to system theme for an unknown stored value', () async {
    final directory = await createPreferencesDirectory();
    await File(
      '${directory.path}${Platform.pathSeparator}display_preference.txt',
    ).writeAsString('unknown');

    final settings = await DisplaySettingsController.load(
      directoryProvider: () async => directory,
    );
    addTearDown(settings.dispose);

    expect(settings.preference, DisplayPreference.system);
  });

  test(
    'memory-only settings apply the theme and report that it is not saved',
    () async {
      final settings = DisplaySettingsController.memory();
      addTearDown(settings.dispose);

      expect(await settings.setPreference(DisplayPreference.light), isFalse);
      expect(settings.themeMode, ThemeMode.light);
    },
  );

  testWidgets('display page offers all theme modes and applies dark mode', (
    tester,
  ) async {
    final settings = DisplaySettingsController.memory();
    final languageSettings = LanguageSettingsController.memory();
    addTearDown(settings.dispose);
    addTearDown(languageSettings.dispose);

    await tester.pumpWidget(
      GluckApp(
        displaySettings: settings,
        languageSettings: languageSettings,
        home: DisplaySettingsPage(
          settings: settings,
          languageSettings: languageSettings,
        ),
      ),
    );
    await tester.scrollUntilVisible(
      find.text('Selon l’appareil'),
      400,
      scrollable: find.byType(Scrollable).last,
    );
    expect(find.text('Selon l’appareil'), findsOneWidget);
    expect(find.text('Clair'), findsOneWidget);
    expect(find.text('Sombre'), findsOneWidget);

    await tester.tap(find.text('Sombre'));
    await tester.pump();

    expect(settings.themeMode, ThemeMode.dark);
  });

  testWidgets('app root applies the selected theme immediately', (
    tester,
  ) async {
    final settings = DisplaySettingsController.memory();
    final languageSettings = LanguageSettingsController.memory();
    addTearDown(settings.dispose);
    addTearDown(languageSettings.dispose);
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.light;
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);

    Brightness? renderedBrightness;
    await tester.pumpWidget(
      GluckApp(
        displaySettings: settings,
        languageSettings: languageSettings,
        home: Builder(
          builder: (context) {
            renderedBrightness = Theme.of(context).brightness;
            return const SizedBox.shrink();
          },
        ),
      ),
    );
    expect(renderedBrightness, Brightness.light);

    await settings.setPreference(DisplayPreference.dark);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));
    expect(
      tester.widget<MaterialApp>(find.byType(MaterialApp)).themeMode,
      ThemeMode.dark,
    );

    expect(renderedBrightness, Brightness.dark);
  });
}
