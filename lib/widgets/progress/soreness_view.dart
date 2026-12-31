import 'package:flutter/material.dart';

import '../../models/body_muscles.dart';
import '../../models/progress.dart';
import '../../models/soreness.dart';
import '../../theme/app_palette.dart';
import '../../utils/exercise_groups.dart';
import '../../utils/month_weeks.dart';
import '../../utils/soreness_summary.dart';
import '../body_figure.dart';
import 'body_answer.dart';

// Cuerpo > Molestias: qué grupos han dolido en el último mes, cuántas veces y lo fuerte que fue.
// Si un grupo ha dolido en los 3 últimos entrenamientos, avisa de que quizá toca descansarlo
class SorenessView extends StatelessWidget {
  final List<TrainingSession> sessions;
  final DateTime Function() now;

  const SorenessView({super.key, required this.sessions, this.now = DateTime.now});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final colors = BodyFigureColors.of(context);
    final today = now();
    final stats = sorenessLastDays(sessions, today);
    final found = {for (final s in stats) s.category: s};

    // De naranja (un poco) a rojo (mucho)
    final little = colors.levelColor(2, BodyFigureMode.recovery);
    final much = colors.levelColor(1, BodyFigureMode.recovery);
    Color tone(int level) => Color.lerp(little, much, (level - 1) / (maxSorenessLevel - 1))!;

    final sore = [...sessions.where((s) => s.soreness.isNotEmpty)]..sort((a, b) => b.startedAt.compareTo(a.startedAt));
    final figureGroups = found.keys.where(bodyGroups.contains);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        BodyHeadline(
          title: stats.isEmpty ? 'Sin molestias' : 'Vigila ${joinGroups([for (final s in stats.take(3)) groupNames[s.category] ?? sorenessGroupName(s.category)])}',
          text: stats.isEmpty
              ? 'No has anotado molestias en el último mes.'
              : 'Lo apuntaste al acabar el entreno, ${dayName(sore.first.startedAt, today).toLowerCase()}.',
        ),
        for (final category in repeatedSoreness(sessions))
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.warning_amber_rounded, color: p.danger),
                const SizedBox(width: 8),
                Expanded(
                  child: Text('${sorenessGroupName(category)} te ha dolido en tus 3 últimos entrenamientos. Quizá toca descansarlo.'),
                ),
              ],
            ),
          ),
        BodyAnswerFigure(BodyFigure(
          levels: muscleLevels({for (final c in figureGroups) c: 1}),
          tones: {
            for (final muscle in bodyMuscles.values)
              if (found[muscle.category] != null) muscle.id: tone(found[muscle.category]!.maxLevel),
          },
        )),
        BodyLegend([(little, 'Un poco'), (much, 'Mucho')]),
        const SizedBox(height: 12),
        for (final category in {...bodyGroups, ...found.keys})
          BodyRow(
            label: groupNames[category] ?? sorenessGroupName(category),
            fill: (found[category]?.maxLevel ?? 0) / maxSorenessLevel,
            color: found[category] == null ? p.border : tone(found[category]!.maxLevel),
            value: found[category] == null ? 'Nada' : '${found[category]!.maxLevel} de $maxSorenessLevel',
            detail: found[category] == null
                ? null
                : (found[category]!.sessions == 1 ? 'En 1 entrenamiento' : 'En ${found[category]!.sessions} entrenamientos'),
          ),
      ],
    );
  }
}
