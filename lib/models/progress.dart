import 'dart:ui';

import 'package:intl/intl.dart';

import 'music.dart';
import 'workout.dart';

import 'soreness.dart';

// Un ejercicio hecho, con las veces que se ha hecho (dentro del resumen de progreso)
class ProgressExercise {
  // Id del ejercicio en el catálogo: hace falta para pedir sus estadísticas
  final String id;
  final String name;
  final String? nameEn;
  final String? nameCa;
  final int timesDone;

  ProgressExercise({this.id = '', required this.name, this.nameEn, this.nameCa, required this.timesDone});

  String displayName([Locale? locale]) => localizedName(name, nameEn, nameCa, locale);
}

// Resumen del progreso del usuario (lo que devuelve GET /users/me/progress)
class Progress {
  final int totalSessions;
  // Días en los que entrenó, como texto AAAA-MM-DD y sin repetir
  final List<String> trainedDays;
  final List<ProgressExercise> exercises;

  Progress({required this.totalSessions, required this.trainedDays, required this.exercises});

  factory Progress.fromJson(Map<String, dynamic> json) {
    return Progress(
      totalSessions: json['totalSessions'] ?? 0,
      trainedDays: (json['trainedDays'] as List? ?? []).map((d) => d.toString()).toList(),
      exercises: (json['exercises'] as List? ?? [])
          .map((e) => ProgressExercise(
                id: e['exercise']['_id'] ?? '',
                name: e['exercise']['name'] ?? '',
                nameEn: e['exercise']['nameEn'] as String?,
                nameCa: e['exercise']['nameCa'] as String?,
                timesDone: e['timesDone'] ?? 0,
              ))
          .toList(),
    );
  }
}

// El récord de un ejercicio: su mejor peso y el día en que lo levantó
class ProgressRecord {
  final String exerciseId;
  final String name;
  final String? nameEn;
  final String? nameCa;
  final num weight;
  final DateTime date;

  ProgressRecord({required this.exerciseId, required this.name, this.nameEn, this.nameCa, required this.weight, required this.date});

  String displayName([Locale? locale]) => localizedName(name, nameEn, nameCa, locale);
}

// Lo que se hizo en una semana: lo levantado (repeticiones × peso de todas sus series), los minutos y las repeticiones.
// weekStart es el lunes de esa semana. Una semana sin entrenar viene con ceros
class WeekVolume {
  final DateTime weekStart;
  final num volume;
  final num durationMinutes;
  final num repetitions;

  WeekVolume({required this.weekStart, required this.volume, this.durationMinutes = 0, this.repetitions = 0});
}

// Racha, récords y volumen por semana (lo que devuelve GET /users/me/progress/summary)
class ProgressSummary {
  // Días seguidos entrenando hasta hoy (ya no se enseña, la racha que cuenta es la semanal)
  final int streak;
  // Semanas seguidas cumpliendo el objetivo, entrenos de esta semana y objetivo semanal
  final int weeklyStreak;
  final int weekSessions;
  final int weeklyGoal;
  // Del peso más alto al más bajo
  final List<ProgressRecord> records;
  // De la semana más antigua a la más reciente
  final List<WeekVolume> weeks;

  ProgressSummary({required this.streak, this.weeklyStreak = 0, this.weekSessions = 0, this.weeklyGoal = 3, required this.records, required this.weeks});

  // Sin ningún entrenamiento no hay nada que enseñar
  bool get isEmpty => weeklyStreak == 0 && records.isEmpty && weeks.isEmpty;

  factory ProgressSummary.fromJson(Map<String, dynamic> json) {
    return ProgressSummary(
      streak: json['streak'] ?? 0,
      weeklyStreak: json['weeklyStreak'] ?? 0,
      weekSessions: json['weekSessions'] ?? 0,
      weeklyGoal: json['weeklyGoal'] ?? 3,
      records: (json['records'] as List? ?? [])
          .map((r) => ProgressRecord(
                exerciseId: r['exercise']?['_id'] ?? '',
                name: r['exercise']?['name'] ?? '',
                nameEn: r['exercise']?['nameEn'] as String?,
                nameCa: r['exercise']?['nameCa'] as String?,
                weight: r['weight'] ?? 0,
                date: DateTime.parse(r['date']).toLocal(),
              ))
          .toList(),
      // weekStart llega como AAAA-MM-DD: se lee como día local, sin saltar de día por la zona horaria
      weeks: (json['weeks'] as List? ?? [])
          .map((w) => WeekVolume(
                weekStart: DateTime.parse(w['weekStart']),
                volume: w['volume'] ?? 0,
                durationMinutes: w['durationMinutes'] ?? 0,
                repetitions: w['repetitions'] ?? 0,
              ))
          .toList(),
    );
  }
}

