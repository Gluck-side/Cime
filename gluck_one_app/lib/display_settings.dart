import 'dart:io';

import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'language_settings.dart';
import 'l10n/generated/app_localizations.dart';

enum DisplayPreference { system, light, dark }

extension DisplayPreferenceLabels on DisplayPreference {
  String title(AppLocalizations l10n) => switch (this) {
    DisplayPreference.system => l10n.themeSystem,
    DisplayPreference.light => l10n.themeLight,
    DisplayPreference.dark => l10n.themeDark,
  };

  String description(AppLocalizations l10n) => switch (this) {
    DisplayPreference.system => l10n.themeSystemDescription,
    DisplayPreference.light => l10n.themeLightDescription,
    DisplayPreference.dark => l10n.themeDarkDescription,
  };

  IconData get icon => switch (this) {
    DisplayPreference.system => Icons.brightness_auto_outlined,
    DisplayPreference.light => Icons.light_mode_outlined,
    DisplayPreference.dark => Icons.dark_mode_outlined,
  };

  ThemeMode get themeMode => switch (this) {
    DisplayPreference.system => ThemeMode.system,
    DisplayPreference.light => ThemeMode.light,
    DisplayPreference.dark => ThemeMode.dark,
  };
}

class DisplaySettingsController extends ChangeNotifier {
  DisplaySettingsController._(this._file, this._preference);

  factory DisplaySettingsController.memory({
    DisplayPreference preference = DisplayPreference.system,
  }) => DisplaySettingsController._(null, preference);

  static const _fileName = 'display_preference.txt';

  final File? _file;
  DisplayPreference _preference;

  DisplayPreference get preference => _preference;
  ThemeMode get themeMode => _preference.themeMode;
  bool get canPersist => _file != null;

  static Future<DisplaySettingsController> load({
    Future<Directory> Function()? directoryProvider,
  }) async {
    final directory =
        await (directoryProvider ?? getApplicationSupportDirectory)();
    final file = File(p.join(directory.path, _fileName));
    var preference = DisplayPreference.system;
    try {
      if (await file.exists()) {
        final saved = (await file.readAsString()).trim();
        preference = DisplayPreference.values.firstWhere(
          (value) => value.name == saved,
          orElse: () => DisplayPreference.system,
        );
      }
    } on FileSystemException {
      // Keep the default and allow a future selection to retry persistence.
    }
    return DisplaySettingsController._(file, preference);
  }

  Future<bool> setPreference(DisplayPreference preference) async {
    if (_preference == preference) return canPersist;
    _preference = preference;
    notifyListeners();

    final file = _file;
    if (file == null) return false;
    try {
      await file.parent.create(recursive: true);
      await file.writeAsString(preference.name, flush: true);
      return true;
    } on FileSystemException {
      return false;
    }
  }
}

class DisplaySettingsPage extends StatelessWidget {
  const DisplaySettingsPage({
    required this.settings,
    required this.languageSettings,
    super.key,
  });

  final DisplaySettingsController settings;
  final LanguageSettingsController languageSettings;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.displayAndLanguage)),
      body: AnimatedBuilder(
        animation: Listenable.merge([settings, languageSettings]),
        builder: (context, _) => ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Text(l10n.language, style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 8),
            Text(
              l10n.chooseLanguage,
              style: Theme.of(context).textTheme.bodyMedium,
            ),
            const SizedBox(height: 12),
            RadioGroup<AppLanguage>(
              groupValue: languageSettings.language,
              onChanged: (value) {
                if (value != null) _saveLanguage(context, value);
              },
              child: Card(
                clipBehavior: Clip.antiAlias,
                child: Column(
                  children: [
                    for (final language in AppLanguage.values)
                      RadioListTile<AppLanguage>(
                        value: language,
                        title: Text(language.nativeName),
                      ),
                  ],
                ),
              ),
            ),
            if (!languageSettings.canPersist)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Text(
                  l10n.languageSaveFailed,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
            const SizedBox(height: 24),
            Text(l10n.theme, style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 8),
            Text(
              l10n.chooseTheme,
              style: Theme.of(context).textTheme.bodyMedium,
            ),
            const SizedBox(height: 16),
            RadioGroup<DisplayPreference>(
              groupValue: settings.preference,
              onChanged: (value) {
                if (value != null) _savePreference(context, value);
              },
              child: Card(
                clipBehavior: Clip.antiAlias,
                child: Column(
                  children: [
                    for (final preference in DisplayPreference.values)
                      RadioListTile<DisplayPreference>(
                        value: preference,
                        title: Text(preference.title(l10n)),
                        subtitle: Text(preference.description(l10n)),
                        secondary: Icon(preference.icon),
                      ),
                  ],
                ),
              ),
            ),
            if (!settings.canPersist)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Text(
                  l10n.themeSaveFailed,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _saveLanguage(BuildContext context, AppLanguage language) async {
    final saved = await languageSettings.setLanguage(language);
    if (!saved && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(AppLocalizations.of(context)!.languageSaveFailed),
        ),
      );
    }
  }

  Future<void> _savePreference(
    BuildContext context,
    DisplayPreference preference,
  ) async {
    final saved = await settings.setPreference(preference);
    if (!saved && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppLocalizations.of(context)!.themeSaveFailed)),
      );
    }
  }
}
