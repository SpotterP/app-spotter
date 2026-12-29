import 'dart:ui' show PathMetric;

import 'package:flutter/material.dart';

import '../models/workout.dart';
import 'plan_week_strip.dart';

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
// Cada día es uno de estos estados: entrenado (fondo amarillo tenue y texto amarillo), planificado (borde discontinuo,
// porque su día de la semana tiene rutina), hoy (relleno amarillo) o sin nada. Los días de otros meses salen en gris.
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

    return Card(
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
                  for (var r = 0; r < rows; r++)
                    Row(
                      children: [
                        for (var c = 0; c < 7; c++) Expanded(child: _cell(context, DateTime(month.year, month.month, r * 7 + c - blanks + 1))),
                      ],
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
    final textColor = isToday ? scheme.onPrimary : (trained ? scheme.primary : null);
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
        child: AspectRatio(
          aspectRatio: 1,
          child: Container(
            key: Key('month-$key'),
            margin: const EdgeInsets.all(2),
            decoration: BoxDecoration(
              color: isToday ? scheme.primary : (trained ? scheme.primary.withValues(alpha: 0.14) : scheme.surfaceContainerHighest.withValues(alpha: 0.4)),
              borderRadius: BorderRadius.circular(10),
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
    );
  }

  Widget _legend(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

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
        item('Entrenado', box(fill: scheme.primary.withValues(alpha: 0.14), border: scheme.primary)),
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
    final path = Path()..addRRect(RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(10)));

    for (final PathMetric metric in path.computeMetrics()) {
      for (var d = 0.0; d < metric.length; d += 6) {
        canvas.drawPath(metric.extractPath(d, d + 3), paint);
      }
    }
  }

  @override
  bool shouldRepaint(_DashedBorder old) => old.color != color;
}
