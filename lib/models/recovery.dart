import 'period_muscles.dart';

// Recuperación muscular: cuánto le falta a cada grupo para estar recuperado, según el tiempo que ha
// pasado desde la última vez que se entrenó (lastDate de GET /users/me/progress/muscles, últimos 7 días).
// Las ventanas son una regla orientativa de entrenamiento, no ciencia exacta: los grupos grandes
// necesitan de 48 a 72 h (se usa 72 h) y los pequeños de 24 a 48 h (se usa 48 h).

// El estado de un grupo: cargado (rojo), casi recuperado (naranja), recuperado (verde) o sin datos (gris)
enum RecoveryState { loaded, almost, recovered, noData }

// Horas que necesita cada grupo para recuperarse. El cardio no sale: no se pinta en la figura
const recoveryHours = {
  'CHEST': 72,
  'BACK': 72,
  'LEGS': 72,
  'SHOULDERS': 48,
  'ARMS': 48,
  'CORE': 48,
};

// Cuántos días hacia atrás se mira. Lo que se entrenó antes cuenta como sin datos
const recoveryDays = 7;

// El periodo que se pide a la API: los últimos 7 días, hasta un minuto después de ahora
PeriodRange recoveryRange(DateTime now) => PeriodRange(now.subtract(const Duration(days: recoveryDays)), now.add(const Duration(minutes: 1)));

// Horas (con decimales) desde la última vez que se entrenó
double _hoursSince(DateTime lastDate, DateTime now) => now.difference(lastDate).inMinutes / 60;

// El estado de un grupo según cuándo se entrenó por última vez.
// f = horas desde entonces / ventana del grupo: menos de 0,5 cargado, de 0,5 a 1 casi recuperado y desde 1 recuperado.
RecoveryState recoveryState(String category, DateTime? lastDate, DateTime now) {
  final window = recoveryHours[category];
  if (window == null || lastDate == null) return RecoveryState.noData;

  final hours = _hoursSince(lastDate, now);
  if (hours > recoveryDays * 24) return RecoveryState.noData;

  final f = hours / window;
  if (f < 0.5) return RecoveryState.loaded;
  if (f < 1) return RecoveryState.almost;
  return RecoveryState.recovered;
}

// Horas que le faltan a un grupo para estar recuperado, redondeando hacia arriba (nunca "0 h" si aún no lo está).
// 0 si ya está recuperado o no hay datos
int hoursToRecover(String category, DateTime? lastDate, DateTime now) {
  final window = recoveryHours[category];
  if (window == null || lastDate == null) return 0;

  final left = window - _hoursSince(lastDate, now);
  return left <= 0 ? 0 : left.ceil();
}

// La recuperación de un grupo de la figura: su estado, la última vez y lo que le falta
class GroupRecovery {
  final String category;
  final RecoveryState state;
  final DateTime? lastDate;
  final int hoursLeft;

  GroupRecovery({required this.category, required this.state, required this.lastDate, required this.hoursLeft});
}

// La recuperación de los seis grupos de la figura (sin el cardio), a partir de lo que devuelve la API.
// Los grupos que no salen en la respuesta no se han entrenado en los últimos 7 días: sin datos
List<GroupRecovery> groupsRecovery(PeriodMuscles? muscles, DateTime now) {
  return [for (final category in recoveryHours.keys) _groupRecovery(category, muscles?.group(category)?.lastDate, now)];
}

GroupRecovery _groupRecovery(String category, DateTime? lastDate, DateTime now) {
  final state = recoveryState(category, lastDate, now);
  final known = state != RecoveryState.noData;

  return GroupRecovery(
    category: category,
    state: state,
    lastDate: known ? lastDate : null,
    hoursLeft: known ? hoursToRecover(category, lastDate, now) : 0,
  );
}

// Los textos de cada estado, para la leyenda
const recoveryLabels = {
  RecoveryState.loaded: 'Cargado: hoy descansa',
  RecoveryState.almost: 'Casi recuperado: ve suave',
  RecoveryState.recovered: 'Recuperado: toca entrenarlo',
  RecoveryState.noData: 'Sin entrenar esta semana',
};

// El tono de cada estado en la figura: 0 gris, 1 rojo, 2 naranja y 3 verde
int recoveryLevel(RecoveryState state) => switch (state) {
      RecoveryState.noData => 0,
      RecoveryState.loaded => 1,
      RecoveryState.almost => 2,
      RecoveryState.recovered => 3,
    };
