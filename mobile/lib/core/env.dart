import 'package:flutter/foundation.dart';

/// Build-time configuration from `--dart-define`. Nothing secret is committed:
/// the publishable key has NO default, so a build without it shows a clear
/// error screen instead of failing at the first request.
///
/// Run (local stack, Android emulator):
/// `flutter run -d emulator-5554 --dart-define=SUPABASE_PUBLISHABLE_KEY=<key from npx supabase status>`
abstract final class Env {
  static const String _supabaseUrlDefine = String.fromEnvironment('SUPABASE_URL');

  /// Debug builds default to the local stack: 10.0.2.2 is how the Android
  /// emulator reaches the host machine. There is NO default in profile and
  /// release builds, and a release build only accepts https (F-04).
  static String get supabaseUrl =>
      _supabaseUrlDefine.isNotEmpty ? _supabaseUrlDefine : (kDebugMode ? 'http://10.0.2.2:54321' : '');

  /// True when [url] may be used. Release builds need an https URL with a
  /// host; debug and profile builds may use http for the local stack.
  static bool isSupabaseUrlAllowed(String url, {required bool release}) {
    final uri = Uri.tryParse(url.trim());
    if (uri == null || uri.host.isEmpty) return false;
    final scheme = uri.scheme.toLowerCase();
    return release ? scheme == 'https' : (scheme == 'https' || scheme == 'http');
  }

  /// The publishable (anon) key. Empty when not supplied.
  static const String supabasePublishableKey = String.fromEnvironment('SUPABASE_PUBLISHABLE_KEY');

  /// Map tile URL template. One value so the production tile source replaces
  /// it without code changes. The default is the public OpenStreetMap server,
  /// which is for DEVELOPMENT ONLY (low volume, attribution, identifying user
  /// agent; no bulk or production use).
  static const String mapTileUrl = String.fromEnvironment(
    'MAP_TILE_URL',
    defaultValue: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
  );

  /// Identifies this app to the tile server (flutter_map userAgentPackageName).
  static const String tileUserAgentPackage = 'com.findmywork.find_my_work';

  /// The build is usable: it has the key and an allowed backend URL.
  static bool isConfigValid({required String url, required bool hasKey, required bool release}) =>
      hasKey && isSupabaseUrlAllowed(url, release: release);

  /// Debug-only: `--dart-define=ALLOW_SCREENSHOTS=true` turns FLAG_SECURE off so
  /// reviewers can capture screens. A release or profile build ignores it.
  static const bool _allowScreenshotsDefine = bool.fromEnvironment('ALLOW_SCREENSHOTS');

  static bool get allowScreenshots => screenshotsAllowed(debug: kDebugMode, define: _allowScreenshotsDefine);

  /// Pure rule, so a test can prove a release build ignores the define.
  static bool screenshotsAllowed({required bool debug, required bool define}) => debug && define;

  static bool get hasPublishableKey => supabasePublishableKey.trim().isNotEmpty;
}
