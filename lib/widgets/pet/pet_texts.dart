import 'dart:math' as math;

import '../../models/progress.dart';
import '../../utils/streak_pet.dart';

// Lo que se cuenta de la mascota con los datos del resumen

String _weeks(int n) => n == 1 ? '1 semana' : '$n semanas';

// «Novato, 3 semanas seguidas»
String petStageLine(ProgressSummary summary) {
  final weeks = summary.weeklyStreak;
  final streak = switch (weeks) {
    0 => 'esperando su primera semana',
    1 => '1 semana seguida',
    _ => '$weeks semanas seguidas',
  };
  return '${petNames[petStage(weeks)]}, $streak';
}

// Qué falta para que crezca
String petNextLine(ProgressSummary summary) {
  final toGo = weeksToNextStage(summary.weeklyStreak);
  if (toGo == null) return 'Ha llegado a lo más alto.';
  final name = petNames[PetStage.values[petStage(summary.weeklyStreak).index + 1]];
  final left = math.max(0, summary.weeklyGoal - summary.weekSessions);
  if (toGo == 1 && left > 0) return 'Con ${left == 1 ? '1 entreno' : '$left entrenos'} más esta semana pasa a $name.';
  return 'Le ${toGo == 1 ? 'falta' : 'faltan'} ${_weeks(toGo)} para ser $name.';
}

// Lo que oye el lector de pantalla sobre la mascota
String petSemanticLabel(PetSpecies species, ProgressSummary summary) {
  final weeks = summary.weeklyStreak;
  final stage = petStage(weeks);
  final toGo = weeksToNextStage(weeks);
  final next = toGo == null
      ? '¡Nivel máximo alcanzado!'
      : '${toGo == 1 ? 'Te falta 1 semana' : 'Te faltan $toGo semanas'} para evolucionar a ${petNames[PetStage.values[stage.index + 1]]}';
  return '${petSpeciesNames[species]}, etapa ${petNames[stage]}. ${_weeks(weeks)} de racha. $next';
}
