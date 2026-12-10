import 'package:flutter/material.dart';

import '../models/workout.dart';

// La inicial de cada día de la semana, de lunes a domingo (la X es el miércoles)
const dayLetters = ['L', 'M', 'X', 'J', 'V', 'S', 'D'];

// La fecha en el formato de la API (AAAA-MM-DD)
String dayKey(DateTime d) => '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

// La tira de la semana de Plan: siete fichas con la letra, el número del día y la rutina que toca (o "Descanso").
// Los días hechos llevan fondo amarillo tenue y un check; hoy, borde y texto amarillos.
class PlanWeekStrip extends StatelessWidget {
  // El lunes de la semana que se enseña
  final DateTime monday;
  final List<Workout> workouts;
  // Los días entrenados, como AAAA-MM-DD
  final Set<String> trainedDays;
  final DateTime today;

  const PlanWeekStrip({super.key, required this.monday, required this.workouts, required this.trainedDays, required this.today});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        for (var i = 0; i < 7; i++) ...[
          if (i > 0) const SizedBox(width: 5),
          Expanded(child: _chip(context, i)),
        ],
      ],
    );
  }

  Widget _chip(BuildContext context, int i) {
    final scheme = Theme.of(context).colorScheme;
    final date = DateTime(monday.year, monday.month, monday.day + i);
    final key = weekDays[i].$1;
    final names = [for (final w in workouts) if (w.days.contains(key)) w.name];
    final done = trainedDays.contains(dayKey(date));
    final isToday = dayKey(date) == dayKey(today);
    final muted = scheme.onSurfaceVariant;
    final accent = isToday ? scheme.primary : muted;
    // Con varias rutinas el mismo día se enseña la primera y cuántas más hay
    final label = names.isEmpty ? 'Descanso' : (names.length == 1 ? names.first : '${names.first} +${names.length - 1}');

    return Container(
      key: Key('strip-$key'),
      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 2),
      decoration: BoxDecoration(
        color: done ? scheme.primary.withValues(alpha: 0.14) : scheme.surfaceContainerHighest.withValues(alpha: 0.4),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: isToday ? scheme.primary : scheme.outlineVariant, width: isToday ? 2 : 1),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(dayLetters[i], style: TextStyle(fontSize: 11, color: accent)),
          Text('${date.day}', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: isToday ? scheme.primary : null)),
          const SizedBox(height: 2),
          Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center, style: TextStyle(fontSize: 9, color: names.isEmpty ? muted : accent)),
          // Sitio fijo para el check, así las fichas miden lo mismo con o sin él
          SizedBox(height: 14, child: done ? Icon(Icons.check, size: 12, color: scheme.primary) : null),
        ],
      ),
    );
  }
}
