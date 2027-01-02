import 'package:flutter/material.dart';

import '../../theme/app_palette.dart';

// La línea pequeña de una fila: cómo ha ido el ejercicio, con un punto en la última vez
class Sparkline extends StatelessWidget {
  final List<double> values;

  const Sparkline({super.key, required this.values});

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return ExcludeSemantics(child: CustomPaint(size: const Size(48, 28), painter: _SparklinePainter(values, palette.inkMuted, palette.accent)));
  }
}

class _SparklinePainter extends CustomPainter {
  final List<double> values;
  final Color line;
  final Color dot;

  _SparklinePainter(this.values, this.line, this.dot);

  @override
  void paint(Canvas canvas, Size size) {
    final low = values.reduce((a, b) => a < b ? a : b);
    final high = values.reduce((a, b) => a > b ? a : b);
    Offset at(int i) => Offset(
          values.length == 1 ? size.width / 2 : 4 + i * (size.width - 8) / (values.length - 1),
          high == low ? size.height / 2 : 4 + (high - values[i]) / (high - low) * (size.height - 8),
        );

    if (values.length > 1) {
      final path = Path()..moveTo(at(0).dx, at(0).dy);
      for (var i = 1; i < values.length; i++) {
        path.lineTo(at(i).dx, at(i).dy);
      }
      canvas.drawPath(
          path,
          Paint()
            ..color = line
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2);
    }
    canvas.drawCircle(at(values.length - 1), 3.6, Paint()..color = dot);
  }

  @override
  bool shouldRepaint(_SparklinePainter old) => old.values != values || old.line != line || old.dot != dot;
}
