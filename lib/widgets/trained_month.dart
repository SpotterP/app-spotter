import 'dart:ui' show PathMetric;

import 'package:flutter/material.dart';

import '../models/workout.dart';
import 'chrome_card.dart';
import 'plan_week_strip.dart';
import '../theme/app_palette.dart';

const _monthNames = [
  'Enero', 'Febrero', 'Marzo', 'Abril', 'Mayo', 'Junio',
  'Julio', 'Agosto', 'Septiembre', 'Octubre', 'Noviembre', 'Diciembre',
];

// El mes en formato de la API: AAAA-MM
String monthKey(DateTime month) => '${month.year}-${month.month.toString().padLeft(2, '0')}';

// La abreviatura de la rutina que toca ese día (TOR, ESP, PIE…): las tres primeras letras de su nombre
String routineAbbreviation(String name) {
  final clean = name.trim().toUpperCase();
  return clean.length <= 3 ? clean : clean.substring(0, 3);
}

// Días del mes ya pasados sin entreno (en meses futuros devuelve 0)
int restDaysInMonth(DateTime month, Set<String> trainedDays, DateTime? today) {
  final daysInMonth = DateTime(month.year, month.month + 1, 0).day;
  final int elapsed;
  if (today == null) {
    elapsed = daysInMonth;
  } else if (month.year > today.year || (month.year == today.year && month.month > today.month)) {
    elapsed = 0;
  } else if (month.year == today.year && month.month == today.month) {
    elapsed = today.day;
  } else {
    elapsed = daysInMonth;
  }

  var rest = 0;
  for (var d = 1; d <= elapsed; d++) {
    if (!trainedDays.contains(dayKey(DateTime(month.year, month.month, d)))) rest++;
  }
  return rest;
}

// Un mes del calendario de Plan: flechas, mes y año, las tres cifras (Entrenos, Racha, Descanso) y la rejilla L–D.
// Cada día es una celda redondeada del mapa de calor: cinco intensidades que van del fondo tenue del tema
// al amarillo Spotter luminoso — planificado (tinte cálido suave y borde discontinuo), entrenado (amarillo
// tenue con halo), entrenado y planificado (más fuerte) y hoy (el #FFD012 brillante con anillo de luz).
// Al montar o cambiar de mes la rejilla entra en una onda diagonal y el cambio de mes se desliza suave.
// Los días entrenados vienen como AAAA-MM-DD. Si hay un error, se enseña el mensaje en vez de un calendario sin marcas.
class TrainedMonth extends StatelessWidget {
  final DateTime month;
  final Set<String> trainedDays;
  // Las rutinas, para saber qué días están planificados y poner su abreviatura
  final List<Workout> workouts;
  final DateTime? today;
  // Racha semanal del resumen de progreso
  final int weeklyStreak;
  // true: versión compacta (sin las 3 cifras de cabecera), pensada para Progreso
  final bool compact;
  // El día elegido (AAAA-MM-DD), que se marca con un borde amarillo
  final String? selected;
  final ValueChanged<DateTime>? onSelect;
  final String? error;
  final VoidCallback onPrevious;
  final VoidCallback onNext;

  const TrainedMonth({
    super.key,
    required this.month,
    required this.trainedDays,
    required this.onPrevious,
    required this.onNext,
    this.workouts = const [],
    this.today,
    this.weeklyStreak = 0,
    this.compact = false,
    this.selected,
    this.onSelect,
    this.error,
  });

  // Las rutinas asignadas al día de la semana de esa fecha
  List<Workout> _ofDay(DateTime date) => [for (final w in workouts) if (w.days.contains(weekDays[date.weekday - 1].$1)) w];

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final daysInMonth = DateTime(month.year, month.month + 1, 0).day;
    // La semana empieza en lunes: weekday va de 1 (lunes) a 7 (domingo)
    final blanks = DateTime(month.year, month.month, 1).weekday - 1;
    final rows = ((blanks + daysInMonth) / 7).ceil();

    // Entrenos del mes sobre los días que tocaban o se entrenaron (planificados y entrenados, sin contar dos veces)
    final counted = <String>{
      for (final d in trainedDays) if (d.startsWith(monthKey(month))) d,
      for (var n = 1; n <= daysInMonth; n++)
        if (_ofDay(DateTime(month.year, month.month, n)).isNotEmpty) dayKey(DateTime(month.year, month.month, n)),
    };
    final done = trainedDays.where((d) => d.startsWith(monthKey(month))).length;

