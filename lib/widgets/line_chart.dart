import 'package:flutter/material.dart';

import '../utils/chart_math.dart';

// Un punto de la gráfica: su fecha, su valor, y una línea más para el tooltip (por ejemplo "3 series")
class ChartPoint {
  final DateTime date;
  final double value;
  final String detail;

  ChartPoint({required this.date, required this.value, this.detail = ''});
}

// Gráfica de una línea: la evolución de un valor entrenamiento a entrenamiento.
// Línea de 2 px, marcadores con un anillo del color de la tarjeta, rejilla fina y apagada, sin leyenda (una sola
// serie: el título de quien la usa ya dice qué es) y solo se escribe el valor del récord y del último punto.
// El resto se lee en el eje, en el tooltip y en la tabla que ofrece el panel.
// Al tocar la gráfica (o arrastrar el dedo por ella) el tooltip salta al punto más cercano; tocar el mismo punto
// otra vez lo quita.
class LineChart extends StatefulWidget {
  final List<ChartPoint> points;
  // Cómo se escribe un valor (con su unidad), en el eje, en las etiquetas y en el tooltip
  final String Function(num value) formatValue;
  final String Function(DateTime date) formatDate;
  // Lo que describe la gráfica para un lector de pantalla
  final String semanticsLabel;

  const LineChart({
    super.key,
    required this.points,
    required this.formatValue,
    required this.formatDate,
    required this.semanticsLabel,
  });

  @override
  State<LineChart> createState() => _LineChartState();
}

class _LineChartState extends State<LineChart> {
  static const _height = 240.0;
  static const _margin = EdgeInsets.fromLTRB(52, 28, 24, 30);

  int? _active;

  // Elige el punto más cercano en horizontal a donde se ha tocado
  void _select(_Layout layout, double x, {bool toggle = false}) {
    final index = nearestIndex(layout.xs, x);
    if (index < 0) return;

    setState(() => _active = toggle && _active == index ? null : index);
  }

