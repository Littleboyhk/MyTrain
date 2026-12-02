import 'supabase_config.dart';

/// Configuration for the optional, on-demand 3D Live View asset pack.
///
/// The `.glb` models and textures are never bundled into the app binary so that
/// fresh installs stay lightweight. Users opt in via Settings, download the
/// pack once, and can clear the cached files at any time.
class ThreeDConfig {
  const ThreeDConfig._();

  static const String _packUrlDefine = String.fromEnvironment(
    'THREE_D_PACK_URL',
    defaultValue: '',
  );

  /// Expected schema version for the remote/local 3D manifest.
  static const int packVersion = 1;

  /// Approximate remote HD pack size displayed before download starts.
  static const int estimatedRemotePackBytes = 12 * 1024 * 1024;

  /// Public Supabase Storage bucket holding `manifest.json` and `.glb` meshes.
  static const String storageBucket = '3d-assets';

  /// Resolved URL of the remote `manifest.json`, or empty when offline-only.
  static String get manifestUrl {
    if (_packUrlDefine.isNotEmpty) return _packUrlDefine;
    if (!SupabaseConfig.isConfigured) return '';
    final base = SupabaseConfig.url.replaceAll(RegExp(r'/+$'), '');
    return '$base/storage/v1/object/public/$storageBucket/manifest.json';
  }
}