    return ChromeCard(
      child: Padding(
        padding: EdgeInsets.all(compact ? 12 : 16),
        child: Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: compact ? 360 : 440),
            child: Column(
              children: [
                Row(
                  children: [
                    IconButton.filledTonal(icon: const Icon(Icons.chevron_left), tooltip: 'Mes anterior', onPressed: onPrevious),
                    Expanded(
                      child: Semantics(
                        header: true,
                        child: Column(
                          children: [
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                _monthNames[month.month - 1].toUpperCase(),
                                maxLines: 1,
                                style: TextStyle(fontSize: compact ? 20 : 28, fontWeight: FontWeight.w800),
                              ),
                            ),
                            Text('${month.year}', style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant)),
                          ],
                        ),
                      ),
                    ),
                    IconButton.filledTonal(icon: const Icon(Icons.chevron_right), tooltip: 'Mes siguiente', onPressed: onNext),
                  ],
                ),
                if (error != null)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    child: Text(error!, style: TextStyle(color: scheme.error)),
                  )
                else ...[
                  if (!compact) ...[
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: _statBox(
                            context,
                            label: 'ENTRENOS',
                            value: '$done',
                            suffix: ' / ${counted.length}',
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _statBox(
                            context,
                            label: 'RACHA',
                            value: '$weeklyStreak',
                            suffix: ' sem',
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _statBox(
                            context,
                            label: 'DESCANSO',
                            value: '${restDaysInMonth(month, trainedDays, today)}',
                            suffix: restDaysInMonth(month, trainedDays, today) == 1 ? ' día' : ' días',
                          ),
                        ),
                      ],
                    ),
                  ],
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      for (final letter in dayLetters)
                        Expanded(child: Center(child: FittedBox(fit: BoxFit.scaleDown, child: Text(letter, style: TextStyle(fontSize: 11, color: scheme.onSurfaceVariant))))),
                    ],
                  ),
                  const SizedBox(height: 4),
                  // Los días en filas de siete; los huecos del principio y del final son días de los meses de al lado
                  _MonthSwitcher(
                    month: month,
                    child: _MonthGrid(
                      month: month,
                      blanks: blanks,
                      rows: rows,
                      cellBuilder: _cell,
                    ),
                  ),
                  const SizedBox(height: 8),
                  _legend(context),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _statBox(BuildContext context, {required String label, required String value, required String suffix}) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(borderRadius: BorderRadius.circular(14), border: Border.all(color: scheme.outlineVariant)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(label, maxLines: 1, style: TextStyle(fontSize: 10, color: scheme.onSurfaceVariant)),
          ),
          const SizedBox(height: 2),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text.rich(TextSpan(children: [
              TextSpan(text: value, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
              TextSpan(text: suffix, style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant)),
            ])),
          ),
        ],
      ),
    );
  }

  Widget _cell(BuildContext context, DateTime date) {
    final scheme = Theme.of(context).colorScheme;
    final accent = context.palette.accent;
    final inMonth = date.month == month.month;

    if (!inMonth) {
      return AspectRatio(
        aspectRatio: 1,
        child: Center(child: FittedBox(fit: BoxFit.scaleDown, child: Text('${date.day}', style: TextStyle(color: scheme.onSurfaceVariant.withValues(alpha: 0.5))))),
      );
    }

    final key = dayKey(date);
    final trained = trainedDays.contains(key);
    final isToday = today != null && key == dayKey(today!);
    final ofDay = _ofDay(date);
    final planned = ofDay.isNotEmpty && !trained && !isToday;
    final isSelected = key == selected;

    // Las cinco intensidades del mapa de calor, del fondo tenue del tema al amarillo Spotter brillante
    final Color fill;
    final List<BoxShadow> glow;
    if (isToday) {
      // Hoy: el acento entero con su anillo de luz alrededor
      fill = accent;
      glow = [
        BoxShadow(color: accent.withValues(alpha: 0.55), blurRadius: 12, spreadRadius: 0.5),
      ];
    } else if (trained && ofDay.isNotEmpty) {
      fill = accent.withValues(alpha: 0.24);
      glow = [BoxShadow(color: accent.withValues(alpha: 0.30), blurRadius: 8)];
    } else if (trained) {
      fill = accent.withValues(alpha: 0.14);
      glow = [BoxShadow(color: accent.withValues(alpha: 0.18), blurRadius: 6)];
    } else if (planned) {
      fill = accent.withValues(alpha: 0.07);
      glow = const [];
    } else {
      fill = scheme.surfaceContainerHighest.withValues(alpha: 0.4);
      glow = const [];
    }

    // En la celda brillante va tinta oscura; sobre los tintes, el primario del tema (amarillo en oscuro,
    // dorado oscuro en claro) se lee bien en los dos
    final textColor = isToday ? context.palette.onAccent : (trained ? scheme.primary : null);
    final states = [if (isToday) 'hoy', if (trained) 'entrenado', if (ofDay.isNotEmpty && !trained) 'planificado'];

    return Semantics(
      excludeSemantics: true,
      button: onSelect != null,
      onTap: onSelect == null ? null : () => onSelect!(date),
      selected: isSelected,
      label: states.isEmpty ? 'Día ${date.day}' : 'Día ${date.day}, ${states.join(', ')}',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onSelect == null ? null : () => onSelect!(date),
        child: AnimatedScale(
          scale: isSelected ? 1.06 : 1.0,
          duration: MediaQuery.disableAnimationsOf(context) ? Duration.zero : const Duration(milliseconds: 180),
          curve: Curves.easeOutCubic,
          child: AspectRatio(
            aspectRatio: 1,
            child: _CellBox(
              cellKey: Key('month-$key'),
              duration: MediaQuery.disableAnimationsOf(context) ? Duration.zero : const Duration(milliseconds: 180),
              curve: Curves.easeOutCubic,
              decoration: BoxDecoration(
                color: fill,
                borderRadius: BorderRadius.circular(8),
                boxShadow: glow,
                border: isSelected ? Border.all(color: scheme.primary, width: 2) : null,
              ),
              child: CustomPaint(
                key: planned ? Key('planned-$key') : null,
                painter: planned ? _DashedBorder(scheme.onSurfaceVariant) : null,
                child: Center(
                  // Con el texto grande, el contenido se encoge para caber en la ficha
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text('${date.day}', style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: textColor)),
                        if (ofDay.isNotEmpty) Text(routineAbbreviation(ofDay.first.name), maxLines: 1, style: TextStyle(fontSize: 8, fontWeight: FontWeight.bold, color: textColor ?? scheme.onSurfaceVariant)),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _legend(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final accent = context.palette.accent;

    Widget item(String label, Widget mark) => Row(
          mainAxisSize: MainAxisSize.min,
          children: [mark, const SizedBox(width: 6), Flexible(child: Text(label, style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant)))],
        );

    Widget box({Color? fill, Color? border}) => Container(
          width: 12,
          height: 12,
          decoration: BoxDecoration(color: fill, borderRadius: BorderRadius.circular(3), border: Border.all(color: border ?? Colors.transparent)),
        );

    return Wrap(
      alignment: WrapAlignment.center,
      spacing: 16,
      runSpacing: 4,
      children: [
        item('Entrenado', box(fill: accent.withValues(alpha: 0.14), border: accent)),
        item('Planificado', box(border: scheme.onSurfaceVariant)),
        item('Hoy', box(fill: scheme.primary)),
      ],
    );
  }
}

// Un borde discontinuo redondeado (Flutter no trae uno hecho)
class _DashedBorder extends CustomPainter {
  final Color color;

  _DashedBorder(this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;
    final path = Path()..addRRect(RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(8)));

    for (final PathMetric metric in path.computeMetrics()) {
      for (var d = 0.0; d < metric.length; d += 6) {
        canvas.drawPath(metric.extractPath(d, d + 3), paint);
      }
    }
  }

  @override
  bool shouldRepaint(_DashedBorder old) => old.color != color;
}

// La celda del día: un Container con su decoración animada suavemente (180 ms) cuando cambia el
// relleno, el halo o el borde de selección. Va como Container de verdad (no AnimatedContainer) para
// que las pruebas sigan leyendo su decoración con tester.widget<Container>.
class _CellBox extends ImplicitlyAnimatedWidget {
  const _CellBox({
    required this.decoration,
    required this.cellKey,
    required super.duration,
    super.curve,
    required this.child,
  });

  final BoxDecoration decoration;
  final Key cellKey;
  final Widget child;

  @override
  ImplicitlyAnimatedWidgetState<_CellBox> createState() => _CellBoxState();
}

class _CellBoxState extends AnimatedWidgetBaseState<_CellBox> {
  DecorationTween? _decoration;

  @override
  void forEachTween(TweenVisitor<dynamic> visitor) {
    _decoration = visitor(
      _decoration,
      widget.decoration,
      (dynamic value) => DecorationTween(begin: value as Decoration),
    ) as DecorationTween?;
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      key: widget.cellKey,
      margin: const EdgeInsets.all(2),
      decoration: _decoration?.evaluate(animation),
      child: widget.child,
    );
  }
}

// La rejilla de días. Al montar (y al cambiar de mes, porque la parrilla nueva se crea desde cero)
// las cellas entran en una onda diagonal rápida: cada una se retrasa (fila + columna) * 14 ms y
// durante 260 ms sube de opacidad y escala con Curves.easeOutCubic, así el calendario brilla al
// aparecer. Con «desactivar animaciones» del sistema se pinta estática, sin onda.
class _MonthGrid extends StatefulWidget {
  final DateTime month;
  final int blanks;
  final int rows;
  final Widget Function(BuildContext context, DateTime date) cellBuilder;

  const _MonthGrid({required this.month, required this.blanks, required this.rows, required this.cellBuilder});

  @override
  State<_MonthGrid> createState() => _MonthGridState();
}

class _MonthGridState extends State<_MonthGrid> with SingleTickerProviderStateMixin {
  static const _staggerMs = 14; // retraso por cada paso de la diagonal (fila + columna)
  static const _cellMs = 260; // duración de la escala + opacidad de cada cella
  late final AnimationController _controller;
  bool _waveStarted = false;

  Duration get _waveDuration => Duration(milliseconds: _staggerMs * (widget.rows - 1 + 6) + _cellMs);

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: _waveDuration);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // La onda arranca una sola vez, al montar; si el sistema pide desactivar animaciones, se omite
    if (!_waveStarted) {
      _waveStarted = true;
      if (!MediaQuery.disableAnimationsOf(context)) _controller.forward();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Widget _wave(Widget cell, int row, int col) {
    if (MediaQuery.disableAnimationsOf(context)) return cell;
    final delayMs = _staggerMs * (row + col);
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, inner) {
        final progress = (_controller.value * _waveDuration.inMilliseconds - delayMs) / _cellMs;
        final t = Curves.easeOutCubic.transform(progress.clamp(0.0, 1.0).toDouble());
        return Opacity(
          opacity: t,
          child: Transform.scale(scale: 0.82 + 0.18 * t, child: inner),
        );
      },
      child: cell,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        for (var r = 0; r < widget.rows; r++)
          Row(
            children: [
              for (var c = 0; c < 7; c++)
                Expanded(
                  child: _wave(
                    widget.cellBuilder(context, DateTime(widget.month.year, widget.month.month, r * 7 + c - widget.blanks + 1)),
                    r,
                    c,
                  ),
                ),
            ],
          ),
      ],
    );
  }
}

