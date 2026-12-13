import 'package:flutter/material.dart';

import '../models/progress.dart';
import '../models/training.dart';
import '../theme/app_colors.dart';

// El récord de este entrenamiento frente a la última vez: la serie de más peso (a igualdad, más repeticiones)
// que supera el mejor peso de la última vez del mismo ejercicio. Es un aviso al momento: el récord de verdad
// lo calcula el servidor al guardar. Sin historial de un ejercicio no se compara y el calentamiento no cuenta.
// Si hay varios ejercicios con récord, sale el último en orden. null si no hay ninguno.
NewRecord? sessionRecord(List<ActiveExercise> exercises, Map<String, List<SessionSet>> lastTime) {
  NewRecord? result;

  for (final e in exercises) {
    final last = lastTime[e.exercise.id];
    if (last == null || last.isEmpty) continue;

    final previousBest = last.map((s) => s.weight).reduce((a, b) => a > b ? a : b);
    ActiveSet? best;
    for (final s in e.sets) {
      if (s.type == 'WARMUP' || s.weight <= previousBest) continue;
      if (best == null || s.weight > best.weight || (s.weight == best.weight && s.reps > best.reps)) best = s;
    }
    if (best != null) result = NewRecord(name: e.exercise.displayName(), reps: best.reps, weight: best.weight);
  }
  return result;
}

// El aviso "Nuevo récord · Sentadilla 80 kg × 8", con una cruz para quitarlo
class RecordBanner extends StatelessWidget {
  final NewRecord record;
  final VoidCallback onClose;

  const RecordBanner({super.key, required this.record, required this.onClose});

  // El texto del aviso. También sirve para saber si es el mismo aviso que ya se cerró
  static String textFor(NewRecord record) => 'Nuevo récord · ${record.name} ${formatWeight(record.weight)} kg × ${record.reps}';

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final text = Theme.of(context).colorScheme.onSurface;

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.only(left: 14),
      decoration: BoxDecoration(
        color: dark ? AppColors.darkSpotTint : AppColors.spot.withValues(alpha: 0.18),
        border: Border.all(color: AppColors.spot.withValues(alpha: 0.5)),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          const Icon(Icons.military_tech, color: AppColors.spot),
          const SizedBox(width: 10),
          Expanded(child: Text(textFor(record), style: TextStyle(fontWeight: FontWeight.w600, color: text))),
          IconButton(icon: const Icon(Icons.close, size: 20), tooltip: 'Cerrar aviso', onPressed: onClose),
        ],
      ),
    );
  }
}
