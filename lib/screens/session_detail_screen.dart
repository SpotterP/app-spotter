import 'package:flutter/material.dart';
import 'package:flutter_rating_bar/flutter_rating_bar.dart';

import '../models/progress.dart';
import '../models/soreness.dart';
import '../theme/app_colors.dart';
import '../utils/session_stats.dart';
import '../widgets/session_exercises.dart';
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
          SessionExercises(session: session),
        ],
      ),
    );
  }
}