// Al cambiar de mes, la parrilla que sale se desvanece y la que entra se desliza suave en la dirección
// de la navegación. Con «desactivar animaciones» el cambio de mes es inmediato.
class _MonthSwitcher extends StatefulWidget {
  final DateTime month;
  final Widget child;

  const _MonthSwitcher({required this.month, required this.child});

  @override
  State<_MonthSwitcher> createState() => _MonthSwitcherState();
}

class _MonthSwitcherState extends State<_MonthSwitcher> {
  // true si se navega hacia meses posteriores (la nueva parrilla entra por la derecha)
  bool _forward = true;

  @override
  void didUpdateWidget(_MonthSwitcher old) {
    super.didUpdateWidget(old);
    final oldIndex = old.month.year * 12 + old.month.month;
    final newIndex = widget.month.year * 12 + widget.month.month;
    if (newIndex != oldIndex) _forward = newIndex > oldIndex;
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedSwitcher(
      duration: MediaQuery.disableAnimationsOf(context) ? Duration.zero : const Duration(milliseconds: 280),
      switchInCurve: Curves.easeOutCubic,
      switchOutCurve: Curves.easeInCubic,
      transitionBuilder: (child, animation) {
        final slide = Tween<Offset>(begin: Offset(_forward ? 0.10 : -0.10, 0), end: Offset.zero).animate(animation);
        return FadeTransition(
          opacity: animation,
          child: SlideTransition(position: slide, child: child),
        );
      },
      child: KeyedSubtree(
        key: ValueKey('${widget.month.year}-${widget.month.month}'),
        child: widget.child,
      ),
    );
  }
}