  @override
  Widget build(BuildContext context) {
    if (widget.points.isEmpty) return const SizedBox.shrink();

    final scheme = Theme.of(context).colorScheme;

    return Semantics(
      label: widget.semanticsLabel,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final width = constraints.maxWidth;
          final layout = _Layout(widget.points, width, _height, _margin);
          // Si la lista de puntos ha cambiado y el punto elegido ya no existe, no hay tooltip
          final active = _active != null && _active! < widget.points.length ? _active : null;

          return GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapDown: (details) => _select(layout, details.localPosition.dx, toggle: true),
            onHorizontalDragUpdate: (details) => _select(layout, details.localPosition.dx),
            child: SizedBox(
              width: width,
              height: _height,
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  CustomPaint(
                    size: Size(width, _height),
                    painter: _ChartPainter(
                      points: widget.points,
                      layout: layout,
                      active: active,
                      formatValue: widget.formatValue,
                      formatDate: widget.formatDate,
                      line: scheme.primary,
                      grid: scheme.outlineVariant,
                      muted: scheme.onSurfaceVariant,
                      ink: scheme.onSurface,
                      ring: scheme.surfaceContainerLow,
                      // El lienzo no hereda la letra del tema: se le pasa para que los ejes usen la de Spotter
                      fontFamily: Theme.of(context).textTheme.bodySmall?.fontFamily,
                    ),
                  ),
                  if (active != null)
                    Positioned(
                      left: layout.px[active],
                      top: layout.py[active],
                      // El tooltip sale encima del punto; cerca del borde derecho se echa hacia la izquierda
                      child: Transform.translate(
                        offset: const Offset(0, -16),
                        child: FractionalTranslation(
                          translation: Offset(layout.px[active] > width * 0.65 ? -0.85 : -0.5, -1),
                          child: _Tooltip(
                            value: widget.formatValue(widget.points[active].value),
                            date: widget.formatDate(widget.points[active].date),
                            detail: widget.points[active].detail,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

// El tooltip: el valor primero y la fecha después
class _Tooltip extends StatelessWidget {
  final String value;
  final String date;
  final String detail;

  const _Tooltip({required this.value, required this.date, required this.detail});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final muted = TextStyle(fontSize: 12, color: scheme.onSurfaceVariant);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest,
        border: Border.all(color: scheme.outlineVariant),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(value, style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: scheme.onSurface)),
          Text(date, style: muted),
          if (detail.isNotEmpty) Text(detail, style: muted),
        ],
      ),
    );
  }
}

// Dónde cae cada punto en la pantalla y cómo es el eje vertical. Lo usan el dibujo y el tooltip
class _Layout {
  final double width;
  final double height;
  final EdgeInsets margin;
  late final List<double> xs;
  late final List<double> px;
  late final List<double> py;
  late final NiceTicks axis;

  _Layout(List<ChartPoint> points, this.width, this.height, this.margin) {
    final values = points.map((p) => p.value).toList();
    axis = niceTicks(values.reduce((a, b) => a < b ? a : b), values.reduce((a, b) => a > b ? a : b));

    final first = points.first.date.millisecondsSinceEpoch.toDouble();
    final last = points.last.date.millisecondsSinceEpoch.toDouble();
    final plotWidth = width - margin.left - margin.right;

    // Con un solo punto (o todos el mismo día) se centra
    px = [
      for (final p in points)
        margin.left + (last == first ? plotWidth / 2 : ((p.date.millisecondsSinceEpoch - first) / (last - first)) * plotWidth),
    ];
    py = [for (final p in points) yFor(p.value)];
    xs = px;
  }

  double get plotHeight => height - margin.top - margin.bottom;

  double yFor(num value) => margin.top + plotHeight - ((value - axis.min) / (axis.max - axis.min)) * plotHeight;
}

class _ChartPainter extends CustomPainter {
  final List<ChartPoint> points;
  final _Layout layout;
  final int? active;
  final String Function(num) formatValue;
  final String Function(DateTime) formatDate;
  final Color line;
  final Color grid;
  final Color muted;
  final Color ink;
  final Color ring;
  final String? fontFamily;

  _ChartPainter({
    required this.points,
    required this.layout,
    required this.active,
    required this.formatValue,
    required this.formatDate,
    required this.line,
    required this.grid,
    required this.muted,
    required this.ink,
    required this.ring,
    this.fontFamily,
  });

  // Pinta un texto colocado con respecto a un punto: centrado, a la izquierda o a la derecha de él
  void _text(Canvas canvas, String text, Offset anchor, TextStyle style, {TextAlign align = TextAlign.center, bool middle = false}) {
    final painter = TextPainter(text: TextSpan(text: text, style: style.copyWith(fontFamily: fontFamily)), textDirection: TextDirection.ltr)..layout();
    final dx = switch (align) {
      TextAlign.right || TextAlign.end => -painter.width,
      TextAlign.left || TextAlign.start => 0.0,
      _ => -painter.width / 2,
    };
    painter.paint(canvas, anchor + Offset(dx, middle ? -painter.height / 2 : 0));
  }

  @override
  void paint(Canvas canvas, Size size) {
    final m = layout.margin;
    final count = points.length;
    final axisStyle = TextStyle(fontSize: 11, color: muted);

    // Rejilla y eje vertical: hairline apagado, con el valor de cada marca
    final gridPaint = Paint()
      ..color = grid
      ..strokeWidth = 1;
    for (final tick in layout.axis.ticks) {
      final y = layout.yFor(tick);
      canvas.drawLine(Offset(m.left, y), Offset(size.width - m.right, y), gridPaint);
      _text(canvas, formatValue(tick), Offset(m.left - 6, y), axisStyle, align: TextAlign.right, middle: true);
    }

    // Eje horizontal: las fechas que caben sin pisarse (una fecha mide unos 65 px y los extremos van alineados hacia dentro)
    for (final index in spreadLabels(layout.px, 100)) {
      final align = count > 1 && index == 0
          ? TextAlign.left
          : count > 1 && index == count - 1
              ? TextAlign.right
              : TextAlign.center;
      _text(canvas, formatDate(points[index].date), Offset(layout.px[index], size.height - m.bottom + 8), axisStyle, align: align);
    }

    // La línea de la evolución
    if (count > 1) {
      final path = Path()..moveTo(layout.px.first, layout.py.first);
      for (var i = 1; i < count; i++) {
        path.lineTo(layout.px[i], layout.py[i]);
      }
      canvas.drawPath(
        path,
        Paint()
          ..color = line
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round,
      );
    }

    // Línea vertical del punto que se está mirando
    final current = active;
    if (current != null) {
      canvas.drawLine(
        Offset(layout.px[current], m.top),
        Offset(layout.px[current], size.height - m.bottom),
        Paint()
          ..color = muted
          ..strokeWidth = 1,
      );
    }

    // Marcadores, con un anillo del color de la tarjeta para que se lean aunque crucen la línea
    for (var i = 0; i < count; i++) {
      final center = Offset(layout.px[i], layout.py[i]);
      final radius = i == current ? 6.0 : 4.0;
      canvas.drawCircle(center, radius + 2, Paint()..color = ring);
      canvas.drawCircle(center, radius, Paint()..color = line);
    }

    // Los valores que se escriben: el más alto (el récord) y el último. Si están casi encima, solo el del récord
    final values = points.map((p) => p.value).toList();
    final maxIndex = values.indexOf(values.reduce((a, b) => a > b ? a : b));
    final labelled = {maxIndex, count - 1};
    if (maxIndex != count - 1 && (layout.px[maxIndex] - layout.px[count - 1]).abs() < 56) labelled.remove(count - 1);

    final valueStyle = TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: ink);
    for (final index in labelled) {
      _text(canvas, formatValue(points[index].value), Offset(layout.px[index], layout.py[index] - 24), valueStyle);
    }
  }

  @override
  bool shouldRepaint(_ChartPainter old) =>
      old.points != points || old.active != active || old.line != line || old.layout.width != layout.width;
}
