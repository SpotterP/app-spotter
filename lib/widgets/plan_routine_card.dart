import 'package:flutter/material.dart';

import '../models/body_muscles.dart';
import '../models/period_muscles.dart';
import '../models/workout.dart';
import 'body_figure.dart';
import 'plan_week_strip.dart';

// Una rutina en Plan: su figura con los músculos que trabaja en amarillo, el nombre, lo que tiene, los botones de
// empezar y editar, y abajo los siete días con los asignados marcados. Tocar un día lo asigna o lo quita.
class PlanRoutineCard extends StatelessWidget {
  final Workout workout;
  final VoidCallback onStart;
  final VoidCallback onEdit;
  final VoidCallback onDelete;
  // Se llama con la clave del día (MONDAY…SUNDAY) al tocar su letra
  final ValueChanged<String> onToggleDay;

  const PlanRoutineCard({
    super.key,
    required this.workout,
    required this.onStart,
    required this.onEdit,
    required this.onDelete,
    required this.onToggleDay,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final sets = workout.exercises.fold<int>(0, (sum, e) => sum + e.sets);
    // Los grupos que trabaja, en el orden en que salen sus ejercicios, sin repetir
    final groups = {for (final e in workout.exercises) if (e.exercise.category.isNotEmpty) e.exercise.category};
    // La duración (~60 min) no se enseña: no hay de dónde calcularla (la rutina no guarda descansos ni tiempos)
    final summary = workout.exercises.isEmpty ? 'Sin ejercicios todavía' : '${workout.exercises.length} ejercicios · $sets series';

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 84,
                  child: BodyFigure(levels: muscleLevels({for (final g in groups) g: 2}), maxWidth: 40, showLabels: false),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(workout.name.toUpperCase(), maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800)),
                      Text(summary, style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant)),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [for (final g in groups) Chip(visualDensity: VisualDensity.compact, label: Text(categoryNames[g] ?? g, style: const TextStyle(fontSize: 12)))],
                      ),
                    ],
                  ),
                ),
                Column(
                  children: [
                    IconButton.filledTonal(
                      tooltip: 'Empezar rutina',
                      onPressed: workout.exercises.isEmpty ? null : onStart,
                      icon: const Icon(Icons.play_arrow_outlined),
                      style: IconButton.styleFrom(backgroundColor: scheme.primary.withValues(alpha: 0.16), foregroundColor: scheme.primary),
                    ),
                    // El lápiz abre un menú con Editar y Borrar
                    PopupMenuButton<String>(
                      tooltip: 'Opciones de la rutina',
                      icon: const Icon(Icons.edit_outlined, size: 20),
                      onSelected: (choice) => choice == 'edit' ? onEdit() : onDelete(),
                      itemBuilder: (_) => const [
                        PopupMenuItem(value: 'edit', child: Text('Editar')),
                        PopupMenuItem(value: 'delete', child: Text('Borrar')),
                      ],
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [for (var i = 0; i < 7; i++) _dayCircle(context, i)],
            ),
          ],
        ),
      ),
    );
  }

  // El círculo de un día: con borde y letra amarillos si la rutina está asignada a ese día
  Widget _dayCircle(BuildContext context, int i) {
    final scheme = Theme.of(context).colorScheme;
    final key = weekDays[i].$1;
    final on = workout.days.contains(key);

    return Semantics(
      button: true,
      selected: on,
      label: weekDays[i].$2,
      child: InkResponse(
        key: Key('${workout.name}-$key'),
        onTap: () => onToggleDay(key),
        radius: 22,
        child: Container(
          width: 36,
          height: 36,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: on ? scheme.primary : scheme.outlineVariant, width: on ? 2 : 1),
          ),
          child: Text(dayLetters[i], style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: on ? scheme.primary : scheme.onSurfaceVariant)),
        ),
      ),
    );
  }
}
