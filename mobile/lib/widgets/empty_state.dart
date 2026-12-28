import 'package:flutter/material.dart';

import '../core/mode.dart';
import '../core/tokens.dart';
import '../core/typography.dart';
import 'fmw_button.dart';
import 'ticket_notch.dart';

/// Empty state (design system 5.14): centred, simple flat placeholder shape,
/// grade-5 headline, one line of explanation, at most one action. Real
/// illustrations replace [_PlaceholderShape] later. No illustration on cancel,
/// compensation or reliability screens: pass [showShape] false there.
class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    required this.title,
    required this.body,
    this.actionLabel,
    this.onAction,
    this.showShape = true,
    this.secondaryLabel,
    this.onSecondary,
  });

  final String title;
  final String body;
  final String? actionLabel;
  final VoidCallback? onAction;
  final bool showShape;

  /// An optional second button, shown under the first as a secondary button.
  final String? secondaryLabel;
  final VoidCallback? onSecondary;

  @override
  Widget build(BuildContext context) {
    final m = context.fmw;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(FmwSpacing.s6),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 360),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (showShape) ...[
                ExcludeSemantics(child: _PlaceholderShape(tint: m.accentTint)),
                const SizedBox(height: FmwSpacing.s6),
              ],
              Semantics(
                header: true,
                child: Text(title, textAlign: TextAlign.center, style: FmwType.title1),
              ),
              const SizedBox(height: FmwSpacing.s2),
              Text(
                body,
                textAlign: TextAlign.center,
                style: FmwType.body.copyWith(color: FmwColors.ink2),
              ),
              if (actionLabel != null) ...[
                const SizedBox(height: FmwSpacing.s6),
                FmwButton(label: actionLabel!, onPressed: onAction, expand: false),
              ],
              if (secondaryLabel != null) ...[
                const SizedBox(height: FmwSpacing.s3),
                FmwButton(label: secondaryLabel!, onPressed: onSecondary, kind: FmwButtonKind.secondary, expand: false),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// A flat ticket outline: ink 2 dp stroke, one accent tint, two notches.
class _PlaceholderShape extends StatelessWidget {
  const _PlaceholderShape({required this.tint});
  final Color tint;

  @override
  Widget build(BuildContext context) => CustomPaint(size: const Size(112, 80), painter: _ShapePainter(tint));
}

class _ShapePainter extends CustomPainter {
  _ShapePainter(this.tint);
  final Color tint;

  @override
  void paint(Canvas canvas, Size size) {
    final rr = RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(FmwRadii.lg));
    final body = Path()..addRRect(rr);
    final cut = Path()
      ..addOval(Rect.fromCircle(center: Offset(size.width * 0.34, 0), radius: 8))
      ..addOval(Rect.fromCircle(center: Offset(size.width * 0.34, size.height), radius: 8));
    final shape = Path.combine(PathOperation.difference, body, cut);
    canvas.drawPath(shape, Paint()..color = tint);
    canvas.drawPath(
      shape,
      Paint()
        ..color = FmwColors.ink
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );
    final dash = dashedPath(
      Path()
        ..moveTo(size.width * 0.34, 12)
        ..lineTo(size.width * 0.34, size.height - 12),
      dash: 3,
      gap: 4,
    );
    canvas.drawPath(
      dash,
      Paint()
        ..color = FmwColors.ink
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );
    final bar = Paint()..color = FmwColors.ink;
    canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTWH(size.width * 0.5, 28, 40, 6), const Radius.circular(3)),
      bar,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTWH(size.width * 0.5, 44, 26, 6), const Radius.circular(3)),
      bar,
    );
  }

  @override
  bool shouldRepaint(_ShapePainter old) => old.tint != tint;
}
