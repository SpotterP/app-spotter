import 'package:flutter/material.dart';

import '../../models/progress.dart';
import '../../theme/app_palette.dart';
import '../../utils/dumbbell_load.dart';
import '../session_detail_stats.dart';
import 'dumbbell_painter.dart';

// Lo que ha llenado la mancuerna: cada ejercicio con su disco, de más a menos kilos
class LiftedList extends StatelessWidget {
  final DumbbellLoad load;

  const LiftedList({super.key, required this.load});

  @override
  Widget build(BuildContext context) {
    final rows = [...load.plates, ...load.exercises.where((e) => e.kg == 0)];

    return Column(
      children: [
        for (var i = 0; i < rows.length; i++) _row(context, rows[i], last: i == rows.length - 1),
      ],
    );
  }

  Widget _row(BuildContext context, LiftedExercise exercise, {required bool last}) {
    final palette = context.palette;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final sets = exercise.sets == 1 ? '1 serie' : '${exercise.sets} series';
    final weighted = exercise.kg > 0;

    return MergeSemantics(
      child: Container(
        constraints: const BoxConstraints(minHeight: 60),
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
        decoration: BoxDecoration(border: last ? null : Border(bottom: BorderSide(color: palette.border))),
        child: Row(
          children: [
            // El disco visto de lado, atravesado por la barra
            SizedBox(
              width: 22,
              height: 48,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  Container(height: 4, decoration: BoxDecoration(color: palette.borderStrong, borderRadius: BorderRadius.circular(2))),
                  if (weighted)
                    Container(
                      width: 12,
                      height: 46 * load.plateHeight(exercise.kg),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(4),
                        gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: dark ? lightSteel : darkSteel),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(exercise.name, style: const TextStyle(fontWeight: FontWeight.w700)),
                  Text(weighted ? '$sets, hasta ${formatWeight(exercise.topWeight).replaceAll('.', ',')} kg' : sets,
                      style: TextStyle(fontSize: 14, color: palette.inkMuted)),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Text(weighted ? '${formatThousands(exercise.kg.round())} kg' : 'Sin peso', style: const TextStyle(fontWeight: FontWeight.w700)),
          ],
        ),
      ),
    );
  }
}
