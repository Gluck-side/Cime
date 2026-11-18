# CIME App

Application Flutter pour Android et Windows. Les opérations sont enregistrées localement en premier, puis synchronisées lorsque l’API est configurée et joignable.

Le résumé journalier peut être partagé ou ouvert dans l’aperçu d’impression au format PDF. Le rapport est généré sur l’appareil à partir des opérations locales; l’export ne propose pas de format CSV ou image.

## Configuration

Fournir au build les valeurs `SUPABASE_URL`, `SUPABASE_ANON_KEY`, `AUTH_EMAIL_DOMAIN` et `API_BASE_URL` avec `--dart-define`. En mode debug, l’absence de configuration ouvre les données de démonstration locales, sans envoyer de données. En mode Release, l’absence d’un paramètre requis bloque l’accès aux écrans et affiche une page de configuration; il ne faut donc pas distribuer une Release non configurée.

## Android

- Android minimum : API 24 (Android 7.0).
- Cible de compilation actuelle : API 36.
- ABI incluses : `arm64-v8a`, `armeabi-v7a` et `x86_64`.
- Identifiant Android actuel : `com.gluckone.gluck_one_app`. Le confirmer et le garder stable avant la première publication, car le changer après publication crée une application distincte dans les boutiques.
- Tout build de release Android ou Windows utilise le même périmètre commercial CIME : commerce général et restauration spécialisée. Les autres secteurs restent dans le code et le mode de développement, mais ne sont pas proposés dans cette édition de lancement. Le périmètre peut être forcé avec `--dart-define=CIME_COMMERCIAL_LAUNCH=true`.

Pour créer les livrables :

```powershell
flutter test
flutter analyze
flutter build apk --release
flutter build appbundle --release
flutter build windows --release
```

Les sorties sont placées dans `build/app/outputs/flutter-apk/` (APK) et `build/app/outputs/bundle/release/` (AAB). Les builds de release restent non signés lorsque les variables protégées `ANDROID_KEYSTORE_PATH`, `ANDROID_KEY_ALIAS`, `ANDROID_KEYSTORE_PASSWORD` et `ANDROID_KEY_PASSWORD` ne sont pas définies. Une clé de téléversement Android conservée en lieu sûr est nécessaire avant l’envoi vers Google Play.

## Windows

La compilation Windows est vérifiée par la CI. Les tests Flutter et l’analyse statique se lancent depuis ce dossier avec les commandes ci-dessus.
