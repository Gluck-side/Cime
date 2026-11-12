bool hasRequiredClientConfiguration({
  required String supabaseUrl,
  required String supabaseAnonKey,
  required String apiBaseUrl,
}) =>
    supabaseUrl.trim().isNotEmpty &&
    supabaseAnonKey.trim().isNotEmpty &&
    apiBaseUrl.trim().isNotEmpty;

bool shouldBlockClientFallback({
  required bool isReleaseMode,
  required bool isConfigured,
}) => isReleaseMode && !isConfigured;