// Una serie que hizo el usuario: repeticiones y peso en kg
class SessionSet {
  final int reps;
  final num weight;
  // true si esta serie es un récord personal (lo calcula el servidor). Los entrenamientos antiguos no lo traen: false
  final bool isRecord;
  // NORMAL, WARMUP, FAILURE o DROPSET. Los entrenamientos antiguos no lo traen: NORMAL
  final String type;
  // El esfuerzo que se apuntó, de 1 a 10. null si no se apuntó
  final int? rpe;

  SessionSet({required this.reps, required this.weight, this.isRecord = false, this.type = 'NORMAL', this.rpe});
}

// Un récord que se ha batido al terminar un entrenamiento: el ejercicio y la serie que lo bate
class NewRecord {
  final String name;
  final int reps;
  final num weight;

  NewRecord({required this.name, required this.reps, required this.weight});
}

// Un ejercicio de un entrenamiento con las series que se hicieron
class SessionExercise {
  // Id del ejercicio en el catálogo: sirve para saber qué ejercicio es al buscar "la última vez"
  final String id;
  final String name;
  final String? nameEn;
  final String? nameCa;
  final List<SessionSet> sets;
  // Calorías aproximadas de este ejercicio. Es null si el usuario no ha puesto su peso
  final int? caloriesBurned;
  // Número de la superserie en la que se hizo. Es null si se hizo suelto
  final int? supersetGroup;
  // Altura a la que se dejó la máquina en este ejercicio. Es null si no se anotó
  final double? height;
  // Grupo y músculo del catálogo: solo para dibujarlo, nunca se envían al guardar. Null si no llegan
  final String? category;
  final String? muscle;

  SessionExercise({this.id = '', required this.name, this.nameEn, this.nameCa, required this.sets, this.caloriesBurned, this.supersetGroup, this.height, this.category, this.muscle});

  String displayName([Locale? locale]) => localizedName(name, nameEn, nameCa, locale);
}

// Un entrenamiento realizado (lo que devuelve GET /users/me/sessions).
// Se llama TrainingSession para no confundirlo con la Session del login.
class TrainingSession {
  final String id;
  // Id de la rutina que se hizo. Es null si el entrenamiento se empezó de cero ("Entrenamiento libre")
  final String? workoutId;
  final DateTime startedAt;
  // Cuándo terminó. Sirve para la duración; es null si la API no lo manda
  final DateTime? finishedAt;
  final List<SessionExercise> exercises;
  // Cómo se sintió el usuario: una nota y una valoración de 1 a 5. Son null en los entrenamientos que no las tienen
  final String? note;
  final int? rating;
  // Dónde se entrenó (gimnasio, parque de calistenia, calle, ruta de running...). Es null si no se indicó
  final String? location;
  // Calorías aproximadas del entreno. Es null si el usuario no ha puesto su peso
  final int? caloriesBurned;
  // Los grupos que dolían al terminar. Va vacía en los entrenamientos que no tienen molestias
  final List<Soreness> soreness;
  // Si ya tiene enlace para compartir. La API solo dice sí o no (nunca manda el enlace); si no lo manda, es false
  final bool shared;
  // Las canciones que sonaron en el entreno. Va vacía si no tiene
  final List<MusicTrack> tracks;

  TrainingSession({
    required this.id,
    required this.workoutId,
    required this.startedAt,
    required this.exercises,
    this.finishedAt,
    this.note,
    this.rating,
    this.location,
    this.caloriesBurned,
    this.soreness = const [],
    this.shared = false,
    this.tracks = const [],
  });

  // Una copia igual pero con otro "shared". La usa la lista para abrir el detalle con lo que se
  // hizo al compartir o dejar de compartir, sin tener que recargar los entrenamientos
  TrainingSession withShared(bool shared) => TrainingSession(
        id: id,
        workoutId: workoutId,
        startedAt: startedAt,
        finishedAt: finishedAt,
        exercises: exercises,
        note: note,
        rating: rating,
        location: location,
        caloriesBurned: caloriesBurned,
        soreness: soreness,
        shared: shared,
        tracks: tracks,
      );

