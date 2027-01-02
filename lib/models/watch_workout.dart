import 'training.dart';

// Lo que el reloj (Wear OS o Apple Watch) enseña del entrenamiento en curso y lo que manda de vuelta.
// El móvil es la única fuente de verdad: el reloj no guarda series por su cuenta, solo manda lo que
// Marta apunta y vuelve a pintar lo que le llega. Así el reloj y el móvil nunca se desincronizan.
// toMap() es el contrato con el nativo: canal 'spotter/watch' (tarjeta app-spotter#191 y #192).

// Versión del contrato. Si cambia, el nativo puede ignorar lo que no entiende
const watchContractVersion = 1;

// Rutas del canal de datos entre el móvil y el reloj (las usan el Kotlin y el Swift)
const watchSnapshotPath = '/spotter/snapshot';
const watchCommandPathPrefix = '/spotter/command/';

// En qué estado está el descanso tal como lo ve el reloj
enum WatchRestState { none, running, paused }

// Lo que enseña la pantalla del reloj: el ejercicio actual, la serie que toca, el siguiente ejercicio
// y, si toca, el descanso. No lleva los ejercicios ya hechos: con lo de ahora basta para entrenar
class WatchWorkoutSnapshot {
  final int version;
  // Nombre de la rutina que se está haciendo. null en un entrenamiento libre
  final String? routineName;
  // El ejercicio que toca: su id, su nombre y la serie que toca de él
  final String exerciseId;
  final String exercise;
  final int setNumber;
  // Series previstas en este ejercicio. null si el ejercicio se añadió sobre la marcha
  final int? setTotal;
  // Repeticiones previstas de la serie (null si no hay rutina o se añadió sobre la marcha)
  final int? plannedReps;
  // Lo último apuntado en este ejercicio, para que el contador de repeticiones empiece donde lo dejó
  final int? lastReps;
  final double? lastWeight;
  // El siguiente ejercicio distinto del que toca (null si es el último)
  final String? nextExercise;
  // Series hechas y previstas en todo el entrenamiento
  final int doneSets;
  final int plannedSets;
  final WatchRestState restState;
  // Hora absoluta en la que acaba el descanso (solo si está en marcha)
  final DateTime? restEndsAt;
  // Cuánto dura el descanso, en segundos (si hay descanso en marcha o en pausa)
  final int? restTotalSeconds;
  // Lo que queda, en segundos (solo si está en pausa)
  final int? restRemainingSeconds;
  // Cuándo se publicó. El reloj lo usa para no pisar un estado más nuevo con uno viejo
  final DateTime updatedAt;

  const WatchWorkoutSnapshot({
    required this.exerciseId,
    required this.exercise,
    required this.setNumber,
    required this.updatedAt,
    this.version = watchContractVersion,
    this.routineName,
    this.setTotal,
    this.plannedReps,
    this.lastReps,
    this.lastWeight,
    this.nextExercise,
    this.doneSets = 0,
    this.plannedSets = 0,
    this.restState = WatchRestState.none,
    this.restEndsAt,
    this.restTotalSeconds,
    this.restRemainingSeconds,
  });

  Map<String, Object?> toMap() => {
        'version': version,
        'routineName': routineName,
        'exerciseId': exerciseId,
        'exercise': exercise,
        'setNumber': setNumber,
        'setTotal': setTotal,
        'plannedReps': plannedReps,
        'lastReps': lastReps,
        'lastWeight': lastWeight,
        'nextExercise': nextExercise,
        'doneSets': doneSets,
        'plannedSets': plannedSets,
        'restState': restState.name,
        'restEndsAtMs': restState == WatchRestState.running ? restEndsAt?.millisecondsSinceEpoch : null,
        'restTotalSeconds': restTotalSeconds,
        'restRemainingSeconds': restState == WatchRestState.paused ? restRemainingSeconds : null,
        'updatedAtMs': updatedAt.millisecondsSinceEpoch,
      };

  // Lee un estado publicado por el móvil. Si falta lo esencial o está roto, devuelve null y el reloj
  // se queda como estaba: un estado mal formado nunca deja el reloj en blanco
  static WatchWorkoutSnapshot? fromMap(dynamic json) {
    if (json is! Map) return null;
    if (json['exercise'] is! String || json['setNumber'] is! num || json['updatedAtMs'] is! num) return null;

    final setNumber = (json['setNumber'] as num).toInt();
    if (setNumber < 1) return null;

    final updatedAtMs = (json['updatedAtMs'] as num).toInt();
    final restState = WatchRestState.values.firstWhere(
      (state) => state.name == json['restState'],
      orElse: () => WatchRestState.none,
    );

    return WatchWorkoutSnapshot(
      version: (json['version'] as num?)?.toInt() ?? watchContractVersion,
      routineName: json['routineName'] as String?,
      exerciseId: (json['exerciseId'] as String?) ?? '',
      exercise: json['exercise'] as String,
      setNumber: setNumber,
      setTotal: (json['setTotal'] as num?)?.toInt(),
      plannedReps: (json['plannedReps'] as num?)?.toInt(),
      lastReps: (json['lastReps'] as num?)?.toInt(),
      lastWeight: (json['lastWeight'] as num?)?.toDouble(),
      nextExercise: json['nextExercise'] as String?,
      doneSets: (json['doneSets'] as num?)?.toInt() ?? 0,
      plannedSets: (json['plannedSets'] as num?)?.toInt() ?? 0,
      restState: restState,
      restEndsAt: restState == WatchRestState.running && json['restEndsAtMs'] is num
          ? DateTime.fromMillisecondsSinceEpoch((json['restEndsAtMs'] as num).toInt())
          : null,
      restTotalSeconds: (json['restTotalSeconds'] as num?)?.toInt(),
      restRemainingSeconds: restState == WatchRestState.paused ? (json['restRemainingSeconds'] as num?)?.toInt() : null,
      updatedAt: DateTime.fromMillisecondsSinceEpoch(updatedAtMs),
    );
  }
}

