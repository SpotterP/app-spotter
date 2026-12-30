import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../utils/chart_math.dart';

// Un punto de la gráfica: su fecha, su valor, y una línea más para el tooltip (por ejemplo "3 series")
class ChartPoint {
  final DateTime date;
  final double value;
  final String detail;

  ChartPoint({required this.date, required this.value, this.detail = ''});
}

// Gráfica de una línea: la evolución de un valor entrenamiento a entrenamiento, al estilo del ticker de
// acciones de recent.design (1sr9bt9-stock-ticker-card-interaction):
// la línea se traza de izquierda a derecha al aparecer, hay una línea base discontinua a la altura del primer
// punto y, al tocar o arrastrar el dedo (o pasar el ratón por encima), el punto más cercano se ilumina:
// la parte izquierda de la línea queda en el color de acento con su relleno en degradado, la derecha en gris
// apagado, y sale una cruz vertical fina y un punto con halo. El tooltip flotante dice el valor, la fecha y
// cuánto ha subido o bajado respecto al primer punto (↑/↓).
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
    this.semanticsLabel = '',
  });

  @override
  State<LineChart> createState() => _LineChartState();
}

class _LineChartState extends State<LineChart> with TickerProviderStateMixin {
  static const _height = 240.0;
  static const _margin = EdgeInsets.fromLTRB(52, 28, 24, 30);
  // Lo que tarda la línea en trazarse de izquierda a derecha
  static const _drawInDuration = Duration(milliseconds: 650);
  // Lo que tarda el tooltip en aparecer
  static const _tooltipDuration = Duration(milliseconds: 180);

  static const _canvasKey = ValueKey('line_chart_canvas');

  late final AnimationController _controller;
  // La aparición del tooltip va en su propio control: solo se anima cuando sale, no en cada reconstrucción
  late final AnimationController _tooltipController;
  late final CurvedAnimation _tooltipOpacity;

