/// Supabase connection config.
///
/// Resolution order for each value:
///   1. `--dart-define` (compile-time) — wins, useful for CI / release builds.
///   2. empty -> the app stays in **offline mode**: no network calls, and
///      screens that need live railway data say so honestly instead of
///      showing mock/substituted data.
///
/// Only PUBLIC values belong here. The anon key is safe by design — it is
/// guarded by Row Level Security, not by secrecy. Privileged keys (RailKit,
/// service-role and provider keys) live ONLY as Supabase Edge Function secrets.
///
/// To go live:
///   flutter run --dart-define=SUPABASE_URL=https://xxxx.supabase.co \
///               --dart-define=SUPABASE_ANON_KEY=eyJ...
class SupabaseConfig {
  const SupabaseConfig._();

  static const String _urlDefine = String.fromEnvironment(
    "SUPABASE_URL",
    defaultValue: "",
  );
  static const String _anonKeyDefine = String.fromEnvironment(
    "SUPABASE_ANON_KEY",
    defaultValue: "",
  );

  static const String _defaultUrl = "https://mokxoomaujfuhusxbojx.supabase.co";
  static const String _defaultAnonKey =
      "eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6Im1va3hvb21hdWpmdWh1c3hib2p4Iiwicm9sZSI6ImFub24iLCJpYXQiOjE3ODQ0NTE5MzEsImV4cCI6MjEwMDAyNzkzMX0.qaKsihNfiHeRq95mGGxV5wjMAOjG3sYcz417L-YATA8";

  static String get url {
    return _urlDefine.isNotEmpty ? _urlDefine : _defaultUrl;
  }

  static String get anonKey {
    return _anonKeyDefine.isNotEmpty ? _anonKeyDefine : _defaultAnonKey;
  }

  /// When false, the app runs entirely offline (no backend calls).
  static bool get isConfigured => url.isNotEmpty && anonKey.isNotEmpty;
}
