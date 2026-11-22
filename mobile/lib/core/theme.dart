import 'package:flutter/material.dart';

import 'mode.dart';
import 'tokens.dart';
import 'typography.dart';

/// Builds the one ThemeData for the app (design system 5.0). Mode is carried
/// by the [FmwMode] extension; nothing else changes between modes.
ThemeData buildFmwTheme(AppMode mode) {
  final m = FmwMode.of(mode);
  const scheme = ColorScheme(
    brightness: Brightness.light,
    primary: FmwColors.ink,
    onPrimary: FmwColors.lime,
    secondary: FmwColors.lime,
    onSecondary: FmwColors.ink,
    error: FmwColors.danger,
    onError: FmwColors.card,
    surface: FmwColors.card,
    onSurface: FmwColors.ink,
    surfaceContainerLowest: FmwColors.paper,
    outline: FmwColors.edge,
    outlineVariant: FmwColors.hairline,
    scrim: FmwColors.ink,
    surfaceTint: Colors.transparent,
  );

  final text = TextTheme(
    displayMedium: FmwType.displayPay,
    headlineMedium: FmwType.title1,
    titleLarge: FmwType.title2,
    titleMedium: FmwType.title3,
    bodyLarge: FmwType.body,
    bodyMedium: FmwType.secondary,
    labelLarge: FmwType.label,
    labelMedium: FmwType.labelSmall,
    labelSmall: FmwType.caption,
  );

  final roundedMd = RoundedRectangleBorder(borderRadius: BorderRadius.circular(FmwRadii.md));

  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: FmwColors.paper,
    canvasColor: FmwColors.paper,
    fontFamily: FmwType.family,
    fontFamilyFallback: FmwType.fallback,
    textTheme: text,
    splashFactory: NoSplash.splashFactory,
    highlightColor: FmwColors.pressOverlayOnLight,
    visualDensity: VisualDensity.standard,
    materialTapTargetSize: MaterialTapTargetSize.padded,
    dividerColor: FmwColors.hairline,
    pageTransitionsTheme: const PageTransitionsTheme(
      builders: {
        TargetPlatform.android: FadeUpwardsPageTransitionsBuilder(),
        TargetPlatform.iOS: FadeUpwardsPageTransitionsBuilder(),
      },
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: FmwColors.paper,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      toolbarHeight: FmwSizes.topBar,
      titleTextStyle: FmwType.title3,
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: m.primaryBg,
        foregroundColor: m.primaryFg,
        minimumSize: const Size(120, FmwSizes.buttonPrimary),
        shape: roundedMd,
        textStyle: FmwType.label,
        elevation: 0,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        backgroundColor: FmwColors.card,
        foregroundColor: FmwColors.ink,
        minimumSize: const Size(120, FmwSizes.buttonSecondary),
        shape: roundedMd,
        side: const BorderSide(color: FmwColors.edge, width: FmwBorders.control),
        textStyle: FmwType.label,
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: m.link,
        minimumSize: const Size(FmwSizes.tapTarget, FmwSizes.tapTarget),
        textStyle: FmwType.labelSmall,
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: FmwColors.card,
      contentPadding: const EdgeInsets.symmetric(horizontal: FmwSpacing.s4, vertical: FmwSpacing.s4),
      hintStyle: FmwType.body.copyWith(color: FmwColors.muted),
      border: _field(FmwColors.edge, FmwBorders.control),
      enabledBorder: _field(FmwColors.edge, FmwBorders.control),
      focusedBorder: _field(FmwColors.ink, FmwBorders.selected),
      errorBorder: _field(FmwColors.danger, FmwBorders.selected),
      focusedErrorBorder: _field(FmwColors.danger, FmwBorders.selected),
      disabledBorder: _field(FmwColors.hairline, FmwBorders.hairline),
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: FmwColors.card,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      modalBarrierColor: FmwColors.scrim,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(FmwRadii.sheetTop)),
        side: BorderSide(color: FmwColors.hairline),
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: FmwColors.card,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(FmwRadii.lg),
        side: const BorderSide(color: FmwColors.hairline),
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: FmwColors.ink,
      contentTextStyle: FmwType.body.copyWith(color: FmwColors.paper),
      actionTextColor: FmwColors.lime,
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(FmwRadii.sm)),
    ),
    dividerTheme: const DividerThemeData(color: FmwColors.hairline, thickness: 1, space: 1),
    extensions: [m],
  );
}

OutlineInputBorder _field(Color c, double w) => OutlineInputBorder(
  borderRadius: BorderRadius.circular(FmwRadii.sm),
  borderSide: BorderSide(color: c, width: w),
);
