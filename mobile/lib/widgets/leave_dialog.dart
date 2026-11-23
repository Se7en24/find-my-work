import 'package:flutter/material.dart';

import '../core/tokens.dart';
import '../core/typography.dart';
import 'fmw_button.dart';

/// A two-button confirm dialog (design system 5.12). Returns true when the
/// first (confirming) button is chosen. Both buttons are the same size and
/// weight; the "stay" button comes first so it is the first focus.
Future<bool> showFmwConfirm(
  BuildContext context, {
  required String title,
  required String body,
  required String stayLabel,
  required String goLabel,
}) async {
  final go = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      backgroundColor: FmwColors.card,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(FmwRadii.lg)),
      title: Semantics(header: true, child: Text(title, style: FmwType.title2)),
      content: SingleChildScrollView(child: Text(body, style: FmwType.body)),
      actions: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            FmwButton(label: stayLabel, kind: FmwButtonKind.secondary, onPressed: () => Navigator.of(ctx).pop(false)),
            const SizedBox(height: FmwSpacing.s2),
            FmwButton(label: goLabel, kind: FmwButtonKind.secondary, onPressed: () => Navigator.of(ctx).pop(true)),
          ],
        ),
      ],
    ),
  );
  return go ?? false;
}
