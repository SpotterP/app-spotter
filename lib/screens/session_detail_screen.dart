import 'package:flutter/material.dart';
import 'package:flutter_rating_bar/flutter_rating_bar.dart';

import '../models/progress.dart';
import '../theme/app_colors.dart';

// Detalle de un entrenamiento: sus ejercicios con las series que se hicieron.
// Recibe el entrenamiento ya cargado, porque la lista de la API ya trae los ejercicios y las series.
class SessionDetailScreen extends StatelessWidget {
  final TrainingSession session;
  final String routineName;

  const SessionDetailScreen({super.key, required this.session, required this.routineName});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(routineName)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(formatDate(session.startedAt), style: const TextStyle(fontSize: 16)),
          // Las estrellas y la nota, solo si el entrenamiento las tiene (los antiguos no)
          if (session.rating != null) ...[
            const SizedBox(height: 8),
            RatingBarIndicator(
              rating: session.rating!.toDouble(),
              itemCount: 5,
              itemSize: 24,
              itemBuilder: (_, __) => const Icon(Icons.star, color: AppColors.spot),
            ),
          ],
          if (session.note != null) ...[
            const SizedBox(height: 8),
            Text(session.note!),
          ],
          const SizedBox(height: 8),
          // Las calorías son aproximadas. Sin el peso del usuario no se pueden calcular, y se le avisa
          if (session.caloriesBurned != null)
            Text('${session.caloriesBurned} kcal (aproximadas)', style: const TextStyle(fontWeight: FontWeight.bold))
          else
            const Text('Pon tu peso en el perfil para ver las calorías de tus entrenos'),
          const SizedBox(height: 16),
          if (session.exercises.isEmpty) const Text('Este entrenamiento no tiene ejercicios'),
          for (final exercise in session.exercises)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(exercise.name, style: const TextStyle(fontWeight: FontWeight.bold)),
                    // Sin el peso del usuario no hay calorías, y el aviso ya sale arriba, una sola vez
                    if (exercise.caloriesBurned != null) Text('${exercise.caloriesBurned} kcal'),
                    const SizedBox(height: 8),
                    // Una línea por serie: "Serie 1: 10 repeticiones con 60 kg"
                    for (var i = 0; i < exercise.sets.length; i++)
                      Text('Serie ${i + 1}: ${exercise.sets[i].reps} repeticiones con ${formatWeight(exercise.sets[i].weight)} kg'),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}
