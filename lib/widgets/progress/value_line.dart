import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../models/progress.dart';
import '../../theme/app_palette.dart';
import '../kit/kit.dart';

// Un punto de la línea
class LinePoint {
  final DateTime date;
  final double value;

  const LinePoint(this.date, this.value);
}

// La línea de una sola medida con su cabecera: el día elegido y su valor en grande, y debajo la
// gráfica con sus puntos. Se elige otro día tocando o arrastrando el dedo
class ValueLine extends StatefulWidget {
  // Del más antiguo al más reciente
  final List<LinePoint> points;
  final String unit;
  final String Function(LinePoint point) title;
  // Lo que cambia el punto elegido respecto al primero
  final String Function(List<LinePoint> points, int index) detail;
  final String semanticsLabel;

  const ValueLine({
    super.key,
    required this.points,
    required this.unit,
    required this.title,
    required this.detail,
    required this.semanticsLabel,
  });

  @override
  State<ValueLine> createState() => _ValueLineState();
}

class _ValueLineState extends State<ValueLine> {
  static const height = 186.0;

  // La posición elegida; null es la última
  int? _index;

  int get _selected => (_index ?? widget.points.length - 1).clamp(0, widget.points.length - 1);

  @override
  void didUpdateWidget(ValueLine old) {
    super.didUpdateWidget(old);
    final index = _index;
    if (index == null || index >= old.points.length) return;
    // Al cambiar de medida o de datos sigue elegido el mismo día. Puede haber dos puntos del mismo día:
    // si el que estaba en esa posición sigue siendo de ese día, no se mueve
    final date = old.points[index].date;
    if (index < widget.points.length && widget.points[index].date == date) return;
    final found = widget.points.indexWhere((p) => p.date == date);
    _index = found < 0 ? null : found;
  }

  void _select(int index) => setState(() => _index = index.clamp(0, widget.points.length - 1));

  String _spoken(int index) => '${widget.title(widget.points[index])}, ${formatWeight(widget.points[index].value)} ${widget.unit}';

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final points = widget.points;
    final selected = _selected;
    final last = points.length - 1;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(widget.title(points[selected]), style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: p.ink)),
                  Text(widget.detail(points, selected), style: TextStyle(fontSize: 14, color: p.inkMuted)),
                ],
              ),
            ),
            const SizedBox(width: 12),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 170),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text.rich(
                  TextSpan(children: [
                    TextSpan(text: formatWeight(points[selected].value), style: displayStyle(context, size: 35)),
                    TextSpan(text: ' ${widget.unit}', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: p.inkMuted)),
                  ]),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        LayoutBuilder(
          builder: (context, constraints) {
            final painter = _LinePainter(
              points: points,
              selected: selected,
              palette: p,
              scaler: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.5),
            );
            final width = constraints.maxWidth;
            void pick(Offset at) => _select(painter.nearest(at.dx, width));

            return Semantics(
              container: true,
              excludeSemantics: true,
              label: widget.semanticsLabel,
              value: _spoken(selected),
              increasedValue: _spoken(math.min(selected + 1, last)),
              decreasedValue: _spoken(math.max(selected - 1, 0)),
              onIncrease: () => _select(selected + 1),
              onDecrease: () => _select(selected - 1),
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTapDown: (d) => pick(d.localPosition),
                onHorizontalDragStart: (d) => pick(d.localPosition),
                onHorizontalDragUpdate: (d) => pick(d.localPosition),
                child: CustomPaint(size: Size(width, height), painter: painter),
              ),
            );
          },
        ),
      ],
    );
  }
}

// Las marcas de la derecha van a pasos redondos, tres o cuatro
const _steps = [0.2, 0.5, 1.0, 2.0, 2.5, 5.0, 10.0, 20.0, 25.0, 50.0, 100.0, 200.0, 250.0, 500.0, 1000.0, 2000.0];

