import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/progress.dart';
import '../providers/auth_provider.dart';
import '../services/http_client.dart';
import '../services/progress_service.dart';
import '../theme/app_colors.dart';
import '../theme/app_palette.dart';
import '../utils/weekly_bars.dart';
import 'chrome_card.dart';

// En el Perfil: las horas de esta semana y una gráfica de barras con una barra por semana, como la de Hevy.
// Se cambia entre duración, volumen y repeticiones, y entre los últimos 3 meses, el último año o todo.
// Al tocar una barra se ve la fecha de esa semana y su valor exacto (GET /users/me/progress/summary).
// Se vuelve a pedir sola cuando cambia reload (el Perfil lo cambia al volver a él).
// Las barras son prismas isométricos en 3D (frente, tapa iluminada y lateral en sombra) dentro de una
// caja de objetivo punteada, con la barra elegida encendida en el amarillo de Spotter.
class WeeklyBarsCard extends StatefulWidget {
  final int reload;
  // Cómo se pide el resumen. Por defecto, a la API con la sesión del usuario; los tests ponen la suya
  final Future<ProgressSummary> Function()? loader;

  const WeeklyBarsCard({super.key, this.reload = 0, this.loader});

  @override
  State<WeeklyBarsCard> createState() => _WeeklyBarsCardState();
}

class _WeeklyBarsCardState extends State<WeeklyBarsCard> {
  List<WeekVolume>? _weeks;
  String? _error;
  WeekMetric _metric = WeekMetric.duration;
  WeekPeriod _period = WeekPeriod.threeMonths;
  // La barra tocada; sin tocar ninguna se enseña la de esta semana
  int? _selected;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(WeeklyBarsCard old) {
    super.didUpdateWidget(old);
    if (old.reload != widget.reload) _load();
  }

