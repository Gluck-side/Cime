# Guide d’installation

Consultez [`INSTALLATION.md`](INSTALLATION.md) pour les étapes détaillées du backend, de Supabase, de l’Admin et des cibles Android/Windows. Les builds Flutter nécessitent Flutter 3.47.9 ou compatible; Android requiert Android SDK et Java. Le build Windows requiert l’outil C++ Visual Studio et la prise en charge des liens symboliques pour les plugins Flutter.

Pour une installation locale de test, démarrez le backend avec SQLite, lancez l’Admin avec son `.env` local, puis compilez l’application avec les valeurs publiques Supabase et l’URL backend dans `--dart-define`. Sans ces valeurs, l’application Android/Windows reste en démo locale.
