import 'dart:io';

import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

enum AppLanguage {
  french(Locale('fr'), 'Français'),
  english(Locale('en'), 'English'),
  german(Locale('de'), 'Deutsch'),
  italian(Locale('it'), 'Italiano'),
  spanish(Locale('es'), 'Español'),
  portuguese(Locale('pt'), 'Português');

  const AppLanguage(this.locale, this.nativeName);

  final Locale locale;
  final String nativeName;

  static AppLanguage fromLocale(Locale? locale) {
    for (final language in AppLanguage.values) {
      if (language.locale.languageCode == locale?.languageCode) return language;
    }
    return AppLanguage.french;
  }
}

class LanguageSettingsController extends ChangeNotifier {
  LanguageSettingsController._(this._file, this._language);

  factory LanguageSettingsController.memory({
    AppLanguage language = AppLanguage.french,
  }) => LanguageSettingsController._(null, language);

  static const _fileName = 'app_language.txt';

  final File? _file;
  AppLanguage _language;

  AppLanguage get language => _language;
  Locale get locale => _language.locale;
  bool get canPersist => _file != null;

  static Future<LanguageSettingsController> load({
    Future<Directory> Function()? directoryProvider,
  }) async {
    final directory =
        await (directoryProvider ?? getApplicationSupportDirectory)();
    final file = File(p.join(directory.path, _fileName));
    var language = AppLanguage.french;
    try {
      if (await file.exists()) {
        final saved = (await file.readAsString()).trim().toLowerCase();
        language = AppLanguage.values.firstWhere(
          (value) => value.locale.languageCode == saved,
          orElse: () => AppLanguage.french,
        );
      }
    } on FileSystemException {
      // Keep French as the default and allow a future selection to retry.
    }
    return LanguageSettingsController._(file, language);
  }

  Future<bool> setLanguage(AppLanguage language) async {
    if (_language == language) return canPersist;
    _language = language;
    notifyListeners();

    final file = _file;
    if (file == null) return false;
    try {
      await file.parent.create(recursive: true);
      await file.writeAsString(language.locale.languageCode, flush: true);
      return true;
    } on FileSystemException {
      return false;
    }
  }
}
