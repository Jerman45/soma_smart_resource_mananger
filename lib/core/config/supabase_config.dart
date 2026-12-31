class SupabaseConfig {
  const SupabaseConfig._();

  // Public client config only. Never put service-role keys here.
  // Override per environment with:
  // --dart-define=SUPABASE_URL=...
  // --dart-define=SUPABASE_ANON_KEY=...
  // --dart-define=SUPABASE_PROJECT_REF=...
  static const String url = String.fromEnvironment(
    'SUPABASE_URL',
    defaultValue: 'https://xjouxhpmojxpdjbqmstj.supabase.co',
  );
  static const String anonKey = String.fromEnvironment(
    'SUPABASE_ANON_KEY',
    defaultValue: 'sb_publishable_dVDFWaZciS_Cuj3AAFf85Q_L1VsxZGO',
  );
  static const String projectRef = String.fromEnvironment(
    'SUPABASE_PROJECT_REF',
    defaultValue: 'xjouxhpmojxpdjbqmstj',
  );

  // Deep-link callback used for Supabase password recovery (and compatible auth callbacks).
  // Must be registered in Supabase Auth Redirect URLs and platform deep-link config.
  static const String authCallbackUrl = String.fromEnvironment(
    'SUPABASE_AUTH_CALLBACK_URL',
    defaultValue: 'com.example.somasmartresourcemanager://login-callback',
  );

  static String get adminSessionFunctionUrl => '$url/functions/v1/admin-session';
  static String get adminLogoutFunctionUrl => '$url/functions/v1/admin-logout';
  static String get adminUploadFunctionUrl => '$url/functions/v1/admin-upload';
  static String get adminResourceFunctionUrl => '$url/functions/v1/admin-resource';
  static String get adminResourceListFunctionUrl =>
      '$url/functions/v1/admin-resource-list';
}
