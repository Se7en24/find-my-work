import 'package:flutter/material.dart';

import '../core/tokens.dart';

/// The ticket notch (design system 3.2, 5.3): a dashed divider whose left and
/// right ends are cut by 8 dp semicircles in the page colour. Painted as one
/// cheap strip inside the card, with no clip layers.
///
/// Place it full width between the card's padded sections. [notchColor] must be
/// the colour behind the card (paper normally, limeTint inside the rescue strip).
class TicketDivider extends StatelessWidget {
  const TicketDivider({
    super.key,
    this.notchColor = FmwColors.paper,
    this.outlineColor = FmwColors.hairline,
    this.lineColor = FmwColors.hairline,
  });

  final Color notchColor;
  final Color outlineColor;
  final Color lineColor;

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: CustomPaint(
        painter: _TicketDividerPainter(notchColor, outlineColor, lineColor),
        child: const SizedBox(width: double.infinity, height: FmwRadii.ticketNotch * 2),
      ),
    );
  }
}

class _TicketDividerPainter extends CustomPainter {
  _TicketDividerPainter(this.notch, this.outline, this.line);
  final Color notch;
  final Color outline;
  final Color line;

  @override
  void paint(Canvas canvas, Size size) {
    const r = FmwRadii.ticketNotch;
    final cy = size.height / 2;
    canvas.save();
    canvas.clipRect(Rect.fromLTWH(0, -r, size.width, size.height + 2 * r));
    final fill = Paint()..color = notch;
    final stroke = Paint()
      ..color = outline
      ..style = PaintingStyle.stroke
      ..strokeWidth = FmwBorders.hairline;
    for (final x in [0.0, size.width]) {
      canvas.drawCircle(Offset(x, cy), r, fill);
      canvas.drawCircle(Offset(x, cy), r - 0.5, stroke);
    }
    canvas.restore();

    // Dashed hairline between the notches, 4 dash / 3 gap.
    final dash = Paint()
      ..color = line
      ..strokeWidth = FmwBorders.hairline;
    var x = r + 4;
    while (x < size.width - r - 4) {
      canvas.drawLine(Offset(x, cy), Offset(x + 4, cy), dash);
      x += 7;
    }
  }

  @override
  bool shouldRepaint(_TicketDividerPainter old) => old.notch != notch || old.outline != outline || old.line != line;
}

/// Path helper: dashed outline of a rounded rectangle.
Path dashedPath(Path source, {double dash = 4, double gap = 3}) {
  final out = Path();
  for (final metric in source.computeMetrics()) {
    var d = 0.0;
    while (d < metric.length) {
      out.addPath(metric.extractPath(d, (d + dash).clamp(0, metric.length)), Offset.zero);
      d += dash + gap;
    }
  }
  return out;
}
