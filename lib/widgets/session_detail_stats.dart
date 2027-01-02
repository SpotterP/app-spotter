import 'package:flutter/material.dart';

import '../models/progress.dart';
import '../models/workout.dart';
import '../utils/dumbbell_load.dart';
import '../utils/session_stats.dart';
import 'finish/dumbbell_painter.dart';
import 'kit/kit.dart';

// Un número con puntos de miles y coma decimal, como se lee en español: 5120 -> "5.120", 62.5 -> "62,5"
String formatThousands(num value) {
  final parts = formatWeight(value).split('.');
  final whole = parts.first.replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => '.');
  return parts.length > 1 ? '$whole,${parts[1]}' : whole;
}

const _months = ['enero', 'febrero', 'marzo', 'abril', 'mayo', 'junio', 'julio', 'agosto', 'septiembre', 'octubre', 'noviembre', 'diciembre'];

// El día y lo que duró: "Miércoles 9 de diciembre, 52 minutos". Sin la duración si no se conoce
String sessionDateLine(TrainingSession session) {
  final start = session.startedAt;
  final minutes = sessionMinutes(session);
  final day = '${weekDays[start.weekday - 1].$2} ${start.day} de ${_months[start.month - 1]}';
  return minutes == null ? day : '$day, $minutes minutos';
}

// Las series hechas: las de calentamiento no cuentan, igual que no suman al volumen
int sessionSetCount(TrainingSession session) => session.exercises
    .fold<int>(0, (sum, exercise) => sum + exercise.sets.where((set) => set.type != 'WARMUP').length);

// Lo levantado en el detalle: la mancuerna de ese día y debajo los kilos y las series.
// Sin kilos (solo tiempo o peso del cuerpo) no hay mancuerna
class SessionDetailStats extends StatelessWidget {
  final TrainingSession session;

  const SessionDetailStats({super.key, required this.session});

  @override
  Widget build(BuildContext context) {
    final load = DumbbellLoad.fromSession(session);
    final volume = sessionVolume(session);
    final sets = sessionSetCount(session);
    final setsText = sets == 1 ? '1 serie' : '$sets series';
    final big = displayStyle(context, size: 27);

    return Column(
      children: [
        if (load.plates.isNotEmpty) ...[
          LoadedDumbbell(heights: [for (final plate in load.plates) load.plateHeight(plate.kg)]),
          const SizedBox(height: 8),
        ],
        Text.rich(
          TextSpan(children: [
            TextSpan(text: volume > 0 ? formatThousands(volume) : '$sets', style: big),
            TextSpan(text: volume > 0 ? ' kg en $setsText' : (sets == 1 ? ' serie sin peso' : ' series sin peso')),
          ]),
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 17),
        ),
      ],
    );
  }
}
