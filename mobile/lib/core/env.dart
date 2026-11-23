/// Build-time configuration from `--dart-define`. Nothing secret is committed:
/// the publishable key has NO default, so a build without it shows a clear
/// error screen instead of failing at the first request.
///
/// Run (local stack, Android emulator):
/// `flutter run -d emulator-5554 --dart-define=SUPABASE_PUBLISHABLE_KEY=<key from npx supabase status>`
abstract final class Env {
  /// 10.0.2.2 is how the Android emulator reaches the host machine.
  static const String supabaseUrl = String.fromEnvironment('SUPABASE_URL', defaultValue: 'http://10.0.2.2:54321');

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

  static bool get hasPublishableKey => supabasePublishableKey.trim().isNotEmpty;
}