// Lo que hace el reloj
enum WatchCommandType {
  // "He hecho la serie": con las repeticiones contadas y, si se han apuntado, el RPE y la nota
  setDone,
  // "Mándame otra vez el estado" (al abrir el reloj o al volver la conexión)
  requestSnapshot,
}

// Un comando que llega del reloj. Lleva un id para no aplicarlo dos veces si el teléfono lo recibe
// repetido (el canal de datos puede reenviar lo que no se ha podido entregar)
class WatchCommand {
  final String id;
  final WatchCommandType type;
  // Solo en setDone: de qué ejercicio es la serie
  final String? exerciseId;
  final String? exerciseName;
  final int? reps;
  final double? weight;
  final int? rpe;
  final String? note;
  // Cuándo lo apuntó el reloj. Si llegan varios de golpe, se aplican en este orden
  final DateTime createdAt;

  const WatchCommand({
    required this.id,
    required this.type,
    required this.createdAt,
    this.exerciseId,
    this.exerciseName,
    this.reps,
    this.weight,
    this.rpe,
    this.note,
  });

  // El comando "he hecho la serie" tal como lo manda el reloj
  WatchCommand.setDone({
    required String id,
    required DateTime createdAt,
    required String exerciseId,
    required int reps,
    required double weight,
    String? exerciseName,
    int? rpe,
    String? note,
  })  : this(
          id: id,
          type: WatchCommandType.setDone,
          createdAt: createdAt,
          exerciseId: exerciseId,
          exerciseName: exerciseName,
          reps: reps,
          weight: weight,
          rpe: rpe,
          note: note,
        );

  Map<String, Object?> toMap() => {
        'id': id,
        'type': type.name,
        'createdAtMs': createdAt.millisecondsSinceEpoch,
        'exerciseId': exerciseId,
        'exerciseName': exerciseName,
        'reps': reps,
        'weight': weight,
        'rpe': rpe,
        'note': note,
      };

  // Lee un comando del reloj. Si no vale (falta el id, las repeticiones no son un número sensato,
  // el RPE está fuera de 1 a 10...) devuelve null y el móvil lo ignora
  static WatchCommand? fromMap(dynamic json) {
    if (json is! Map) return null;
    final id = json['id'];
    if (id is! String || id.isEmpty) return null;

    final type = WatchCommandType.values.firstWhere(
      (value) => value.name == json['type'],
      orElse: () => WatchCommandType.requestSnapshot,
    );
    final createdAtMs = (json['createdAtMs'] as num?)?.toInt() ?? 0;

    if (type == WatchCommandType.requestSnapshot) {
      return WatchCommand(id: id, type: type, createdAt: DateTime.fromMillisecondsSinceEpoch(createdAtMs));
    }

    final exerciseId = json['exerciseId'];
    final reps = (json['reps'] as num?)?.toInt();
    final weight = (json['weight'] as num?)?.toDouble();
    // Una serie sin ejercicio o sin repeticiones no se puede guardar
    if (exerciseId is! String || exerciseId.isEmpty || reps == null || reps < 1 || reps > 1000 || weight == null || weight < 0) {
      return null;
    }

    final rpe = (json['rpe'] as num?)?.toInt();
    return WatchCommand.setDone(
      id: id,
      createdAt: DateTime.fromMillisecondsSinceEpoch(createdAtMs),
      exerciseId: exerciseId,
      exerciseName: json['exerciseName'] as String?,
      reps: reps,
      weight: weight,
      rpe: rpe != null && rpe >= 1 && rpe <= 10 ? rpe : null,
      note: cleanSetNote(json['note'] as String?),
    );
  }
}

// Los ids de los comandos ya aplicados se guardan en el móvil: si el canal reenvía uno, no se apunta
// la serie dos veces. Se guardan los últimos para que la lista no crezca sin fin
const maxAppliedWatchCommands = 200;

// Las series que ya ha apuntado el reloj: se comparan por id de comando
class AppliedWatchCommands {
  final List<String> _ids;

  AppliedWatchCommands([Iterable<String> ids = const []]) : _ids = [...ids];

  List<String> get ids => List.unmodifiable(_ids);

  bool contains(String id) => _ids.contains(id);

  // Apunta el id y devuelve true si era nuevo. Del más viejo al más nuevo, se quedan los últimos
  bool add(String id) {
    if (_ids.contains(id)) return false;
    _ids.add(id);
    while (_ids.length > maxAppliedWatchCommands) {
      _ids.removeAt(0);
    }
    return true;
  }
}
