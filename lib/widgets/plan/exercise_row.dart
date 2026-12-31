import 'package:flutter/material.dart';

import '../../models/workout.dart';
import '../../theme/app_palette.dart';
import '../finish/muscle_thumb.dart';
import '../kit/kit.dart';
import 'routine_thumb.dart';

// Un ejercicio de la rutina: su figura, el nombre y "4 × 10". En una superserie, una barrita lo une
// con el siguiente
class RoutineExerciseRow extends StatelessWidget {
  final WorkoutExercise row;
  // Unido al de abajo, o al de arriba
  final bool linked;
  final bool linkedAbove;
  final VoidCallback onTap;

  const RoutineExerciseRow({super.key, required this.row, required this.linked, this.linkedAbove = false, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final detail = '${row.sets} × ${row.reps}${row.supersetGroup == null ? '' : ', superserie'}';
    final figure = Workout(id: '', name: '', days: const [], exercises: [row]);

    return Stack(
      // La mitad de arriba asoma sobre la línea que separa las filas
      clipBehavior: Clip.none,
      children: [
        KitRow(
          // La miniatura resalta el músculo concreto del ejercicio (no todo su grupo)
          leading: MuscleThumb(category: row.exercise.category, muscle: row.exercise.muscle, fallback: RoutineThumb(workout: figure)),
          title: row.exercise.displayName(),
          subtitle: detail,
          trailing: const Icon(Icons.chevron_right),
          onTap: onTap,
        ),
        // La otra mitad de la barrita, encima de la figura
        if (linkedAbove)
          Positioned(left: 29, top: -3, width: 4, height: 15, child: DecoratedBox(decoration: BoxDecoration(color: p.ink, borderRadius: BorderRadius.circular(2)))),
        if (linked)
          Positioned(
            key: Key('superset-${row.exercise.id}'),
            left: 29,
            bottom: 0,
            width: 4,
            height: 12,
            child: DecoratedBox(decoration: BoxDecoration(color: p.ink, borderRadius: BorderRadius.circular(2))),
          ),
      ],
    );
  }
}
