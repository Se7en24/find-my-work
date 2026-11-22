/// Single source of the product name (decision D10: the name stays
/// replaceable in one place). Everything user-visible reads it from here
/// (via the `{appName}` placeholder in the ARB file).
abstract final class AppConfig {
  static const String appName = 'Find My Work';
  static const String shortName = 'FMW';
  static const String area = 'Kottayam';
}
