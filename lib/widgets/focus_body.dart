import 'package:flutter/material.dart';

import '../models/training.dart';
import '../theme/app_colors.dart';
import 'current_exercise_card.dart';

// Un punto de la fila de series: relleno si esa serie ya está hecha, hueco si está pendiente.
class SetDot extends StatelessWidget {
  final bool done;

  const SetDot({super.key, required this.done});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Container(
      width: 14,
      height: 14,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: done ? AppColors.spot : Colors.transparent,
        border: Border.all(color: done ? AppColors.spot : scheme.outline),
      ),
    );
  }
}

// La pantalla de enfoque del entrenamiento: solo lo que toca ahora (el ejercicio y su tabla de series),
// los puntos de series hechas y pendientes, y cuál viene después. La lista completa y los ajustes siguen
// a un toque, sin perder nada de lo apuntado. El descanso lo pinta la pantalla que lo usa, fuera de aquí.
class FocusBody extends StatelessWidget {
  final TrainingProgress progress;
  // Lo que necesita la tabla de series de un ejercicio (lo de la última vez y qué hacer al apuntar)
  final ExerciseTableData Function(ActiveExercise exercise) dataFor;
  final VoidCallback onShowAll;
  final VoidCallback onFinish;

  const FocusBody({super.key, required this.progress, required this.dataFor, required this.onShowAll, required this.onFinish});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final current = progress.current;

    // Sin series pendientes: no queda nada que apuntar y se puede cerrar el entrenamiento
    if (current == null) {
      return Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text('No quedan series pendientes', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
              const SizedBox(height: 8),
              Text('Has hecho ${progress.doneSets} series en ${progress.doneExercises} ejercicios.', style: TextStyle(color: scheme.onSurfaceVariant)),
              const SizedBox(height: 16),
              FilledButton(onPressed: onFinish, child: const Text('Finalizar')),
              const SizedBox(height: 8),
              TextButton(onPressed: onShowAll, child: const Text('Ver rutina completa')),
            ],
          ),
        ),
      );
    }

    final pending = progress.pending;
    final next = pending.length > 1 ? pending[1] : null;
    final total = current.targetSets;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Las series del ejercicio que toca: hechas y pendientes, de un vistazo
        Row(
          children: [
            for (var i = 0; i < total; i++) Padding(padding: const EdgeInsets.only(right: 6), child: SetDot(done: i < current.sets.length)),
            const SizedBox(width: 4),
            Text('${current.sets.length} de $total series', style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant)),
          ],
        ),
        const SizedBox(height: 12),
        // La clave por ejercicio es lo que hace que la tabla arranque limpia al cambiar de ejercicio:
        // sin ella Flutter reutiliza la tabla anterior y se queda con sus filas y sus pesos
        CurrentExerciseCard(key: ValueKey('focus-${current.exercise.id}'), exercise: current, data: dataFor(current)),
        const SizedBox(height: 4),
        Text(next == null ? 'Es el último ejercicio' : 'Siguiente: ${next.exercise.displayName()}', style: TextStyle(color: scheme.onSurfaceVariant)),
        const SizedBox(height: 8),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(onPressed: onShowAll, icon: const Icon(Icons.view_list_outlined), label: const Text('Ver rutina completa')),
        ),
      ],
    );
  }
}
