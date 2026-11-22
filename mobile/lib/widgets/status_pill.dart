import 'package:flutter/material.dart';

import '../core/icons.dart';
import '../core/tokens.dart';
import '../core/typography.dart';
import 'ticket_notch.dart';

enum PillStatus { pending, confirmed, standby, waiting, done, closed, fresh, lowReliability, owed, received }

/// Status pill (design system 5.5). Every status is icon + word + container
/// shape; colour is the third signal, so the pills survive greyscale.
class StatusPill extends StatelessWidget {
  const StatusPill({super.key, required this.status, required this.label});

  final PillStatus status;
  final String label;

  @override
  Widget build(BuildContext context) {
    final spec = _spec(status);
    return Semantics(
      label: label,
      excludeSemantics: true,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: FmwSizes.statusPill),
        child: CustomPaint(
          painter: _PillPainter(status),
          child: Padding(
            padding: EdgeInsets.only(
              left: status == PillStatus.lowReliability || status == PillStatus.owed ? 10 : 8,
              right: 8,
              top: 4,
              bottom: 4,
            ).add(status == PillStatus.waiting ? const EdgeInsets.symmetric(horizontal: 4) : EdgeInsets.zero),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (status == PillStatus.waiting) ...[
                  Icon(FmwIcons.lock, size: 16, color: spec.fg),
                  const SizedBox(width: 2),
                ],
                Icon(spec.icon, size: 16, color: spec.fg),
                const SizedBox(width: FmwSpacing.s1),
                Flexible(
                  child: Text(label, style: FmwType.secondaryStrong.copyWith(color: spec.fg)),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Spec {
  const _Spec(this.icon, this.fg, this.fill);
  final IconData icon;
  final Color fg;
  final Color? fill;
}

_Spec _spec(PillStatus s) => switch (s) {
  PillStatus.pending => const _Spec(FmwIcons.clock, FmwColors.ink, FmwColors.card),
  PillStatus.confirmed => const _Spec(FmwIcons.check, FmwColors.success, FmwColors.successTint),
  PillStatus.standby => const _Spec(FmwIcons.hourglass, FmwColors.ink, FmwColors.card),
  PillStatus.waiting => const _Spec(FmwIcons.hourglass, FmwColors.info, FmwColors.infoTint),
  PillStatus.done => const _Spec(FmwIcons.flag, FmwColors.ink, FmwColors.sage),
  PillStatus.closed => const _Spec(FmwIcons.minus, FmwColors.muted, null),
  PillStatus.fresh => const _Spec(FmwIcons.userPlus, FmwColors.ink, FmwColors.card),
  PillStatus.lowReliability => const _Spec(FmwIcons.warning, FmwColors.warning, FmwColors.warningTint),
  PillStatus.owed => const _Spec(FmwIcons.rupee, FmwColors.warning, FmwColors.warningTint),
  PillStatus.received => const _Spec(FmwIcons.check, FmwColors.success, FmwColors.successTint),
};

class _PillPainter extends CustomPainter {
  _PillPainter(this.status);
  final PillStatus status;

  @override
  void paint(Canvas canvas, Size size) {
    final spec = _spec(status);
    final fill = spec.fill == null ? null : (Paint()..color = spec.fill!);
    final rect = Offset.zero & size;

    RRect rr(double r) => RRect.fromRectAndRadius(rect, Radius.circular(r));
    Paint stroke(Color c, double w) => Paint()
      ..color = c
      ..style = PaintingStyle.stroke
      ..strokeWidth = w;
    // Inset so the stroke stays inside the bounds.
    RRect inset(double r, double w) => RRect.fromRectAndRadius(rect.deflate(w / 2), Radius.circular(r));

    switch (status) {
      case PillStatus.pending:
      case PillStatus.fresh:
        canvas.drawRRect(rr(FmwRadii.xs), fill!);
        canvas.drawRRect(inset(FmwRadii.xs, 1.5), stroke(FmwColors.edge, 1.5));
      case PillStatus.confirmed:
      case PillStatus.received:
        canvas.drawRRect(rr(size.height / 2), fill!);
      case PillStatus.standby:
        canvas.drawRRect(rr(FmwRadii.xs), fill!);
        canvas.drawPath(dashedPath(Path()..addRRect(inset(FmwRadii.xs, 1.5))), stroke(FmwColors.edge, 1.5));
      case PillStatus.waiting:
        // Notched like the ticket: semicircles cut from the left and right middle.
        const r = 5.0;
        final body = Path()..addRRect(rr(FmwRadii.xs));
        final cut = Path()
          ..addOval(Rect.fromCircle(center: Offset(0, size.height / 2), radius: r))
          ..addOval(Rect.fromCircle(center: Offset(size.width, size.height / 2), radius: r));
        canvas.drawPath(Path.combine(PathOperation.difference, body, cut), fill!);
      case PillStatus.done:
        canvas.drawRect(rect, fill!);
      case PillStatus.closed:
        canvas.drawRRect(inset(FmwRadii.xs, 1), stroke(FmwColors.hairline, 1));
      case PillStatus.lowReliability:
      case PillStatus.owed:
        canvas.drawRRect(rr(FmwRadii.xs), fill!);
        canvas.drawRect(Rect.fromLTWH(0, 0, 2, size.height), Paint()..color = FmwColors.warning);
    }
  }

  @override
  bool shouldRepaint(_PillPainter old) => old.status != status;
}
