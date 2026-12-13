import 'package:flutter/material.dart';

import '../models/training.dart';
import '../theme/app_colors.dart';

// Cómo va el entrenamiento: "6 de 18 series" con su barra y, a la derecha, el ejercicio de ahora y los que quedan
class SessionProgressHeader extends StatelessWidget {
  final TrainingProgress progress;

  const SessionProgressHeader({super.key, required this.progress});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final muted = TextStyle(fontSize: 12, color: scheme.onSurfaceVariant);
    final current = progress.current;
    final planned = progress.plannedSets;
    final done = progress.doneSets;
    // Los que quedan después del que toca
    final left = progress.pending.length - 1;

    final String now;
    if (current == null) {
      now = '¡Todo hecho! Pulsa Finalizar para guardarlo.';
    } else if (left <= 0) {
      now = 'Ahora: ${current.exercise.displayName()} · es el último';
    } else {
      now = 'Ahora: ${current.exercise.displayName()} · ${left == 1 ? 'queda 1 ejercicio' : 'quedan $left ejercicios'}';
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text.rich(TextSpan(children: [
                TextSpan(text: '$done', style: const TextStyle(fontWeight: FontWeight.bold)),
                const TextSpan(text: ' de '),
                TextSpan(text: '$planned', style: const TextStyle(fontWeight: FontWeight.bold)),
                const TextSpan(text: ' series'),
              ])),
              const SizedBox(width: 12),
              Expanded(child: Text(now, textAlign: TextAlign.end, overflow: TextOverflow.ellipsis, style: muted)),
            ],
          ),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: planned == 0 ? 0 : (done / planned).clamp(0, 1).toDouble(),
              minHeight: 6,
              color: AppColors.spot,
              backgroundColor: scheme.surfaceContainerHighest,
            ),
          ),
        ],
      ),
    );
  }
}
