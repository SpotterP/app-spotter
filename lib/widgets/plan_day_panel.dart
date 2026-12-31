import 'package:flutter/material.dart';

import '../models/body_muscles.dart';
import '../models/workout.dart';
import 'body_figure.dart';
import 'chrome_card.dart';

// El panel del día elegido en el Mes de Plan: "TOCA HOY" (o el estado del día) y la fecha, y debajo cada rutina de
// ese día con su figura y los botones para empezarla, verla o quitarla. Siempre hay un botón para asignar otra.
// Al cambiar el día (desde la tira o desde el mapa del mes) el contenido se cruza con un fundido y un
// ligero deslizamiento vertical (220 ms); con `MediaQuery.disableAnimationsOf` va directo.
class PlanDayPanel extends StatelessWidget {
  final DateTime date;
  final DateTime today;
  // Las rutinas asignadas a ese día de la semana
  final List<Workout> workouts;
  final bool trained;
  final ValueChanged<Workout> onStart;
  final ValueChanged<Workout> onView;
  final ValueChanged<Workout> onRemove;
  final VoidCallback onAssign;

  const PlanDayPanel({
    super.key,
    required this.date,
    required this.today,
    required this.workouts,
    required this.trained,
    required this.onStart,
    required this.onView,
    required this.onRemove,
    required this.onAssign,
  });

  String get _label {
    if (date.year == today.year && date.month == today.month && date.day == today.day) return workouts.isEmpty ? 'HOY' : 'TOCA HOY';
    if (trained) return 'ENTRENADO';
    return workouts.isEmpty ? 'DESCANSO' : 'TOCA';
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final reduce = MediaQuery.disableAnimationsOf(context);

    return ChromeCard(
      // El contenido del día se cruza suavemente cuando cambia la fecha elegida
      child: AnimatedSwitcher(
        duration: reduce ? Duration.zero : const Duration(milliseconds: 220),
        switchInCurve: Curves.easeOutCubic,
        switchOutCurve: Curves.easeOutCubic,
        transitionBuilder: (child, animation) => FadeTransition(
          opacity: animation,
          child: SlideTransition(
            position: Tween<Offset>(begin: const Offset(0, 0.05), end: Offset.zero).animate(animation),
            child: child,
          ),
        ),
        child: KeyedSubtree(
          key: ValueKey('${date.year}-${date.month}-${date.day}'),
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(_label, style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: scheme.primary)),
                Text('${weekDays[date.weekday - 1].$2.toUpperCase()} ${date.day}', style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800)),
                const SizedBox(height: 8),
                if (workouts.isEmpty) Text('Sin rutina este día', style: TextStyle(color: scheme.onSurfaceVariant)),
                for (final workout in workouts) _routine(context, workout),
                const SizedBox(height: 4),
                OutlinedButton.icon(onPressed: onAssign, icon: const Icon(Icons.add), label: const Text('Asignar rutina')),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _routine(BuildContext context, Workout workout) {
    final scheme = Theme.of(context).colorScheme;
    final sets = workout.exercises.fold<int>(0, (sum, e) => sum + e.sets);
    final groups = {for (final e in workout.exercises) if (e.exercise.category.isNotEmpty) e.exercise.category};
    final summary = workout.exercises.isEmpty ? 'Sin ejercicios todavía' : '${workout.exercises.length} ejercicios · $sets series';

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(width: 84, child: BodyFigure(levels: muscleLevels({for (final g in groups) g: 2}), maxWidth: 40, showLabels: false)),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // El nombre entero, aunque sea largo: baja de línea en vez de cortarse
                Text(workout.name, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
                Text(summary, style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant)),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    FilledButton.icon(onPressed: workout.exercises.isEmpty ? null : () => onStart(workout), icon: const Icon(Icons.play_arrow_outlined), label: const Text('Empezar')),
                    OutlinedButton(onPressed: () => onView(workout), child: const Text('Ver')),
                    IconButton(tooltip: 'Quitar de este día', onPressed: () => onRemove(workout), icon: const Icon(Icons.close)),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