  // Los ejercicios llegan completos (populate), así que se lee su nombre.
  // Si un ejercicio ya no existe en el catálogo llega como null y se salta.
  factory TrainingSession.fromJson(Map<String, dynamic> json) {
    final items = (json['exercises'] as List? ?? []).where((item) => item['exercise'] is Map);

    return TrainingSession(
      id: json['_id'] ?? '',
      workoutId: json['workout'],
      startedAt: DateTime.parse(json['startedAt']).toLocal(),
      finishedAt: json['finishedAt'] == null ? null : DateTime.parse(json['finishedAt']).toLocal(),
      note: json['note'],
      rating: json['rating'],
      location: json['location'] is String && (json['location'] as String).trim().isNotEmpty ? (json['location'] as String).trim() : null,
      soreness: Soreness.listFromJson(json['soreness']),
      shared: json['shared'] == true,
      tracks: MusicTrack.listFromJson(json['tracks']),
      caloriesBurned: json['caloriesBurned'] is num ? (json['caloriesBurned'] as num).round() : null,
      exercises: items
          .map((item) => SessionExercise(
                id: item['exercise']['_id'] ?? '',
                name: item['exercise']['name'] ?? '',
                nameEn: item['exercise']['nameEn'] as String?,
                nameCa: item['exercise']['nameCa'] as String?,
                category: item['exercise']['category'] is String ? item['exercise']['category'] as String : null,
                muscle: item['exercise']['muscle'] is String ? item['exercise']['muscle'] as String : null,
                supersetGroup: item['supersetGroup'] as int?,
                height: item['height'] is num ? (item['height'] as num).toDouble() : null,
                caloriesBurned: item['caloriesBurned'] is num ? (item['caloriesBurned'] as num).round() : null,
                sets: (item['sets'] as List? ?? [])
                    .map((s) => SessionSet(reps: s['reps'] ?? 0, weight: s['weight'] ?? 0, isRecord: s['isRecord'] == true, type: s['type'] ?? 'NORMAL', rpe: s['rpe'] is int ? s['rpe'] as int : null))
                    .toList(),
              ))
          .toList(),
    );
  }
}

// Una página de entrenamientos, con el bloque "pagination" que manda la API
// (page, limit, total, totalPages, hasNextPage, hasPrevPage).
class SessionsPage {
  final List<TrainingSession> sessions;
  // La página que ha devuelto el backend (empieza en 1)
  final int page;
  final int limit;
  final int total;
  final int totalPages;
  final bool hasNextPage;

  SessionsPage({
    required this.sessions,
    required this.page,
    required this.limit,
    required this.total,
    required this.totalPages,
    required this.hasNextPage,
  });

  // La página que hay que pedir después, o null si el backend dice que no hay más.
  // Sale del "page" que devuelve el backend, no de un contador propio que se pueda desincronizar.
  int? get nextPage => hasNextPage ? page + 1 : null;

  factory SessionsPage.fromJson(Map<String, dynamic> json) {
    final pagination = (json['pagination'] as Map?) ?? const {};
    final page = (pagination['page'] as num?)?.toInt() ?? 1;
    final limit = (pagination['limit'] as num?)?.toInt() ?? 0;
    final total = (pagination['total'] as num?)?.toInt() ?? 0;

    return SessionsPage(
      sessions: (json['sessions'] as List? ?? []).map((s) => TrainingSession.fromJson(s)).toList(),
      page: page,
      limit: limit,
      total: total,
      totalPages: (pagination['totalPages'] as num?)?.toInt() ?? page,
      // Si el backend no manda la paginación, damos la página por última: mejor quedarse corto
      // que pedir páginas para siempre
      hasNextPage: pagination['hasNextPage'] as bool? ?? false,
    );
  }
}

// Enseña una fecha como día/mes/año ("5/3/2026")
String formatDate(DateTime date) => DateFormat('d/M/y').format(date);

// Enseña la hora como horas:minutos ("18:05")
String formatTime(DateTime date) => DateFormat('HH:mm').format(date);

// Enseña un peso en kg sin decimales de más: "60" en vez de "60.0", y "12.5" tal cual (máximo 2 decimales).
// Lo usan el entrenamiento y el detalle de un entrenamiento, para que un peso se lea igual en las dos.
// Lleva punto decimal ('en_US'); si algún día se quiere coma, basta con cambiarlo por 'es'.
String formatWeight(num weight) => NumberFormat('0.##', 'en_US').format(weight);

// Un día como texto AAAA-MM-DD. Es el mismo formato que manda la API en trainedDays,
// así los días calculados aquí se pintan con formatDay igual que los del resumen.
String localDay(DateTime date) =>
    '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';

