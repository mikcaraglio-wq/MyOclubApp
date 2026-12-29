/// Connection settings, passed at build/run time so they never live in the
/// repository:
///
///   flutter run -d chrome --dart-define-from-file=env.json
///
/// env.json (ignored by git) contains:
///   { "SUPABASE_URL": "https://xxxx.supabase.co", "SUPABASE_ANON_KEY": "eyJ...",
///     "VAPID_PUBLIC_KEY": "B..." }
///
/// Only the anon (public) key belongs here. Never the service_role key.
class AppConfig {
  static const supabaseUrl = String.fromEnvironment('SUPABASE_URL');
  static const supabaseAnonKey = String.fromEnvironment('SUPABASE_ANON_KEY');

  /// Public half of the key pair for push notifications; empty = no push.
  static const vapidPublicKey = String.fromEnvironment('VAPID_PUBLIC_KEY');

  static bool get isConfigured =>
      supabaseUrl.isNotEmpty && supabaseAnonKey.isNotEmpty;
}
