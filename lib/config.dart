/// Connection settings, passed at build/run time so they never live in the
/// repository:
///
///   flutter run -d chrome --dart-define-from-file=env.json
///
/// env.json (ignored by git) contains:
///   { "SUPABASE_URL": "https://xxxx.supabase.co", "SUPABASE_ANON_KEY": "eyJ..." }
///
/// Only the anon (public) key belongs here. Never the service_role key.
class AppConfig {
  static const supabaseUrl = String.fromEnvironment('SUPABASE_URL');
  static const supabaseAnonKey = String.fromEnvironment('SUPABASE_ANON_KEY');

  static bool get isConfigured =>
      supabaseUrl.isNotEmpty && supabaseAnonKey.isNotEmpty;
}
