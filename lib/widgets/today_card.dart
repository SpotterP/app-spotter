import 'package:flutter/material.dart';

import '../models/workout.dart';

// La tarjeta "Hoy toca" de Entrenar: la rutina asignada a hoy con sus tres primeros ejercicios y un único botón
// amarillo para empezarla. Sin rutina hoy lo dice y el botón empieza un entrenamiento vacío.
class TodayCard extends StatelessWidget {
  // La rutina de hoy, o null si hoy no toca ninguna
  final Workout? workout;
  // Se llama con la rutina de hoy, o con null para un entrenamiento vacío
  final ValueChanged<Workout?> onStart;

  const TodayCard({super.key, required this.workout, required this.onStart});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final w = workout;

    return Card(
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20), side: BorderSide(color: scheme.outlineVariant)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: w == null ? _rest(context) : _routine(context, w),
      ),
    );
  }

  Widget _chip(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(color: scheme.primary.withValues(alpha: 0.16), borderRadius: BorderRadius.circular(8)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.today, size: 14, color: scheme.primary),
          const SizedBox(width: 6),
          Text('Hoy toca', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: scheme.primary)),
        ],
      ),
    );
  }

  Widget _routine(BuildContext context, Workout w) {
    final scheme = Theme.of(context).colorScheme;
    final series = w.exercises.fold<int>(0, (sum, e) => sum + e.sets);
    final more = w.exercises.length - 3;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            _chip(context),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                '${w.exercises.length} ${w.exercises.length == 1 ? 'ejercicio' : 'ejercicios'} · $series series',
                textAlign: TextAlign.end,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Text(w.name.toUpperCase(), style: Theme.of(context).textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.bold)),
        const SizedBox(height: 8),
        for (final e in w.exercises.take(3))
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(
              children: [
                Expanded(child: Text(e.exercise.displayName(), maxLines: 1, overflow: TextOverflow.ellipsis)),
                Text('${e.sets} × ${e.reps}', style: TextStyle(color: scheme.onSurfaceVariant)),
              ],
            ),
          ),
        if (more > 0) Padding(padding: const EdgeInsets.only(top: 4), child: Text('y $more ${more == 1 ? 'ejercicio' : 'ejercicios'} más', style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant))),
        const SizedBox(height: 16),
        SizedBox(
          width: double.infinity,
          child: FilledButton.icon(onPressed: () => onStart(w), icon: const Icon(Icons.play_arrow_outlined), label: Text('Empezar ${w.name}')),
        ),
        // El entrenamiento vacío sigue a mano, pero sin competir con el botón amarillo
        Center(child: TextButton(onPressed: () => onStart(null), child: const Text('Empezar entrenamiento vacío'))),
      ],
    );
  }

  Widget _rest(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _chip(context),
        const SizedBox(height: 12),
        Text('Hoy no toca ninguna rutina', style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold)),
        const SizedBox(height: 4),
        Text('Descansa, o apunta un entrenamiento libre.', style: TextStyle(color: scheme.onSurfaceVariant)),
        const SizedBox(height: 16),
        SizedBox(
          width: double.infinity,
          child: FilledButton.icon(onPressed: () => onStart(null), icon: const Icon(Icons.add), label: const Text('Empezar entrenamiento vacío')),
        ),
      ],
    );
  }
}