  int? _active;
  // Si el punto elegido lo ha puesto el ratón al pasar por encima (y no un toque o un arrastre)
  bool _fromHover = false;
  bool _reduceMotion = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: _drawInDuration);
    _tooltipController = AnimationController(vsync: this, duration: _tooltipDuration);
    _tooltipOpacity = CurvedAnimation(parent: _tooltipController, curve: Curves.easeOut);
    _controller.forward();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduceMotion = MediaQuery.disableAnimationsOf(context);
    if (_reduceMotion) {
      // Sin animaciones la línea sale entera desde el primer fotograma
      _controller.stop();
      _controller.value = 1;
      _tooltipController.value = 1;
    }
  }

  @override
  void didUpdateWidget(LineChart old) {
    super.didUpdateWidget(old);
    // Solo se vuelve a trazar si los datos cambian de verdad, no en cada reconstrucción de la tarjeta
    if (_samePoints(old.points, widget.points)) return;

    if (_active != null && _active! >= widget.points.length) {
      _active = null;
      _fromHover = false;
      _tooltipController.value = 0;
    }
    if (_reduceMotion) {
      _controller.stop();
      _controller.value = 1;
    } else {
      _controller.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _tooltipOpacity.dispose();
    _tooltipController.dispose();
    _controller.dispose();
    super.dispose();
  }

  // Elige el punto más cercano en horizontal a donde se ha tocado (o pasado el ratón)
  void _select(_Layout layout, double x, {bool toggle = false, bool hover = false}) {
    final index = nearestIndex(layout.xs, x);
    if (index < 0) return;

    final next = toggle && _active == index ? null : index;
    final nextFromHover = next != null && hover;
    if (next == _active && nextFromHover == _fromHover) return;

    // El tooltip se funde al salir; al moverse entre puntos ya se queda a la vista, sin parpadear
    if (next == null) {
      _tooltipController.value = 0;
    } else if (_active == null) {
      if (_reduceMotion) {
        _tooltipController.value = 1;
      } else {
        _tooltipController.forward(from: 0);
      }
    }

    setState(() {
      _active = next;
      _fromHover = nextFromHover;
    });
  }

  // Al salir el ratón se quita el punto, pero solo si lo había puesto él (un toque o un arrastre se quedan)
  void _clearHover() {
    if (!_fromHover || _active == null) return;
    _tooltipController.value = 0;
    setState(() {
      _active = null;
      _fromHover = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (widget.points.isEmpty) return const SizedBox.shrink();

    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;
    // El acento es el amarillo de Spotter en oscuro y el dorado oscuro en claro, igual que en la web
    final accent = dark ? AppColors.spot : AppColors.lightSpotText;
    final dimmed = scheme.onSurfaceVariant.withValues(alpha: dark ? 0.6 : 0.55);

    return Semantics(
      label: widget.semanticsLabel,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final width = constraints.maxWidth;
          final layout = _Layout(widget.points, width, _height, _margin);
          // Si la lista de puntos ha cambiado y el punto elegido ya no existe, no hay tooltip
          final active = _active != null && _active! < widget.points.length ? _active : null;

          return MouseRegion(
            onHover: (event) => _select(layout, event.localPosition.dx, hover: true),
            onExit: (_) => _clearHover(),
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTapDown: (details) => _select(layout, details.localPosition.dx, toggle: true),
              onHorizontalDragStart: (details) => _select(layout, details.localPosition.dx),
              onHorizontalDragUpdate: (details) => _select(layout, details.localPosition.dx),
              // Al soltar se queda el último punto mirado, como antes
              onHorizontalDragEnd: (_) {},
              child: SizedBox(
                width: width,
                height: _height,
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Positioned.fill(
                      child: AnimatedBuilder(
                        animation: _controller,
                        builder: (context, _) {
                          final progress = _reduceMotion ? 1.0 : _controller.value;
                          return CustomPaint(
                            key: _canvasKey,
                            painter: _ChartPainter(
                              points: widget.points,
                              layout: layout,
                              active: active,
                              progress: progress,
                              formatValue: widget.formatValue,
                              formatDate: widget.formatDate,
                              accent: accent,
                              dimmed: dimmed,
                              fill: accent.withValues(alpha: dark ? 0.3 : 0.22),
                              grid: scheme.outlineVariant.withValues(alpha: dark ? 0.7 : 0.8),
                              muted: scheme.onSurfaceVariant,
                              ink: scheme.onSurface,
                              ring: scheme.surfaceContainerLow,
                              // El lienzo no hereda la letra del tema: se le pasa para que los ejes usen la de Spotter
                              fontFamily: theme.textTheme.bodySmall?.fontFamily,
                            ),
                          );
                        },
                      ),
                    ),
                    // El tooltip flotante: siempre en el árbol para que pueda fundirse al aparecer, pero vacío
                    // cuando no hay punto elegido (así desaparece del todo al tocar el mismo punto otra vez)
                    Positioned.fill(
                      child: IgnorePointer(
                        child: CustomSingleChildLayout(
                          delegate: _TooltipLayout(
                            anchor: active == null
                                ? Offset.zero
                                : Offset(layout.px[active], layout.py[active]),
                            bounds: Size(width, _height),
                          ),
                          child: FadeTransition(
                            opacity: _tooltipOpacity,
                            child: active == null
                                ? const SizedBox.shrink()
                                : _Tooltip(
                                    value: widget.formatValue(widget.points[active].value),
                                    date: widget.formatDate(widget.points[active].date),
                                    detail: widget.points[active].detail,
                                    delta: _deltaFor(active),
                                    deltaColor: _deltaColor(active),
                                    background: dark ? AppColors.darkSurfaceRaised : AppColors.lightSurfaceRaised,
                                    border: dark ? AppColors.darkBorder : AppColors.lightBorder,
                                    ink: dark ? AppColors.darkInk : AppColors.lightInk,
                                    muted: dark ? AppColors.darkInkMuted : AppColors.lightInkMuted,
                                  ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  // Cuánto ha cambiado el punto respecto al primero, en texto ("↑ 20.0 kg"). null si no hay con qué comparar
  // o si el valor es el mismo
  String? _deltaFor(int index) {
    if (widget.points.length < 2) return null;
    final change = widget.points[index].value - widget.points.first.value;
    if (change == 0) return null;
    return '${change > 0 ? '↑' : '↓'} ${widget.formatValue(change.abs())}';
  }

  Color _deltaColor(int index) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final up = widget.points[index].value >= widget.points.first.value;
    if (up) return dark ? AppColors.darkSuccess : AppColors.lightSuccess;
    return dark ? AppColors.darkDanger : AppColors.lightDanger;
  }
}

// Los puntos son los mismos si tienen las mismas fechas, valores y detalles (aunque sea otra lista)
bool _samePoints(List<ChartPoint> a, List<ChartPoint> b) {
  if (identical(a, b)) return true;
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i].date != b[i].date || a[i].value != b[i].value || a[i].detail != b[i].detail) return false;
  }
  return true;
}

// El tooltip: el valor destacado, la fecha, el detalle si lo hay y la insignia con la variación (↑/↓).
// Es una pastilla flotante del color de la superficie, con sombra para que se lea por encima de la línea.
class _Tooltip extends StatelessWidget {
  final String value;
  final String date;
  final String detail;
  final String? delta;
  final Color deltaColor;
  final Color background;
  final Color border;
  final Color ink;
  final Color muted;

  const _Tooltip({
    required this.value,
    required this.date,
    required this.detail,
    required this.delta,
    required this.deltaColor,
    required this.background,
    required this.border,
    required this.ink,
    required this.muted,
  });

  @override
  Widget build(BuildContext context) {
    const tabular = [FontFeature.tabularFigures()];
    final delta = this.delta;

    return Container(
      key: const ValueKey('line_chart_tooltip'),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: background,
        border: Border.all(color: border),
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(color: Colors.black.withValues(alpha: 0.22), blurRadius: 14, offset: const Offset(0, 4)),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // En ancho estrecho la insignia baja a la línea siguiente en vez de salirse
          Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 6,
            runSpacing: 4,
            children: [
              Text(
                value,
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: ink, fontFeatures: tabular),
              ),
              if (delta != null)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    color: deltaColor.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    delta,
                    key: const ValueKey('line_chart_delta'),
                    style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: deltaColor, fontFeatures: tabular),
                  ),
                ),
            ],
          ),
          Text(date, style: TextStyle(fontSize: 12, color: muted)),
          if (detail.isNotEmpty) Text(detail, style: TextStyle(fontSize: 11, color: muted)),
        ],
      ),
    );
  }
}

