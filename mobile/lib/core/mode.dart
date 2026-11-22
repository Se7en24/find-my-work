import 'package:flutter/material.dart';

import 'tokens.dart';

enum AppMode { seeker, employer }

/// Per-mode colourway (design_tokens.json "modes"). Accent appears only in
/// the four places the design system allows: nav marker, main button, mode
/// pill, selected state.
@immutable
class FmwMode extends ThemeExtension<FmwMode> {
  const FmwMode({
    required this.mode,
    required this.accent,
    required this.accentPressed,
    required this.accentTint,
    required this.accentText,
    required this.onAccent,
    required this.primaryBg,
    required this.primaryFg,
    required this.primaryBgPressed,
    required this.navActiveFill,
    required this.navActiveIcon,
    required this.selectedFill,
    required this.selectedBorder,
  });

  final AppMode mode;
  final Color accent;
  final Color accentPressed;
  final Color accentTint;
  final Color accentText;
  final Color onAccent;
  final Color primaryBg;
  final Color primaryFg;
  final Color primaryBgPressed;
  final Color navActiveFill;
  final Color navActiveIcon;
  final Color selectedFill;
  final Color selectedBorder;

  static const FmwMode seeker = FmwMode(
    mode: AppMode.seeker,
    accent: FmwColors.lime,
    accentPressed: FmwColors.limePressed,
    accentTint: FmwColors.limeTint,
    accentText: FmwColors.limeDeep,
    onAccent: FmwColors.ink,
    primaryBg: FmwColors.ink,
    primaryFg: FmwColors.lime,
    primaryBgPressed: FmwColors.inkPressed,
    navActiveFill: FmwColors.lime,
    navActiveIcon: FmwColors.ink,
    selectedFill: FmwColors.lime,
    selectedBorder: FmwColors.ink,
  );

  static const FmwMode employer = FmwMode(
    mode: AppMode.employer,
    accent: FmwColors.blue,
    accentPressed: FmwColors.bluePressed,
    accentTint: FmwColors.blueTint,
    accentText: FmwColors.blueDeep,
    onAccent: FmwColors.card,
    primaryBg: FmwColors.blue,
    primaryFg: FmwColors.card,
    primaryBgPressed: FmwColors.bluePressed,
    navActiveFill: FmwColors.blue,
    navActiveIcon: FmwColors.card,
    selectedFill: FmwColors.blueTint,
    selectedBorder: FmwColors.blue,
  );

  static FmwMode of(AppMode m) => m == AppMode.seeker ? seeker : employer;

  /// Text-button / link colour: limeDeep (seeker) or blue (employer).
  Color get link => mode == AppMode.seeker ? FmwColors.limeDeep : FmwColors.blue;

  /// Pressed fill of a selected chip.
  Color get selectedPressed => mode == AppMode.seeker ? FmwColors.limePressed : FmwColors.blueTint;

  @override
  FmwMode copyWith() => this;

  @override
  FmwMode lerp(ThemeExtension<FmwMode>? other, double t) => t < 0.5 ? this : (other as FmwMode? ?? this);
}

extension FmwThemeContext on BuildContext {
  FmwMode get fmw => Theme.of(this).extension<FmwMode>() ?? FmwMode.seeker;
}
