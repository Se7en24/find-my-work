import 'package:flutter/material.dart';

import '../core/tokens.dart';
import '../l10n/app_localizations.dart';

/// The D2 mark (docs/brand/mark_d2.svg) drawn with a CustomPainter so no SVG
/// package is needed: lime work slip with a location dot on a graphite tile.
class FmwMark extends StatelessWidget {
  const FmwMark({super.key, this.size = 48});
  final double size;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: AppLocalizations.of(context).markSemantics,
      image: true,
      excludeSemantics: true,
      child: CustomPaint(size: Size.square(size), painter: _MarkPainter()),
    );
  }
}

class _MarkPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 96;
    canvas.scale(s);
    final ink = Paint()..color = FmwColors.ink;
    final lime = Paint()..color = FmwColors.lime;
    canvas.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(0, 0, 96, 96), const Radius.circular(22)), ink);
    final body = Path()
      ..addRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(20, 26, 56, 44), const Radius.circular(4)));
    final cut = Path()
      ..addOval(Rect.fromCircle(center: const Offset(38, 26), radius: 5))
      ..addOval(Rect.fromCircle(center: const Offset(38, 70), radius: 5));
    canvas.drawPath(Path.combine(PathOperation.difference, body, cut), lime);
    final perf = Paint()
      ..color = FmwColors.ink
      ..strokeWidth = 2.5
      ..strokeCap = StrokeCap.round;
    for (var y = 36.0; y <= 60; y += 6) {
      canvas.drawLine(Offset(38, y), Offset(38, y + 0.1), perf);
    }
    canvas.drawCircle(const Offset(29, 48), 5, ink);
    canvas.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(46, 39, 22, 5), const Radius.circular(2.5)), ink);
    canvas.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(46, 51, 14, 5), const Radius.circular(2.5)), ink);
  }

  @override
  bool shouldRepaint(_MarkPainter old) => false;
}