// Días entrenados calculados en hora LOCAL a partir de los entrenamientos ya cargados.
//
// De dónde sale cada número (esto es lo que arregla que el calendario y la lista cuadren):
// - El número de entrenamientos y los ejercicios hechos vienen del resumen de
//   GET /users/me/progress (Progress.totalSessions y Progress.exercises): la app no los recalcula.
// - Los días entrenados se calculan AQUÍ, en local, porque el backend los agrupa en UTC
//   (toISOString().slice(0, 10)) y una sesión de después de cenar caería en el día anterior.
//   Así el día que sale en el calendario es el mismo que se ve en la lista de entrenamientos.
// Ojo: depende de que el historial esté completo, porque solo cuenta lo que se ha cargado.
//
// Los días salen ordenados del más antiguo al más reciente y sin repetir, como los del backend.
List<String> localTrainedDays(Iterable<TrainingSession> sessions) {
  final days = <String>{};

  for (final session in sessions) {
    // toLocal() no sobra: deja el día bien aunque la sesión se haya creado con un instante UTC
    days.add(localDay(session.startedAt.toLocal()));
  }

  return days.toList()..sort();
}

// Convierte un día de la API ("2026-03-05") a día/mes/año ("5/3/2026")
String formatDay(String day) {
  final parts = day.split('-');
  if (parts.length != 3) return day;
  return '${int.parse(parts[2])}/${int.parse(parts[1])}/${parts[0]}';
}

// Un entrenamiento dentro de las estadísticas de un ejercicio: la fecha de inicio, cuántas series hizo,
// el peso más alto y el volumen (repeticiones × peso)
class StatsPoint {
  final DateTime date;
  final int sets;
  final num maxWeight;
  final num volume;
  // 1RM estimado ese día. 0 si no se puede estimar (todas las series de más de 12 repeticiones)
  final num estimatedOneRepMax;

  StatsPoint({required this.date, required this.sets, required this.maxWeight, required this.volume, this.estimatedOneRepMax = 0});

  factory StatsPoint.fromJson(Map<String, dynamic> json) {
    return StatsPoint(
      date: DateTime.parse(json['date']).toLocal(),
      sets: json['sets'] ?? 0,
      maxWeight: json['maxWeight'] ?? 0,
      volume: json['volume'] ?? 0,
      estimatedOneRepMax: json['estimatedOneRepMax'] ?? 0,
    );
  }
}

// La mejor serie de un ejercicio: la de más peso (con el mismo peso, la de más repeticiones)
class BestSet {
  final int reps;
  final num weight;
  final DateTime date;

  BestSet({required this.reps, required this.weight, required this.date});
}

// Récords y evolución de un ejercicio (lo que devuelve GET /users/me/progress/exercises/:id).
// Si el usuario nunca lo ha hecho, todo viene a 0, bestSet es null y points está vacío.
class ExerciseStats {
  final String id;
  final String name;
  final String? nameEn;
  final String? nameCa;
  final num maxWeight;
  final BestSet? bestSet;
  // Lo que se estima que levantaría a una repetición, 0 si no se puede estimar
  final num estimatedOneRepMax;
  final num totalVolume;
  final int totalSets;
  // En cuántos entrenamientos lo ha hecho
  final int sessions;
  // Un punto por entrenamiento, del más antiguo al más reciente
  final List<StatsPoint> points;

  ExerciseStats({
    required this.id,
    required this.name,
    this.nameEn,
    this.nameCa,
    required this.maxWeight,
    required this.bestSet,
    this.estimatedOneRepMax = 0,
    required this.totalVolume,
    required this.totalSets,
    required this.sessions,
    required this.points,
  });

  String displayName([Locale? locale]) => localizedName(name, nameEn, nameCa, locale);

  factory ExerciseStats.fromJson(Map<String, dynamic> json) {
    final best = json['bestSet'];

    return ExerciseStats(
      id: json['exercise']?['_id'] ?? '',
      name: json['exercise']?['name'] ?? '',
      nameEn: json['exercise']?['nameEn'] as String?,
      nameCa: json['exercise']?['nameCa'] as String?,
      maxWeight: json['maxWeight'] ?? 0,
      bestSet: best is Map<String, dynamic>
          ? BestSet(reps: best['reps'] ?? 0, weight: best['weight'] ?? 0, date: DateTime.parse(best['date']).toLocal())
          : null,
      estimatedOneRepMax: json['estimatedOneRepMax'] ?? 0,
      totalVolume: json['totalVolume'] ?? 0,
      totalSets: json['totalSets'] ?? 0,
      sessions: json['sessions'] ?? 0,
      points: (json['points'] as List? ?? []).map((p) => StatsPoint.fromJson(p as Map<String, dynamic>)).toList(),
    );
  }
}
