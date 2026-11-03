# GLUCK ONE App

Source Flutter pour Android et Windows. L’application stocke les opérations localement en premier et conserve les événements non synchronisés dans une file SQLite. Pour l’authentification et la synchronisation, fournissez `SUPABASE_URL`, `SUPABASE_ANON_KEY`, `AUTH_EMAIL_DOMAIN` et `API_BASE_URL` au build avec `--dart-define`. Sans projet configuré, le mode de démonstration n’envoie aucune donnée.

Le code a été analysé et ses tests de calcul passent sous Flutter 3.47.9. Les dossiers Android et Windows ont été générés. La compilation Android attend la distribution Gradle; la compilation Windows est bloquée par la création de liens symboliques sans mode Développeur activé. Voir `../documentation/RAPPORT_TESTS.md`.
