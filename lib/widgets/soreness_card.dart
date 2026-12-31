import 'package:flutter/material.dart';

import '../models/progress.dart';
import '../models/soreness.dart';
import '../utils/soreness_summary.dart';
import 'chrome_card.dart';

// En Progreso: qué grupos han dolido en el último mes, cuántas veces y lo fuerte que fue.
// Si un grupo ha dolido en los 3 últimos entrenamientos, avisa de que quizá toca descansarlo.
// Sin molestias anotadas enseña un mensaje en vez de una lista vacía.
class SorenessCard extends StatelessWidget {
  final List<TrainingSession> sessions;
  // El día de hoy. Los tests ponen el suyo; por defecto es el de verdad
  final DateTime? now;

  const SorenessCard({super.key, required this.sessions, this.now});

  @override
  Widget build(BuildContext context) {
    final stats = sorenessLastDays(sessions, now ?? DateTime.now());
    final repeated = repeatedSoreness(sessions);

    return ChromeCard(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Molestias del último mes', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            if (stats.isEmpty) const Text('No has anotado molestias en el último mes'),
            for (final stat in stats)
              ListTile(
                contentPadding: EdgeInsets.zero,
                dense: true,
                title: Text(sorenessGroupName(stat.category)),
                subtitle: Text('${stat.sessions == 1 ? '1 entrenamiento' : '${stat.sessions} entrenamientos'} · hasta ${stat.maxLevel} de $maxSorenessLevel'),
              ),
            for (final category in repeated) ...[
              const SizedBox(height: 8),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.warning_amber_rounded, color: Theme.of(context).colorScheme.error),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text('${sorenessGroupName(category)} te ha dolido en tus 3 últimos entrenamientos. Quizá toca descansarlo.'),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}
