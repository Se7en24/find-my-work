/// Single source of the product name (decision D10: the name stays
/// replaceable in one place). Everything user-visible reads it from here
/// (via the `{appName}` placeholder in the ARB file).
abstract final class AppConfig {
  static const String appName = 'Find My Work';
  static const String shortName = 'FMW';
  static const String area = 'Kottayam';

  /// Test builds show "Draft text. Not final." on the Terms and the Privacy notice while the text is a placeholder
  /// (`legalTextStatus` in the ARB). A release build leaves it off by default, and `scripts/ci/check_legal_final.js`
  /// fails the release pipeline while the text is still a draft. Override with --dart-define=SHOW_LEGAL_DRAFT_STRIP=true.
  static const bool showLegalDraftStrip = bool.fromEnvironment(
    'SHOW_LEGAL_DRAFT_STRIP',
    defaultValue: !bool.fromEnvironment('dart.vm.product'),
  );
}
