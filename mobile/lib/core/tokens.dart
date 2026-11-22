import 'package:flutter/animation.dart';

/// Colour tokens. Hand-mapped from docs/design_tokens.json (light set);
/// test/tokens_test.dart fails if any value drifts from the JSON file.
abstract final class FmwColors {
  static const Color ink = Color(0xFF1B1F24);
  static const Color ink2 = Color(0xFF3D454E);
  static const Color muted = Color(0xFF586069);
  static const Color paper = Color(0xFFF6F7F2);
  static const Color card = Color(0xFFFFFFFF);
  static const Color sage = Color(0xFFECF0E4);
  static const Color sagePressed = Color(0xFFE0E6D4);
  static const Color hairline = Color(0xFFDDE1D6);
  static const Color edge = Color(0xFF7A828A);
  static const Color lime = Color(0xFFC9F23F);
  static const Color limePressed = Color(0xFFB9DB2C);
  static const Color limeTint = Color(0xFFEAF6BF);
  static const Color limeDeep = Color(0xFF3E5400);
  static const Color blue = Color(0xFF2459D6);
  static const Color bluePressed = Color(0xFF1D49B0);
  static const Color blueTint = Color(0xFFE3EBFC);
  static const Color blueDeep = Color(0xFF1B45A8);
  static const Color inkPressed = Color(0xFF2E353D);
  static const Color success = Color(0xFF1E6B35);
  static const Color successTint = Color(0xFFE1F0E3);
  static const Color warning = Color(0xFF8A4B00);
  static const Color warningTint = Color(0xFFFBEBCB);
  static const Color danger = Color(0xFFB3261E);
  static const Color dangerTint = Color(0xFFFBE4E1);
  static const Color info = Color(0xFF3A4650);
  static const Color infoTint = Color(0xFFE8EDF0);
  static const Color disabledBg = Color(0xFFE6E8E0);
  static const Color disabledFg = Color(0xFF7C838B);
  static const Color focusRing = Color(0xFF1B1F24);
  static const Color focusGap = Color(0xFFF6F7F2);
  static const Color skeleton = Color(0xFFE8EBE1);
  static const Color scrim = Color(0x991B1F24); // 60%
  static const Color pressOverlayOnLight = Color(0x141B1F24); // 8%
  static const Color pressOverlayOnInk = Color(0x1FF6F7F2); // 12%
  static const Color starFilled = ink;
  static const Color starEmpty = edge;
}

abstract final class FmwSpacing {
  static const double s1 = 4;
  static const double s2 = 8;
  static const double s3 = 12;
  static const double s4 = 16;
  static const double s5 = 20;
  static const double s6 = 24;
  static const double s8 = 32;
  static const double s10 = 40;
  static const double s12 = 48;
  static const double s16 = 64;
}

abstract final class FmwRadii {
  static const double xs = 4;
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double sheetTop = 20;
  static const double pill = 999;
  static const double ticketNotch = 8;
}

abstract final class FmwSizes {
  static const double tapTarget = 48;
  static const double buttonPrimary = 56;
  static const double buttonSecondary = 48;
  static const double chipVisual = 36;
  static const double statusPill = 28;
  static const double input = 56;
  static const double otpBoxW = 48;
  static const double otpBoxH = 56;
  static const double topBar = 56;
  static const double bottomNav = 64;
  static const double postButton = 56;
  static const double postButtonRaise = 16;
  static const double listTileMin = 56;
  static const double icon = 24;
  static const double iconCard = 28;
  static const double avatar = 40;
  static const double stepperButton = 48;
  static const double snackbarMin = 48;
  static const double maxContentWidth = 560;
  static const double screenMargin = 16;
}

abstract final class FmwBorders {
  static const double hairline = 1;
  static const double control = 1.5;
  static const double selected = 2;
  static const double focus = 2;
}

abstract final class FmwMotion {
  static const Duration press = Duration(milliseconds: 100);
  static const Duration fast = Duration(milliseconds: 150);
  static const Duration base = Duration(milliseconds: 200);
  static const Duration sheet = Duration(milliseconds: 240);
  static const Duration skeletonPulse = Duration(milliseconds: 1200);
  static const Curve standard = Cubic(0.2, 0.0, 0.0, 1.0);
  static const Curve decelerate = Cubic(0.0, 0.0, 0.2, 1.0);
  static const Curve accelerate = Cubic(0.4, 0.0, 1.0, 1.0);
}
