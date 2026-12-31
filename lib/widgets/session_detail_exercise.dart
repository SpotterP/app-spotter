import 'package:flutter/material.dart';

import '../models/progress.dart';
import '../theme/app_palette.dart';
import 'superset_mark.dart';
import 'chrome_card.dart';

// Los ejercicios del detalle de mi entrenamiento: una tarjeta por ejercicio con sus series.
// Cada serie lleva a la izquierda su número, o una letra si es especial: C calentamiento, F al fallo, D dropset
class SessionDetailExercises extends StatelessWidget {
  final TrainingSession session;

  const SessionDetailExercises({super.key, required this.session});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (session.exercises.isEmpty) const Text('Este entrenamiento no tiene ejercicios'),
        for (final exercise in session.exercises) _ExerciseCard(session: session, exercise: exercise),
      ],
    );
  }
}

class _ExerciseCard extends StatelessWidget {
  final TrainingSession session;
  final SessionExercise exercise;

  const _ExerciseCard({required this.session, required this.exercise});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    // Solo se marca la superserie si en este entreno hizo al menos dos de ella
    final inSuperset = exercise.supersetGroup != null &&
        session.exercises.where((e) => e.supersetGroup == exercise.supersetGroup).length > 1;
    // Las series normales se numeran seguidas; las especiales llevan letra y no gastan número
    var number = 0;

    return ChromeCard(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (inSuperset) SupersetMark(group: exercise.supersetGroup!),
            Text(exercise.displayName(), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
            if (exercise.height != null)
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.height, size: 14, color: scheme.onSurfaceVariant),
                    const SizedBox(width: 4),
                    Text('Altura de la máquina: ${formatWeight(exercise.height!)}', style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant)),
                  ],
                ),
              ),
            // Sin el peso del usuario no hay calorías, y el aviso ya sale arriba, una sola vez
            if (exercise.caloriesBurned != null)
              Text('${exercise.caloriesBurned} kcal', style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant)),
            const SizedBox(height: 8),
            for (final set in exercise.sets) _SetRow(set: set, number: set.type == 'NORMAL' ? ++number : null),
          ],
        ),
      ),
    );
  }
}

// La marca de cada tipo de serie: letra, color y la palabra que sigue a las repeticiones
({String letter, Color color, String? word}) _mark(BuildContext context, String type) {
  final scheme = Theme.of(context).colorScheme;
  return switch (type) {
    'WARMUP' => (letter: 'C', color: context.palette.accent, word: null),
    'FAILURE' => (letter: 'F', color: scheme.error, word: 'al fallo'),
    'DROPSET' => (letter: 'D', color: scheme.tertiary, word: 'dropset'),
    _ => (letter: '', color: scheme.onSurface, word: null),
  };
}

class _SetRow extends StatelessWidget {
  final SessionSet set;
  // null en las series especiales
  final int? number;

  const _SetRow({required this.set, required this.number});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final mark = _mark(context, set.type);

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: [
          SizedBox(
            width: 36,
            child: Text(number == null ? mark.letter : '$number',
                style: TextStyle(fontWeight: FontWeight.w700, color: mark.color)),
          ),
          Text.rich(TextSpan(children: [
            TextSpan(text: '${formatWeight(set.weight)} kg × ${set.reps}'),
            if (mark.word != null)
              TextSpan(text: ' ${mark.word}', style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant)),
          ])),
          // La insignia de récord, solo en las series que baten una marca
          if (set.isRecord) ...[
            const SizedBox(width: 8),
            Icon(Icons.emoji_events, size: 16, color: context.palette.accent),
            const SizedBox(width: 2),
            Text('Récord', style: TextStyle(color: context.palette.accent, fontWeight: FontWeight.bold)),
          ],
        ],
      ),
    );
  }
}