// Coloca el tooltip encima del punto elegido (o debajo si no cabe arriba) sin que se salga de la gráfica
class _TooltipLayout extends SingleChildLayoutDelegate {
  final Offset anchor;
  final Size bounds;

  const _TooltipLayout({required this.anchor, required this.bounds});

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) =>
      BoxConstraints.loose(Size(bounds.width, bounds.height));

  @override
  Offset getPositionForChild(Size size, Size childSize) {
    const margin = 4.0;
    const gap = 16.0;

    final maxX = math.max(margin, size.width - childSize.width - margin);
    final dx = (anchor.dx - childSize.width / 2).clamp(margin, maxX).toDouble();

    // Encima del punto; si no cabe, sale debajo
    var dy = anchor.dy - childSize.height - gap;
    if (dy < margin) dy = anchor.dy + gap;
    final maxY = math.max(margin, size.height - childSize.height - margin);
    dy = dy.clamp(margin, maxY).toDouble();

    return Offset(dx, dy);
  }

  @override
  bool shouldRelayout(_TooltipLayout old) => old.anchor != anchor || old.bounds != bounds;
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
    // En gráficas muy estrechas se deja al menos un píxel de ancho útil
    final plotWidth = math.max(1.0, width - margin.left - margin.right);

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
  // 0..1: cuánto de la línea se ha trazado ya de izquierda a derecha
  final double progress;
  final String Function(num) formatValue;
  final String Function(DateTime) formatDate;
  final Color accent;
  final Color dimmed;
  final Color fill;
  final Color grid;
  final Color muted;
  final Color ink;
  final Color ring;
  final String? fontFamily;

  _ChartPainter({
    required this.points,
    required this.layout,
    required this.active,
    required this.progress,
    required this.formatValue,
    required this.formatDate,
    required this.accent,
    required this.dimmed,
    required this.fill,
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
    final plotLeft = m.left;
    final plotRight = math.max(m.left + 1, size.width - m.right);
    final plotTop = m.top;
    final plotBottom = size.height - m.bottom;

    // Rejilla y eje vertical: hairline apagado, con el valor de cada marca
    final gridPaint = Paint()
      ..color = grid
      ..strokeWidth = 1;
    for (final tick in layout.axis.ticks) {
      final y = layout.yFor(tick);
      canvas.drawLine(Offset(plotLeft, y), Offset(plotRight, y), gridPaint);
      _text(canvas, formatValue(tick), Offset(m.left - 6, y), axisStyle, align: TextAlign.right, middle: true);
    }

    // Línea base horizontal discontinua a la altura del primer punto, como en el ticker de acciones
    canvas.drawPath(
      _dashedLine(Offset(plotLeft, layout.py.first), Offset(plotRight, layout.py.first)),
      Paint()
        ..color = muted.withValues(alpha: 0.45)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1,
    );

    // Eje horizontal: las fechas que caben sin pisarse (una fecha mide unos 65 px y los extremos van alineados hacia dentro)
    for (final index in spreadLabels(layout.px, 100)) {
      final align = count > 1 && index == 0
          ? TextAlign.left
          : count > 1 && index == count - 1
              ? TextAlign.right
              : TextAlign.center;
      _text(canvas, formatDate(points[index].date), Offset(layout.px[index], size.height - m.bottom + 8), axisStyle, align: align);
    }

    // La línea de la evolución, trazada de izquierda a derecha hasta donde va la animación
    if (count > 1) {
      // Longitud acumulada de la polilínea hasta cada punto: sirve para cortar por el punto activo
      final cumulative = <double>[0];
      for (var i = 1; i < count; i++) {
        final dx = layout.px[i] - layout.px[i - 1];
        final dy = layout.py[i] - layout.py[i - 1];
        cumulative.add(cumulative.last + math.sqrt(dx * dx + dy * dy));
      }
      final total = cumulative.last;
      final drawn = total * progress.clamp(0.0, 1.0);

      if (total > 0 && drawn > 0) {
        final linePath = Path()..moveTo(layout.px.first, layout.py.first);
        for (var i = 1; i < count; i++) {
          linePath.lineTo(layout.px[i], layout.py[i]);
        }
        final metric = linePath.computeMetrics().first;

        // Hasta dónde llega la parte iluminada: de la izquierda hasta el punto que se está mirando.
        // Sin punto elegido la línea entera va iluminada. A la derecha del punto, gris apagado y sin relleno.
        final selected = active;
        final litEnd = selected == null ? drawn : math.min(cumulative[selected], drawn);
        final litPath = litEnd > 0 ? metric.extractPath(0, litEnd) : null;
        final dimPath = selected != null && drawn > litEnd ? metric.extractPath(litEnd, drawn) : null;

        if (litPath != null) {
          // Relleno en degradado bajo la parte iluminada: del acento arriba a transparente abajo
          final end = metric.getTangentForOffset(litEnd)?.position ?? Offset(layout.px[selected ?? count - 1], layout.py[selected ?? count - 1]);
          final area = Path.from(litPath)
            ..lineTo(end.dx, plotBottom)
            ..lineTo(layout.px.first, plotBottom)
            ..close();
          canvas.drawPath(
            area,
            Paint()
              ..shader = LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [fill, fill.withValues(alpha: 0)],
              ).createShader(Rect.fromLTRB(plotLeft, plotTop, plotRight, plotBottom)),
          );
        }

        if (dimPath != null) {
          canvas.drawPath(
            dimPath,
            Paint()
              ..color = dimmed
              ..style = PaintingStyle.stroke
              ..strokeWidth = 2
              ..strokeCap = StrokeCap.round
              ..strokeJoin = StrokeJoin.round,
          );
        }

        if (litPath != null) {
          canvas.drawPath(
            litPath,
            Paint()
              ..color = accent
              ..style = PaintingStyle.stroke
              ..strokeWidth = 2.2
              ..strokeCap = StrokeCap.round
              ..strokeJoin = StrokeJoin.round,
          );
        }
      }
    }

    // Cruz vertical fina y punto activo con halo, en el punto que se está mirando
    final current = active;
    if (current != null) {
      final center = Offset(layout.px[current], layout.py[current]);
      canvas.drawLine(
        Offset(center.dx, plotTop),
        Offset(center.dx, plotBottom),
        Paint()
          ..color = ink.withValues(alpha: 0.22)
          ..strokeWidth = 1,
      );

      canvas.drawCircle(
        center,
        16,
        Paint()
          ..shader = RadialGradient(
            colors: [accent.withValues(alpha: 0.38), accent.withValues(alpha: 0)],
          ).createShader(Rect.fromCircle(center: center, radius: 16)),
      );
      // Anillo del color de la superficie para que el punto se lea aunque cruce la línea, y punto de acento
      canvas.drawCircle(center, 6.5, Paint()..color = ring);
      canvas.drawCircle(center, 4.6, Paint()..color = accent);
      canvas.drawCircle(center, 1.7, Paint()..color = ring);
    }

    // Los valores que se escriben: el más alto (el récord) y el último, cuando la línea ya está entera.
    // Si están casi encima, solo el del récord
    if (progress >= 0.999) {
      final values = points.map((p) => p.value).toList();
      final maxIndex = values.indexOf(values.reduce((a, b) => a > b ? a : b));
      final labelled = {maxIndex, count - 1};
      if (maxIndex != count - 1 && (layout.px[maxIndex] - layout.px[count - 1]).abs() < 56) labelled.remove(count - 1);

      final valueStyle = TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: ink);
      for (final index in labelled) {
        _text(canvas, formatValue(points[index].value), Offset(layout.px[index], layout.py[index] - 24), valueStyle);
      }
    }
  }

  @override
  bool shouldRepaint(_ChartPainter old) =>
      old.points != points ||
      old.active != active ||
      old.progress != progress ||
      old.accent != accent ||
      old.dimmed != dimmed ||
      old.layout.width != layout.width;
}

// Línea discontinua entre dos puntos: guiones de 4 px con 4 px de hueco
Path _dashedLine(Offset from, Offset to, {double dash = 4, double gap = 4}) {
  final path = Path();
  final distance = (to - from).distance;
  if (distance <= 0) return path;

  final direction = (to - from) / distance;
  var travelled = 0.0;
  while (travelled < distance) {
    final end = math.min(travelled + dash, distance);
    path.moveTo(from.dx + direction.dx * travelled, from.dy + direction.dy * travelled);
    path.lineTo(from.dx + direction.dx * end, from.dy + direction.dy * end);
    travelled = end + gap;
  }
  return path;
}