class _LinePainter extends CustomPainter {
  final List<LinePoint> points;
  final int selected;
  final AppPalette palette;
  final TextScaler scaler;

  _LinePainter({required this.points, required this.selected, required this.palette, required this.scaler});

  static const _side = 9.0;
  static const _top = 12.0;

  // El sitio de las marcas, según lo que ocupe la letra
  double get _margin => scaler.scale(13) * 3.2;

  double _x(int i, double width) {
    final plot = width - _margin;
    return points.length == 1 ? plot / 2 : _side + i * (plot - 2 * _side) / (points.length - 1);
  }

  int nearest(double dx, double width) {
    var best = 0;
    for (var i = 1; i < points.length; i++) {
      if ((_x(i, width) - dx).abs() < (_x(best, width) - dx).abs()) best = i;
    }
    return best;
  }

  (double, double, double) _range() {
    final values = points.map((p) => p.value);
    var low = values.reduce(math.min);
    var high = values.reduce(math.max);
    final step = _steps.firstWhere((s) => (high - low) / s <= 3, orElse: () => 5000);
    low = (low / step + 1e-6).floorToDouble() * step;
    high = (high / step - 1e-6).ceilToDouble() * step;
    if (high - low < step * 0.9) {
      low = math.max(0, low - step);
      high += step;
    }
    return (low, high, step);
  }

  TextPainter _text(String text) => TextPainter(
        text: TextSpan(text: text, style: TextStyle(fontFamily: 'Hanken Grotesk', fontSize: 13, color: palette.inkMuted)),
        textDirection: TextDirection.ltr,
        textScaler: scaler,
      )..layout();

  static String _day(DateTime d) =>
      '${d.day} ${const ['ene', 'feb', 'mar', 'abr', 'may', 'jun', 'jul', 'ago', 'sep', 'oct', 'nov', 'dic'][d.month - 1]}';

  @override
  void paint(Canvas canvas, Size size) {
    final (low, high, step) = _range();
    final bottom = size.height - scaler.scale(13) - 13;
    final right = size.width - _margin;
    double y(double v) => _top + (high - v) / (high - low) * (bottom - _top);

    final grid = Paint()
      ..color = palette.border
      ..strokeWidth = 1;
    for (var v = low; v <= high + 1e-6; v += step) {
      canvas.drawLine(Offset(0, y(v)), Offset(right, y(v)), grid);
      final label = _text(formatWeight(v));
      label.paint(canvas, Offset(size.width - label.width, y(v) - label.height / 2));
    }

    final at = [for (var i = 0; i < points.length; i++) Offset(_x(i, size.width), y(points[i].value))];

    final guide = Paint()
      ..color = palette.inkMuted
      ..strokeWidth = 1.2;
    for (var dy = at[selected].dy; dy < bottom; dy += 6) {
      canvas.drawLine(Offset(at[selected].dx, dy), Offset(at[selected].dx, math.min(dy + 3, bottom)), guide);
    }

    final path = Path()..moveTo(at.first.dx, at.first.dy);
    for (final point in at.skip(1)) {
      path.lineTo(point.dx, point.dy);
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = palette.ink
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );

    for (var i = 0; i < at.length; i++) {
      if (i != selected) canvas.drawCircle(at[i], 4.2, Paint()..color = palette.ink);
    }
    canvas.drawCircle(at[selected], 9, Paint()..color = palette.bg);
    canvas.drawCircle(at[selected], 7, Paint()..color = palette.accent);

    final first = _text(_day(points.first.date));
    first.paint(canvas, Offset(0, size.height - first.height));
    if (points.length > 1) {
      final end = _text(_day(points.last.date));
      end.paint(canvas, Offset(right - end.width, size.height - end.height));
    }
  }

  @override
  bool shouldRepaint(_LinePainter old) =>
      old.points != points || old.selected != selected || old.palette != palette || old.scaler != scaler;
}
