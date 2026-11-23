import 'package:flutter/material.dart';

import '../core/tokens.dart';
import '../core/typography.dart';

/// Snackbar (design system 5.12): floating, ink fill, paper text, lime action,
/// 48 dp minimum, never stacks (the new one replaces the old). For neutral or
/// success messages only; errors that need action are inline banners.
void showFmwSnack(
  BuildContext context,
  String message, {
  String? actionLabel,
  VoidCallback? onAction,
  Duration duration = const Duration(seconds: 4),
}) => showFmwSnackOn(
  ScaffoldMessenger.of(context),
  message,
  actionLabel: actionLabel,
  onAction: onAction,
  duration: duration,
);

/// Same, on a messenger captured earlier (use it when the screen that asks may be gone by the time the message shows).
void showFmwSnackOn(
  ScaffoldMessengerState messenger,
  String message, {
  String? actionLabel,
  VoidCallback? onAction,
  Duration duration = const Duration(seconds: 4),
}) {
  messenger.hideCurrentSnackBar();
  messenger.showSnackBar(
    SnackBar(
      duration: duration,
      margin: const EdgeInsets.all(FmwSpacing.s4),
      content: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: FmwSizes.snackbarMin - 28),
        child: Align(
          alignment: Alignment.centerLeft,
          child: Text(message, style: FmwType.body.copyWith(color: FmwColors.paper)),
        ),
      ),
      action: actionLabel == null
          ? null
          : SnackBarAction(label: actionLabel, textColor: FmwColors.lime, onPressed: onAction ?? () {}),
    ),
  );
}