  Future<void> _load() async {
    // Con un loader de prueba no hace falta sesion
    final loader = widget.loader ?? () => ProgressService.summary(context.read<AuthProvider>());

    try {
      final summary = await loader();
      if (!mounted) return;
      setState(() {
        _weeks = summary.weeks;
        _error = null;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      // Si ya había datos se dejan; el error solo sustituye a la tarjeta cuando no hay nada que enseñar
      setState(() => _error = e.message);
    }
  }

  String _format(double value) => switch (_metric) {
        WeekMetric.duration => formatMinutes(value),
        WeekMetric.volume => '${formatWeight(value)} kg',
        WeekMetric.repetitions => value.round().toString(),
      };

  String _thisWeekLabel() => _metric == WeekMetric.repetitions ? 'repeticiones esta semana' : 'esta semana';

  // El nombre del dato elegido, el mismo que el botón del selector
  String _metricLabel() => switch (_metric) {
        WeekMetric.duration => 'Duración',
        WeekMetric.volume => 'Volumen',
        WeekMetric.repetitions => 'Reps',
      };

  void _select(int index) {
    if (_selected == index) return;
    setState(() => _selected = index);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final weeks = _weeks;

    Widget content;
    if (weeks == null && _error != null) {
      content = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(_error!, style: TextStyle(color: scheme.error)),
          const SizedBox(height: 8),
          OutlinedButton(onPressed: _load, child: const Text('Reintentar')),
        ],
      );
    } else if (weeks == null) {
      content = const Center(child: Padding(padding: EdgeInsets.all(16), child: CircularProgressIndicator()));
    } else if (weeks.isEmpty) {
      content = Text('Todavía no has entrenado. Haz tu primer entreno y aquí verás tus semanas.', style: TextStyle(color: scheme.onSurfaceVariant));
    } else {
      content = _chart(weeks);
    }

    return ChromeCard(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: SizedBox(
          width: double.infinity,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Tus semanas', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
              const SizedBox(height: 8),
              content,
            ],
          ),
        ),
      ),
    );
  }

  Widget _chart(List<WeekVolume> allWeeks) {
    final scheme = Theme.of(context).colorScheme;
    final palette = context.palette;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final accent = palette.accent;
    final topAccent = Color.lerp(accent, Colors.white, 0.35)!;
    final sideAccent = Color.lerp(accent, Colors.black, 0.18)!;

    final shown = weeksOf(allWeeks, _period);
    final values = [for (final week in shown) weekValue(week, _metric)];
    final current = (_selected != null && _selected! < shown.length) ? _selected! : shown.length - 1;
    final max = values.reduce((a, b) => a > b ? a : b);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Total de esta semana, con la cifra en tabular para que no baile al cambiar de dato
        AnimatedSwitcher(
          duration: reduceMotion ? Duration.zero : const Duration(milliseconds: 280),
          transitionBuilder: _slideFadeTransition,
          layoutBuilder: _leftSwitcherLayout,
          child: Text.rich(
            key: ValueKey('kpi-${_metric.name}-${values.last}'),
            TextSpan(children: [
              TextSpan(
                text: _format(values.last),
                style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold, fontFeatures: [FontFeature.tabularFigures()]),
              ),
              TextSpan(text: ' ${_thisWeekLabel()}', style: TextStyle(color: scheme.onSurfaceVariant)),
            ]),
          ),
        ),
        const SizedBox(height: 12),
        SegmentedButton<WeekMetric>(
          segments: const [
            ButtonSegment(value: WeekMetric.duration, label: Text('Duración')),
            ButtonSegment(value: WeekMetric.volume, label: Text('Volumen')),
            ButtonSegment(value: WeekMetric.repetitions, label: Text('Reps')),
          ],
          selected: {_metric},
          onSelectionChanged: (selection) => setState(() {
            _metric = selection.first;
            _selected = null;
          }),
        ),
        const SizedBox(height: 12),
        // La semana elegida (o esta semana), con entrada deslizante al tocar otra barra
        AnimatedSwitcher(
          duration: reduceMotion ? Duration.zero : const Duration(milliseconds: 260),
          switchInCurve: Curves.easeOutCubic,
          switchOutCurve: Curves.easeInCubic,
          transitionBuilder: _slideFadeTransition,
          layoutBuilder: _leftSwitcherLayout,
          child: Text.rich(
            key: ValueKey('semana-${_metric.name}-${_period.name}-${shown.length}-$current-${values[current]}'),
            TextSpan(children: [
              TextSpan(text: 'Semana del ${formatDate(shown[current].weekStart)}: '),
              TextSpan(
                text: _format(values[current]),
                style: const TextStyle(fontWeight: FontWeight.bold, fontFeatures: [FontFeature.tabularFigures()]),
              ),
            ]),
          ),
        ),
        const SizedBox(height: 8),
        SizedBox(
          height: 180,
          child: WeeklyBars3DChart(
            values: values,
            target: max,
            selectedIndex: current,
            onSelect: _select,
            semanticsLabel: 'Una barra por cada semana',
            accent: accent,
            topAccent: topAccent,
            sideAccent: sideAccent,
            mutedInk: palette.ink,
            wireframe: dark ? const Color(0x2EFFFFFF) : const Color(0x2E12110D),
            baseline: scheme.outlineVariant,
            dark: dark,
          ),
        ),
        const SizedBox(height: 10),
        _legend(values: values, max: max, current: current, scheme: scheme, accent: accent),
        const SizedBox(height: 12),
        SegmentedButton<WeekPeriod>(
          segments: const [
            ButtonSegment(value: WeekPeriod.threeMonths, label: Text('3 meses')),
            ButtonSegment(value: WeekPeriod.year, label: Text('Año')),
            ButtonSegment(value: WeekPeriod.all, label: Text('Todo')),
          ],
          selected: {_period},
          onSelectionChanged: (selection) => setState(() {
            _period = selection.first;
            _selected = null;
          }),
        ),
      ],
    );
  }

  // Pie de la gráfica: el objetivo (la altura de la caja punteada), el dato elegido y su porcentaje del objetivo
  Widget _legend({
    required List<double> values,
    required double max,
    required int current,
    required ColorScheme scheme,
    required Color accent,
  }) {
    final numericStyle = TextStyle(
      fontSize: 12,
      color: scheme.onSurfaceVariant,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    final percent = max <= 0 ? 0 : ((values[current] / max) * 100).round();

    return Row(
      children: [
        Expanded(
          child: Wrap(
            spacing: 14,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _DashedRingDot(size: 12, color: scheme.onSurfaceVariant),
                  const SizedBox(width: 6),
                  Text('Objetivo ${_format(max)}', style: numericStyle),
                ],
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(shape: BoxShape.circle, color: accent),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    '${_metricLabel()} ${_format(values[current])}',
                    style: numericStyle.copyWith(color: scheme.onSurface, fontWeight: FontWeight.w600),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(
            color: scheme.surfaceContainerHigh,
            borderRadius: BorderRadius.circular(999),
          ),
          child: Text(
            '$percent%',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: scheme.onSurface,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ),
      ],
    );
  }
}

// Cara superior iluminada y cara lateral en sombra de la barra destacada (la tercera dimensión del prisma).
const Color _spotTopFace = Color(0xFFFFE680);
const Color _spotSideFace = Color(0xFFD9A400);

const Duration _barsGrowDuration = Duration(milliseconds: 520);
const Duration _barsSelectDuration = Duration(milliseconds: 320);

Widget _slideFadeTransition(Widget child, Animation<double> animation) {
  return FadeTransition(
    opacity: animation,
    child: SlideTransition(
      position: Tween<Offset>(begin: const Offset(0, 0.35), end: Offset.zero).animate(animation),
      child: child,
    ),
  );
}

Widget _leftSwitcherLayout(Widget? current, List<Widget> previous) {
  return Stack(
    alignment: Alignment.centerLeft,
    children: [...previous, if (current != null) current],
  );
}

// Gráfica de barras en 3D isométrico: cada semana es un prisma (frente, tapa y lateral) dentro de una
// caja de objetivo punteada. Las barras crecen con un muelle al montar o al cambiar de dato o periodo,
// la barra elegida se enciende en el acento de Spotter y se puede elegir tocando o pasando el ratón.
class WeeklyBars3DChart extends StatefulWidget {
  final List<double> values;
  final double target;
  final int selectedIndex;
  final ValueChanged<int>? onSelect;
  final String semanticsLabel;
  final double height;
  final Color accent;
  final Color topAccent;
  final Color sideAccent;
  final Color mutedInk;
  final Color wireframe;
  final Color baseline;
  final bool dark;

  const WeeklyBars3DChart({
    super.key,
    required this.values,
    required this.target,
    required this.selectedIndex,
    required this.semanticsLabel,
    this.onSelect,
    this.height = 180,
    this.accent = AppColors.spot,
    this.topAccent = _spotTopFace,
    this.sideAccent = _spotSideFace,
    this.mutedInk = AppColors.darkInk,
    this.wireframe = const Color(0x2EFFFFFF),
    this.baseline = AppColors.darkBorder,
    this.dark = true,
  });

  @override
  State<WeeklyBars3DChart> createState() => _WeeklyBars3DChartState();
}

class _WeeklyBars3DChartState extends State<WeeklyBars3DChart> with TickerProviderStateMixin {
  late final AnimationController _growController;
  late final AnimationController _selectController;
  late final CurvedAnimation _growCurve;
  late final CurvedAnimation _selectCurve;
  bool _reduceMotion = false;
  bool _started = false;

  @override
  void initState() {
    super.initState();
    _growController = AnimationController(vsync: this, duration: _barsGrowDuration, value: 0);
    _selectController = AnimationController(vsync: this, duration: _barsSelectDuration, value: 1);
    _growCurve = CurvedAnimation(parent: _growController, curve: Curves.easeOutBack);
    _selectCurve = CurvedAnimation(parent: _selectController, curve: Curves.easeOutBack);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduceMotion = MediaQuery.disableAnimationsOf(context);
    _growController.duration = _reduceMotion ? Duration.zero : _barsGrowDuration;
    _selectController.duration = _reduceMotion ? Duration.zero : _barsSelectDuration;
    if (_reduceMotion) {
      _growController.value = 1;
      _selectController.value = 1;
    } else if (!_started) {
      _started = true;
      _growController.forward(from: 0);
    }
  }

  @override
  void didUpdateWidget(WeeklyBars3DChart oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_sameValues(oldWidget.values, widget.values) || oldWidget.target != widget.target) {
      if (_reduceMotion) {
        _growController.value = 1;
      } else {
        _growController.forward(from: 0);
      }
    }
    if (oldWidget.selectedIndex != widget.selectedIndex) {
      if (_reduceMotion) {
        _selectController.value = 1;
      } else {
        _selectController.forward(from: 0);
      }
    }
  }

  static bool _sameValues(List<double> a, List<double> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  @override
  void dispose() {
    _growCurve.dispose();
    _selectCurve.dispose();
    _growController.dispose();
    _selectController.dispose();
    super.dispose();
  }

  void _selectAt(double dx, double width) {
    final count = widget.values.length;
    if (count == 0 || width <= 0) return;
    final slot = width / count;
    final index = (dx / slot).floor().clamp(0, count - 1);
    widget.onSelect?.call(index);
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      label: widget.semanticsLabel,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final width = constraints.hasBoundedWidth ? constraints.maxWidth : 320.0;
          final height = widget.height;
          return GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapDown: (details) => _selectAt(details.localPosition.dx, width),
            child: MouseRegion(
              onHover: (event) => _selectAt(event.localPosition.dx, width),
              child: SizedBox(
                width: width,
                height: height,
                child: AnimatedBuilder(
                  animation: Listenable.merge([_growCurve, _selectCurve]),
                  builder: (context, _) => CustomPaint(
                    size: Size(width, height),
                    painter: WeeklyBars3DPainter(
                      values: widget.values,
                      target: widget.target,
                      selectedIndex: widget.selectedIndex,
                      progress: _growCurve.value,
                      selectionScale: 0.94 + 0.06 * _selectCurve.value,
                      accent: widget.accent,
                      topAccent: widget.topAccent,
                      sideAccent: widget.sideAccent,
                      mutedInk: widget.mutedInk,
                      wireframe: widget.wireframe,
                      baseline: widget.baseline,
                      dark: widget.dark,
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

// Pinta las barras: cajas de objetivo punteadas, prismas apagados para el resto de semanas y
// la barra elegida encendida en el acento con un resplandor suave.
class WeeklyBars3DPainter extends CustomPainter {
  final List<double> values;
  final double target;
  final int selectedIndex;
  // 0..1 (con el rebote del muelle): cuánto han crecido las barras
  final double progress;
  // Rebote de la barra elegida al cambiar de selección (0.94 -> 1)
  final double selectionScale;
  final Color accent;
  final Color topAccent;
  final Color sideAccent;
  final Color mutedInk;
  final Color wireframe;
  final Color baseline;
  final bool dark;

  const WeeklyBars3DPainter({
    required this.values,
    required this.target,
    required this.selectedIndex,
    required this.progress,
    this.selectionScale = 1,
    this.accent = AppColors.spot,
    this.topAccent = _spotTopFace,
    this.sideAccent = _spotSideFace,
    this.mutedInk = AppColors.darkInk,
    this.wireframe = const Color(0x2EFFFFFF),
    this.baseline = AppColors.darkBorder,
    this.dark = true,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final count = values.length;
    if (count == 0 || size.width <= 0 || size.height <= 0) return;

    const sidePad = 6.0;
    final baseY = size.height - 3.0;
    final plotWidth = size.width - sidePad * 2;
    if (plotWidth <= 0) return;

    final slotWidth = plotWidth / count;
    final barWidth = (slotWidth * 0.5).clamp(2.0, 22.0);
    final depth = barWidth * 0.42;
    final dx = depth;
    final dy = depth * 0.58;
    final maxBarHeight = math.max(10.0, baseY - dy - 12.0);
    final safeTarget = target > 0 ? target : 1.0;
    final selected = (selectedIndex >= 0 && selectedIndex < count) ? selectedIndex : null;

    // Línea base de la gráfica
    canvas.drawLine(
      Offset(sidePad, baseY),
      Offset(size.width - sidePad, baseY),
      Paint()
        ..color = baseline
        ..strokeWidth = 1,
    );

    _BarGeometry geometryFor(int index) {
      final centerX = sidePad + slotWidth * (index + 0.5) - dx / 2;
      return _BarGeometry(
        left: centerX - barWidth / 2,
        right: centerX + barWidth / 2,
        baseY: baseY,
        dx: dx,
        dy: dy,
      );
    }

    double heightFor(int index) {
      final ratio = (values[index] / safeTarget).clamp(0.0, 1.0);
      return maxBarHeight * ratio * progress;
    }

    // 1. Cajas de objetivo punteadas: una por semana, todas hasta la altura del objetivo
    final wirePaint = Paint()
      ..color = wireframe
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..strokeCap = StrokeCap.round;
    final wireSource = geometryFor(0).wireframe(maxBarHeight);
    final wirePath = Path();
    for (var i = 0; i < count; i++) {
      wirePath.addPath(wireSource, Offset(slotWidth * i, 0));
    }
    canvas.drawPath(_dashedCopy(wirePath), wirePaint);

    // 2. Prismas apagados del resto de semanas (delante van las más bajas y encima la elegida)
    final mutedFront = mutedInk.withValues(alpha: dark ? 0.15 : 0.12);
    final mutedTop = mutedInk.withValues(alpha: dark ? 0.26 : 0.20);
    final mutedSide = mutedInk.withValues(alpha: dark ? 0.09 : 0.07);
    for (var i = 0; i < count; i++) {
      if (i == selected) continue;
      _paintBar(canvas, geometryFor(i), heightFor(i), mutedFront, mutedTop, mutedSide);
    }

    // 3. La barra elegida: resplandor suave y prisma encendido en el amarillo de Spotter
    if (selected != null) {
      final geometry = geometryFor(selected);
      final height = heightFor(selected) * selectionScale;
      if (height > 0.5) {
        final glow = Paint()
          ..color = accent.withValues(alpha: dark ? 0.34 : 0.24)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 9);
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTRB(geometry.left, baseY - height, geometry.right, baseY),
            const Radius.circular(4),
          ),
          glow,
        );
        _paintBar(canvas, geometry, height, accent, topAccent, sideAccent);
      }
    }
  }

  // Un prisma de tres caras: lateral en sombra, tapa iluminada y frente
  void _paintBar(Canvas canvas, _BarGeometry geometry, double height, Color front, Color top, Color side) {
    if (height <= 0.5) return;
    canvas.drawPath(geometry.sideFace(height), Paint()..color = side);
    canvas.drawPath(geometry.topFace(height), Paint()..color = top);
    canvas.drawPath(geometry.frontFace(height), Paint()..color = front);
  }

  @override
  bool shouldRepaint(WeeklyBars3DPainter oldDelegate) {
    return oldDelegate.values != values ||
        oldDelegate.target != target ||
        oldDelegate.selectedIndex != selectedIndex ||
        oldDelegate.progress != progress ||
        oldDelegate.selectionScale != selectionScale ||
        oldDelegate.accent != accent ||
        oldDelegate.topAccent != topAccent ||
        oldDelegate.sideAccent != sideAccent ||
        oldDelegate.mutedInk != mutedInk ||
        oldDelegate.wireframe != wireframe ||
        oldDelegate.baseline != baseline ||
        oldDelegate.dark != dark;
  }
}

// Geometría de un prisma isométrico: el frente es un rectángulo y la profundidad se escora
// en diagonal (dx, -dy) hacia arriba y a la derecha.
class _BarGeometry {
  final double left;
  final double right;
  final double baseY;
  final double dx;
  final double dy;

  const _BarGeometry({
    required this.left,
    required this.right,
    required this.baseY,
    required this.dx,
    required this.dy,
  });

  Path frontFace(double height) => Path()..addRect(Rect.fromLTRB(left, baseY - height, right, baseY));

  Path topFace(double height) {
    final top = baseY - height;
    return Path()
      ..moveTo(left, top)
      ..lineTo(right, top)
      ..lineTo(right + dx, top - dy)
      ..lineTo(left + dx, top - dy)
      ..close();
  }

  Path sideFace(double height) {
    final top = baseY - height;
    return Path()
      ..moveTo(right, baseY)
      ..lineTo(right, top)
      ..lineTo(right + dx, top - dy)
      ..lineTo(right + dx, baseY - dy)
      ..close();
  }

  Path wireframe(double height) {
    final top = baseY - height;
    return Path()
      ..moveTo(left, baseY)
      ..lineTo(left, top)
      ..lineTo(left + dx, top - dy)
      ..lineTo(right + dx, top - dy)
      ..lineTo(right + dx, baseY - dy)
      ..lineTo(right, baseY)
      ..lineTo(right, top)
      ..lineTo(right + dx, top - dy);
  }
}

// Trazo discontinuo a partir de un camino, con guiones cortos como en la caja de objetivo
Path _dashedCopy(Path source, {double dash = 2.4, double gap = 2.4}) {
  final dashed = Path();
  for (final metric in source.computeMetrics()) {
    var distance = 0.0;
    while (distance < metric.length) {
      final end = math.min(distance + dash, metric.length);
      dashed.addPath(metric.extractPath(distance, end), Offset.zero);
      distance = end + gap;
    }
  }
  return dashed;
}

// Punto con anillo discontinuo de la leyenda (el objetivo)
class _DashedRingDot extends StatelessWidget {
  final double size;
  final Color color;

  const _DashedRingDot({required this.size, required this.color});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(painter: _DashedRingPainter(color: color)),
    );
  }
}

class _DashedRingPainter extends CustomPainter {
  final Color color;

  const _DashedRingPainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final radius = size.shortestSide / 2 - 1;
    if (radius <= 0) return;
    final path = Path()..addOval(Rect.fromCircle(center: size.center(Offset.zero), radius: radius));
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4;
    canvas.drawPath(_dashedCopy(path, dash: 2.2, gap: 1.8), paint);
  }

  @override
  bool shouldRepaint(_DashedRingPainter oldDelegate) => oldDelegate.color != color;
}
