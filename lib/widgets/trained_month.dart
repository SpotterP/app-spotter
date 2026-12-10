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

// Un mes del calendario de Plan: flechas, mes y año, cuántos entrenos van, y la rejilla L–D con fichas cuadradas.
// Cada día es uno de estos estados: entrenado (fondo amarillo tenue y texto amarillo), planificado (borde discontinuo,
// porque su día de la semana tiene rutina), hoy (relleno amarillo) o sin nada. Los días de otros meses salen en gris.
// Los días entrenados vienen como AAAA-MM-DD. Si hay un error, se enseña el mensaje en vez de un calendario sin marcas.
class TrainedMonth extends StatelessWidget {
  final DateTime month;
  final Set<String> trainedDays;
  // Las rutinas, para saber qué días están planificados y poner su abreviatura
  final List<Workout> workouts;
  final DateTime? today;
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
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            Row(
              children: [
                IconButton.filledTonal(icon: const Icon(Icons.chevron_left), tooltip: 'Mes anterior', onPressed: onPrevious),
                Expanded(
                  child: Column(
                    children: [
                      Text(_monthNames[month.month - 1].toUpperCase(), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 30, fontWeight: FontWeight.w800)),
                      Text('${month.year}', style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant)),
                    ],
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
              const SizedBox(height: 12),
              // Solo la cifra que da la API: entrenos hechos sobre los previstos. La racha y el descanso no se
              // pueden sacar de lo que devuelve (solo trae los días del mes que se ve), así que se omiten
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(borderRadius: BorderRadius.circular(14), border: Border.all(color: scheme.outlineVariant)),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('ENTRENOS', style: TextStyle(fontSize: 11, color: scheme.onSurfaceVariant)),
                    Text.rich(TextSpan(children: [
                      TextSpan(text: '$done', style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800)),
                      TextSpan(text: ' / ${counted.length}', style: TextStyle(fontSize: 13, color: scheme.onSurfaceVariant)),
                    ])),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  for (final letter in dayLetters) Expanded(child: Center(child: Text(letter, style: TextStyle(fontSize: 11, color: scheme.onSurfaceVariant)))),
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
    );
  }

  Widget _cell(BuildContext context, DateTime date) {
    final scheme = Theme.of(context).colorScheme;
    final inMonth = date.month == month.month;

    if (!inMonth) {
      return AspectRatio(aspectRatio: 1, child: Center(child: Text('${date.day}', style: TextStyle(color: scheme.onSurfaceVariant.withValues(alpha: 0.5)))));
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
      button: true,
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
    );
  }

  Widget _legend(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    Widget item(String label, Widget mark) => Row(
          mainAxisSize: MainAxisSize.min,
          children: [mark, const SizedBox(width: 6), Text(label, style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant))],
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
