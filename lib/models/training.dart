import 'workout.dart';

// Los tipos de serie: lo que se manda al servidor y lo que ve el usuario
const setTypes = {
  'NORMAL': 'Normal',
  'WARMUP': 'Calentamiento',
  'FAILURE': 'Al fallo',
  'DROPSET': 'Dropset',
};

// Una serie que el usuario ha apuntado durante el entrenamiento: repeticiones, peso en kg, tipo y RPE.
// Sin elegir tipo es una serie normal. El RPE (esfuerzo, de 1 a 10) es opcional: sin apuntarlo es null
// Lo máximo que admite una nota de serie (el mismo límite que guarda el servidor)
const maxSetNoteLength = 200;

// Una serie que el usuario ha apuntado durante el entrenamiento: repeticiones, peso en kg, tipo, RPE y nota.
// Sin elegir tipo es una serie normal. El RPE (esfuerzo, de 1 a 10) es opcional: sin apuntarlo es null.
// La nota es opcional y va en la misma serie: es donde acaba lo que se dicta desde el reloj
class ActiveSet {
  final int reps;
  final double weight;
  final String type;
  final int? rpe;
  final String? note;

  ActiveSet({required this.reps, required this.weight, this.type = 'NORMAL', this.rpe, this.note});
}

// Deja una nota en la serie con la forma que guarda el servidor: sin espacios de sobra, sin saltos de
// línea repetidos y como mucho 200 caracteres. Sin nada que guardar devuelve null
String? cleanSetNote(String? note) {
  final clean = (note ?? '').replaceAll(RegExp(r'\s+'), ' ').trim();
  if (clean.isEmpty) return null;
  return clean.length <= maxSetNoteLength ? clean : clean.substring(0, maxSetNoteLength).trim();
}

// Una fila de la tabla de series tal como se ve: lo escrito, el tipo y la serie si tiene el tick
typedef TableRowData = ({String weight, String reps, String type, int? rpe, String? note, ActiveSet? saved});

// Un ejercicio del entrenamiento en curso, con las series que se van apuntando
class ActiveExercise {
  final Exercise exercise;
  // Lo que la rutina tenía previsto. Es null si el ejercicio se añadió sobre la marcha
  // Se puede cambiar al empezar si Marta acepta el ajuste de la readiness
  int? plannedSets;
  final int? plannedReps;
  // Número de la superserie, si la rutina lo une con otros
  final int? supersetGroup;
  // Altura opcional a la que se deja la máquina (0 a 500, admite medios puntos como 7.5)
  double? height;
  final List<ActiveSet> sets = [];
  // La tabla tal como estaba al minimizar, con las filas sin tick. No se guarda en el móvil
  List<TableRowData>? tableRows;

  ActiveExercise({required this.exercise, this.plannedSets, this.plannedReps, this.supersetGroup, this.height});

  // Series de trabajo apuntadas. El calentamiento se guarda y se ve, pero no es una serie más:
  // no cuenta como prevista ni como hecha
  int get workingSets => sets.where((set) => set.type != 'WARMUP').length;

  // Series que cuentan como previstas: las de la rutina o, si se añadió sobre la marcha, las que lleve
  int get targetSets => plannedSets ?? workingSets;

  // Hecho: ya tiene todas las series previstas. Uno añadido sobre la marcha está hecho en cuanto tiene una serie
  bool get isDone => plannedSets == null ? workingSets > 0 : workingSets >= plannedSets!;
}

// Un entrenamiento de antes que se repite: los mismos ejercicios, ya montados y vacíos de series hechas,
// con la rutina a la que pertenecían (si tenían) para que el entreno cuente igual que desde el plan
class RepeatWorkout {
  final String? routineId;
  final String? routineName;
  final List<ActiveExercise> exercises;

  RepeatWorkout({required this.exercises, this.routineId, this.routineName});
}

// Cómo va el entrenamiento en curso: lo hecho, lo que toca y lo que queda.
// Se calcula cada vez a partir de los ejercicios y sus series, así nunca se desincroniza.
class TrainingProgress {
  final List<ActiveExercise> exercises;

  TrainingProgress(this.exercises);

  // Series de trabajo apuntadas en todo el entrenamiento: el calentamiento no cuenta
  int get doneSets => exercises.fold(0, (sum, e) => sum + e.workingSets);

  // Series previstas en todo el entrenamiento
  int get plannedSets => exercises.fold(0, (sum, e) => sum + e.targetSets);

  // El ejercicio que toca ahora: el primero, en orden, que no está hecho. null si ya está todo hecho.
  // En una superserie se van alternando: toca el que menos series lleva
  ActiveExercise? get current {
    for (final e in exercises) {
      if (e.isDone) continue;
      if (e.supersetGroup == null) return e;

      return exercises
          .where((o) => o.supersetGroup == e.supersetGroup && !o.isDone)
          .reduce((best, o) => o.sets.length < best.sets.length ? o : best);
    }
    return null;
  }

  // Si después de marcar una serie de este ejercicio toca descansar. En una superserie solo al cerrar la vuelta,
  // es decir, cuando a ninguno de los que van detrás le falta su serie
  bool restsAfter(ActiveExercise done) {
    if (done.supersetGroup == null) return true;

    return !exercises
        .skip(exercises.indexOf(done) + 1)
        .any((o) => o.supersetGroup == done.supersetGroup && !o.isDone && o.sets.length < done.sets.length);
  }

  // Los que faltan por hacer, en orden (el que toca ahora también cuenta)
  List<ActiveExercise> get pending => exercises.where((e) => !e.isDone).toList();

  // El próximo ejercicio distinto del que toca ahora: el que elegiría current sin él. En una superserie
  // sigue otro del grupo mientras quede alguno pendiente; solo si no queda ninguno se sale fuera del grupo.
  // Es null únicamente cuando no queda ningún otro pendiente
  ActiveExercise? get next {
    final now = current;
    if (now == null) return null;

    // Los demás del entrenamiento, o solo los de la misma superserie. Por identidad: una rutina puede repetir ejercicio
    List<ActiveExercise> others({int? group}) => [
          for (final e in exercises)
            if (!identical(e, now) && (group == null || e.supersetGroup == group)) e,
        ];

    final group = now.supersetGroup;
    if (group != null) {
      final behind = TrainingProgress(others(group: group)).current;
      if (behind != null) return behind;
    }

    return TrainingProgress(others()).current;
  }

  int get doneExercises => exercises.length - pending.length;

  // Series apuntadas de cada grupo muscular (CHEST, LEGS...). Los grupos sin series no salen
  Map<String, int> get setsByCategory {
    final result = <String, int>{};
    for (final e in exercises) {
      final category = e.exercise.category;
      if (category.isEmpty || e.sets.isEmpty) continue;
      result[category] = (result[category] ?? 0) + e.sets.length;
    }
    return result;
  }

  // El tono (0 a 4) de cada grupo en la figura, según las series de este entrenamiento
  Map<String, int> get levelByCategory => {for (final e in setsByCategory.entries) e.key: sessionIntensityLevel(e.value)};
}

// Series que hacen falta en un solo entrenamiento para llegar a cada tono (1 a 4)
const sessionIntensitySteps = [1, 3, 6, 9];

// Tono de un grupo en el entrenamiento en curso: 0 (sin series, gris) y de 1 (suave) a 4 (fuerte)
int sessionIntensityLevel(int sets) {
  var level = 0;
  for (var i = 0; i < sessionIntensitySteps.length; i++) {
    if (sets >= sessionIntensitySteps[i]) level = i + 1;
  }
  return level;
}
