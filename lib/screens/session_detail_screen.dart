import 'package:flutter/material.dart';
import 'package:flutter_rating_bar/flutter_rating_bar.dart';

import '../models/progress.dart';
import '../models/soreness.dart';
import '../models/training.dart';
import '../theme/app_colors.dart';
import '../utils/session_stats.dart';
import '../widgets/superset_mark.dart';
import '../widgets/session_photos.dart';

// Detalle de un entrenamiento: sus ejercicios con las series que se hicieron.
// Recibe el entrenamiento ya cargado, porque la lista de la API ya trae los ejercicios y las series.
class SessionDetailScreen extends StatelessWidget {
  final TrainingSession session;
  final String routineName;
  // Los entrenamientos ya cargados, para comparar con la última vez de la misma rutina
  final List<TrainingSession> allSessions;

  const SessionDetailScreen(
      {super.key,
      required this.session,
      required this.routineName,
      this.allSessions = const []});

  @override
  Widget build(BuildContext context) {
    final minutes = sessionMinutes(session);
    final comparison = comparisonText(session, allSessions);

    return Scaffold(
      appBar: AppBar(title: Text(routineName)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            '${formatDate(session.startedAt)} ${formatTime(session.startedAt)}${minutes == null ? '' : ' · $minutes min'}',
            style: const TextStyle(fontSize: 16),
          ),
          const SizedBox(height: 8),
          Text('Total levantado: ${formatWeight(sessionVolume(session))} kg',
              style: const TextStyle(fontWeight: FontWeight.bold)),
          if (comparison != null) Text(comparison),
          // Las estrellas y la nota, solo si el entrenamiento las tiene (los antiguos no)
          if (session.rating != null) ...[
            const SizedBox(height: 8),
            RatingBarIndicator(
              rating: session.rating!.toDouble(),
              itemCount: 5,
              itemSize: 24,
              itemBuilder: (_, __) =>
                  const Icon(Icons.star, color: AppColors.spot),
            ),
          ],
          if (session.note != null) ...[
            const SizedBox(height: 8),
            Text(session.note!),
          ],
          // Las molestias que anotó al terminar, solo si el entrenamiento las tiene (los antiguos no)
          if (session.soreness.isNotEmpty) ...[
            const SizedBox(height: 8),
            const Text('Molestias', style: TextStyle(fontWeight: FontWeight.bold)),
            for (final item in sortedSoreness(session.soreness)) Text('${sorenessGroupName(item.category)} ${item.level} de 5'),
          ],
          const SizedBox(height: 8),
          // Las calorías son aproximadas. Sin el peso del usuario no se pueden calcular, y se le avisa
          if (session.caloriesBurned != null)
            Text('${session.caloriesBurned} kcal (aproximadas)',
                style: const TextStyle(fontWeight: FontWeight.bold))
          else
            const Text(
                'Pon tu peso en el perfil para ver las calorías de tus entrenos'),
          const SizedBox(height: 16),
          // Las fotos del entrenamiento
          SessionPhotos(sessionId: session.id),
          const SizedBox(height: 16),
          if (session.exercises.isEmpty)
            const Text('Este entrenamiento no tiene ejercicios'),
          for (final exercise in session.exercises)
            Card(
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
                    if (exercise.sets.isNotEmpty) _setsTable(exercise.sets),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  // Una fila por serie, y la mejor serie en negrita y con una estrella
  Widget _setsTable(List<SessionSet> sets) {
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
                  const Row(mainAxisSize: MainAxisSize.min, children: [
                    Icon(Icons.emoji_events, size: 16, color: AppColors.spot),
                    SizedBox(width: 2),
                    Text('Récord', style: TextStyle(color: AppColors.spot, fontWeight: FontWeight.bold)),
                  ]),
              ],
            ),
          ]),
      ],
    );
  }
}
