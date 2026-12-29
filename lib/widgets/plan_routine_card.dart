import 'package:flutter/material.dart';

import '../models/body_muscles.dart';
import '../models/period_muscles.dart';
import '../models/workout.dart';
import 'body_figure.dart';
import 'plan_week_strip.dart';

// Duración estimada de una rutina en minutos: regla fija de 3 min por serie (1 min de serie + 2 min de descanso),
// redondeada al múltiplo de 5 más cercano (mínimo 5 min si tiene al menos una serie).
int estimatedRoutineMinutes(Workout workout) {
  final sets = workout.exercises.fold<int>(0, (sum, e) => sum + e.sets);
  if (sets <= 0) return 0;
  return ((sets * 3) / 5).round().clamp(1, 999) * 5;
}

// Músculos que trabaja la rutina, sin repetir y en orden: usa el músculo concreto del ejercicio si viene informado,
// y si no, cae al nombre de su grupo muscular.
List<String> routineMuscles(Workout workout) {
  final seen = <String>{};
  final result = <String>[];
  for (final e in workout.exercises) {
    final raw = e.exercise.muscle?.trim();
    final cat = e.exercise.category.trim().toUpperCase();
    final label = (raw != null && raw.isNotEmpty)
        ? raw
        : (cat.isNotEmpty ? (categoryNames[cat] ?? e.exercise.category) : '');
    if (label.isNotEmpty && seen.add(label)) result.add(label);
  }
  return result;
}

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
    final mins = estimatedRoutineMinutes(workout);
    // Los grupos que trabaja para pintar la figura (normalizados a mayúsculas)
    final groups = {for (final e in workout.exercises) if (e.exercise.category.trim().isNotEmpty) e.exercise.category.trim().toUpperCase()};
    final muscles = routineMuscles(workout);
    final summary = workout.exercises.isEmpty
        ? 'Sin ejercicios todavía'
        : '${workout.exercises.length} ejercicios · $sets series · ~$mins min';

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: 100,
                    child: BodyFigure(levels: muscleLevels({for (final g in groups) g: 3}), maxWidth: 48, showLabels: false),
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
                          children: [for (final m in muscles) Chip(visualDensity: VisualDensity.compact, label: Text(m, style: const TextStyle(fontSize: 12)))],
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
            ),
            const SizedBox(height: 6),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Row(children: [for (var i = 0; i < 7; i++) Expanded(child: _dayCircle(context, i))]),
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
      container: true,
      excludeSemantics: true,
      button: true,
      selected: on,
      label: weekDays[i].$2,
      onTap: () => onToggleDay(key),
      child: InkResponse(
        key: Key('${workout.name}-$key'),
        onTap: () => onToggleDay(key),
        radius: 24,
        child: SizedBox(
          height: 48,
          child: Center(
            child: Container(
              width: 36,
              height: 36,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: on ? scheme.primary : scheme.outlineVariant, width: on ? 2 : 1),
              ),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(dayLetters[i], style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: on ? scheme.primary : scheme.onSurfaceVariant)),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
