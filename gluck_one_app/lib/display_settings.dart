import 'dart:io';

import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

enum DisplayPreference {
  system(
    title: 'Selon l’appareil',
    description: 'Suit le thème défini dans les réglages de votre appareil.',
    icon: Icons.brightness_auto_outlined,
    themeMode: ThemeMode.system,
  ),
  light(
    title: 'Clair',
    description: 'Utilise toujours le thème clair.',
    icon: Icons.light_mode_outlined,
    themeMode: ThemeMode.light,
  ),
  dark(
    title: 'Sombre',
    description: 'Utilise toujours le thème sombre.',
    icon: Icons.dark_mode_outlined,
    themeMode: ThemeMode.dark,
  );

  const DisplayPreference({
    required this.title,
    required this.description,
    required this.icon,
    required this.themeMode,
  });

  final String title;
  final String description;
  final IconData icon;
  final ThemeMode themeMode;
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
  const DisplaySettingsPage({required this.settings, super.key});

  final DisplaySettingsController settings;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Affichage')),
    body: AnimatedBuilder(
      animation: settings,
      builder: (context, _) => ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Text('Thème', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 8),
          Text(
            'Choisissez l’apparence de GLUCK ONE. Le réglage « Selon l’appareil » suit automatiquement le mode clair ou sombre de votre téléphone ou ordinateur.',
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
                      title: Text(preference.title),
                      subtitle: Text(preference.description),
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
                'Le réglage s’applique à cette session, mais ne peut pas être mémorisé sur cet appareil.',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
        ],
      ),
    ),
  );

  Future<void> _savePreference(
    BuildContext context,
    DisplayPreference preference,
  ) async {
    final saved = await settings.setPreference(preference);
    if (!saved && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Le thème est appliqué, mais n’a pas pu être mémorisé sur cet appareil.',
          ),
        ),
      );
    }
  }
}
