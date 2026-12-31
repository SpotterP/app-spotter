import 'package:flutter/material.dart';

import '../models/progress.dart';
import '../models/training.dart';
import '../theme/app_palette.dart';
import '../utils/session_stats.dart';
import 'superset_mark.dart';
import 'chrome_card.dart';

// Los ejercicios de un entrenamiento con sus series. Lo usan mi detalle y el de una amiga
class SessionExercises extends StatelessWidget {
  final TrainingSession session;

  const SessionExercises({super.key, required this.session});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (session.exercises.isEmpty)
          const Text('Este entrenamiento no tiene ejercicios'),
        for (final exercise in session.exercises)
          ChromeCard(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Solo se marca si en este entreno hizo al menos dos de la superserie
                  if (exercise.supersetGroup != null && session.exercises.where((e) => e.supersetGroup == exercise.supersetGroup).length > 1)
                    SupersetMark(group: exercise.supersetGroup!),
                  Text(exercise.displayName(),
                      style: const TextStyle(fontWeight: FontWeight.bold)),
                  // Sin el peso del usuario no hay calorías, y el aviso ya sale arriba, una sola vez
                  if (exercise.caloriesBurned != null)
                    Text('${exercise.caloriesBurned} kcal'),
                  const SizedBox(height: 8),
                  // Las series en una tabla, con la mejor marcada
                  if (exercise.sets.isNotEmpty) _setsTable(context, exercise.sets),
                ],
              ),
            ),
          ),
      ],
    );
  }

  // Una fila por serie, y la mejor serie en negrita y con una estrella
  Widget _setsTable(BuildContext context, List<SessionSet> sets) {
    final best = bestSetIndex(sets);

    return Table(
      columnWidths: const {0: FixedColumnWidth(56)},
      children: [
        const TableRow(
            children: [Text('Serie'), Text('Repeticiones'), Text('Peso')]),
        for (var i = 0; i < sets.length; i++)
          TableRow(children: [
            Text('${i + 1}',
                style: i == best
                    ? const TextStyle(fontWeight: FontWeight.bold)
                    : null),
            Text('${sets[i].reps}',
                style: i == best
                    ? const TextStyle(fontWeight: FontWeight.bold)
                    : null),
            Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 6,
              children: [
                Text(
                  '${formatWeight(sets[i].weight)} kg${i == best ? ' ★ Mejor serie' : ''}',
                  style: i == best
                      ? const TextStyle(fontWeight: FontWeight.bold)
                      : sets[i].type == 'WARMUP'
                          ? const TextStyle(fontStyle: FontStyle.italic)
                          : null,
                ),
                // La etiqueta del tipo: la serie normal no lleva
                if (sets[i].type != 'NORMAL' && setTypes.containsKey(sets[i].type))
                  Text(setTypes[sets[i].type]!, style: const TextStyle(fontWeight: FontWeight.bold)),
                // La insignia de récord, solo en las series que baten una marca
                if (sets[i].isRecord)
                  Row(mainAxisSize: MainAxisSize.min, children: [
                    Icon(Icons.emoji_events, size: 16, color: context.palette.accent),
                    const SizedBox(width: 2),
                    Text('Récord', style: TextStyle(color: context.palette.accent, fontWeight: FontWeight.bold)),
                  ]),
              ],
            ),
          ]),
      ],
    );
  }
}
