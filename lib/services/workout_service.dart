import '../models/achievements.dart';
import '../models/progress.dart';
import '../models/soreness.dart';
import '../models/training.dart';
import '../models/workout.dart';
import '../providers/auth_provider.dart';
import 'http_client.dart';

// Llamadas a la API de rutinas, ejercicios y entrenamientos.
// Son rutas protegidas, así que usan auth.authorizedRequest (manda el token y lo renueva si caduca).
class WorkoutService {
  // GET /users/me/workouts. Las rutinas del usuario
  static Future<List<Workout>> myWorkouts(AuthProvider auth) async {
    final data = await auth.authorizedRequest('/users/me/workouts');

    return (data['workouts'] as List).map((w) => Workout.fromJson(w)).toList();
  }

  // GET /workout-templates. Las plantillas de rutina (full body, empuje, tirón, pierna), con sus ejercicios
  static Future<List<WorkoutTemplate>> templates(AuthProvider auth) async {
    final data = await auth.authorizedRequest('/workout-templates');

    return (data['templates'] as List).map((t) => WorkoutTemplate.fromJson(t)).toList();
  }

  // POST /workout-templates/:id/copy. Copia una plantilla a las rutinas del usuario y devuelve la rutina nueva.
  // Si el usuario ya tiene una rutina con ese nombre, la copia se llama "nombre (2)", "(3)"...
  static Future<Workout> copyTemplate(AuthProvider auth, String templateId) async {
    final data = await auth.authorizedRequest('/workout-templates/$templateId/copy', method: 'POST');

    return Workout.fromJson(data['workout']);
  }

  // POST /users/me/workouts. Crea una rutina del usuario solo con el nombre
  static Future<void> createMyWorkout(AuthProvider auth, String name) async {
    await auth.authorizedRequest('/users/me/workouts', method: 'POST', body: {'name': name});
  }

  // DELETE /users/me/workouts/:id. Borra una rutina del usuario
  static Future<void> deleteMyWorkout(AuthProvider auth, String id) async {
    await auth.authorizedRequest('/users/me/workouts/$id', method: 'DELETE');
  }

  // GET /users/me/workouts/:id. Una rutina del usuario con sus ejercicios
  static Future<Workout> myWorkout(AuthProvider auth, String id) async {
    final data = await auth.authorizedRequest('/users/me/workouts/$id');

    return Workout.fromJson(data['workout']);
  }

  // GET /exercises/:id. Un ejercicio del catálogo, con su material y su foto. Si ya no existe, la API
  // contesta 404 y authorizedRequest lanza ApiException
  static Future<Exercise> exercise(AuthProvider auth, String id) async {
    final data = await auth.authorizedRequest('/exercises/$id');

    return Exercise.fromJson(data['exercise']);
  }

  // Prepara el entreno para repetir uno de antes: los mismos ejercicios, en el orden en que se
  // hicieron, con las series de trabajo que tenían y vacío de series hechas. Los ejercicios se piden
  // al catálogo porque de ahí salen el material y el nombre como se enseñan hoy; los que ya no están
  // en el catálogo no se pueden repetir y vuelven aparte, por su nombre, para poder avisar. Cualquier
  // otro fallo (sin conexión, servidor caído) se lanza: mejor no empezar a medias
  static Future<({List<ActiveExercise> exercises, List<String> missing})> repeatSession(AuthProvider auth, TrainingSession session) async {
    final exercises = <ActiveExercise>[];
    final missing = <String>[];

    for (final item in session.exercises) {
      final Exercise found;
      try {
        found = await exercise(auth, item.id);
      } on ApiException catch (e) {
        if (e.status != 404) rethrow;
        missing.add(item.displayName());
        continue;
      }

      // Las series de trabajo son las previstas: el calentamiento no se repite
      final working = item.sets.where((set) => set.type != 'WARMUP').toList();
      final planned = working.isEmpty ? item.sets : working;
      exercises.add(ActiveExercise(
        exercise: found,
        plannedSets: planned.isEmpty ? null : planned.length,
        plannedReps: planned.isEmpty ? null : planned.first.reps,
        supersetGroup: item.supersetGroup,
        height: item.height,
      ));
    }

    return (exercises: exercises, missing: missing);
  }

  // GET /users/me/workouts/:id/history. Las veces que el usuario ha hecho esa rutina,
  // de la más nueva a la más antigua. Si nunca la ha hecho, la lista viene vacía
  static Future<List<TrainingSession>> workoutHistory(AuthProvider auth, String id) async {
    final data = await auth.authorizedRequest('/users/me/workouts/$id/history');

    return (data['sessions'] as List).map((s) => TrainingSession.fromJson(s)).toList();
  }

  // GET /exercises. Una página del catálogo de ejercicios, ordenado por nombre.
  // search: texto que tiene que contener el nombre (no distingue mayúsculas). category: solo esa categoría.
  // Devuelve los ejercicios de la página y si hay otra página después de esta.
  static Future<({List<Exercise> exercises, bool hasNextPage})> exercises(
    AuthProvider auth, {
    required int page,
    String search = '',
    String? category,
  }) async {
    final query = [
      'limit=20',
      'page=$page',
      'sort=name',
      'order=asc',
      // Uri.encodeQueryComponent cambia los espacios y los acentos para que viajen bien en la URL
      if (search.isNotEmpty) 'search=${Uri.encodeQueryComponent(search)}',
      if (category != null) 'category=$category',
    ].join('&');

    final data = await auth.authorizedRequest('/exercises?$query');

    return (
      exercises: (data['exercises'] as List).map((e) => Exercise.fromJson(e)).toList(),
      hasNextPage: data['pagination']['hasNextPage'] == true,
    );
  }

  // PUT /users/me/workouts/:id. Guarda solo los días de la semana de la rutina.
  // La API exige el nombre al actualizar, pero los ejercicios son opcionales:
  // si no se mandan, se quedan como estaban.
  static Future<void> updateMyWorkoutDays(AuthProvider auth, Workout workout, List<String> days) async {
    await auth.authorizedRequest(
      '/users/me/workouts/${workout.id}',
      method: 'PUT',
      body: {'name': workout.name, 'days': days},
    );
  }

  // PUT /users/me/workouts/:id. Guarda el nombre y los ejercicios de la rutina.
  // El orden de la lista es el orden en que se guardan los ejercicios.
  static Future<void> updateMyWorkout(AuthProvider auth, String id, String name, List<WorkoutExercise> exercises) async {
    await auth.authorizedRequest(
      '/users/me/workouts/$id',
      method: 'PUT',
      body: {
        'name': name,
        'exercises': [
          for (final e in exercises)
            {'exercise': e.exercise.id, 'sets': e.sets, 'reps': e.reps, if (e.supersetGroup != null) 'supersetGroup': e.supersetGroup},
        ],
      },
    );
  }

  // PUT /users/me/workouts/:id. Deja la rutina con los ejercicios que se hicieron en un entreno:
  // solo los distintos, en el orden en que se hicieron, con las series marcadas y las repeticiones
  // de esas series (las de la última serie: la de trabajo, después de los calentamientos).
  // El nombre se manda tal cual: la API lo exige aunque solo cambien los ejercicios.
  static Future<void> updateMyWorkoutFromSession(AuthProvider auth, {required String id, required String name, required List<ActiveExercise> exercises}) async {
    final seen = <String>{};
    final done = <WorkoutExercise>[];

    for (final e in exercises) {
      // Solo los que tienen series, y solo la primera vez que aparece cada ejercicio
      if (e.sets.isEmpty || !seen.add(e.exercise.id)) continue;
      done.add(WorkoutExercise(exercise: e.exercise, sets: e.sets.length, reps: e.sets.last.reps, supersetGroup: e.supersetGroup));
    }

    await updateMyWorkout(auth, id, name, done);
  }

  // POST /users/me/sessions. Guarda un entrenamiento terminado.
  // workoutId es la rutina que se hizo; se omite si el entrenamiento se empezó de cero.
  // El fin del entrenamiento es el momento en que se llama a esta función.
  // Solo mandamos los ejercicios en los que se ha apuntado alguna serie.
  // Devuelve los récords que se han batido (lo dice el servidor en cada serie con isRecord)
  // y los logros de peso que ha conseguido (newAchievements).
  static Future<SavedSession> saveSession(
    AuthProvider auth, {
    String? workoutId,
    required DateTime startedAt,
    // Cuándo terminó. Si no se dice, es ahora; un entreno que estaba pendiente de subir manda la hora en que terminó de verdad
    DateTime? finishedAt,
    required List<ActiveExercise> exercises,
    String? note,
    int? rating,
    String? location,
    List<Soreness> soreness = const [],
  }) async {
    // Los ejercicios que se mandan, en este orden: así sabemos a cuál corresponde cada serie de la respuesta
    final sent = [for (final e in exercises) if (e.sets.isNotEmpty) e];

    final response = await auth.authorizedRequest(
      '/users/me/sessions',
      method: 'POST',
      body: {
        if (workoutId != null) 'workout': workoutId,
        'startedAt': startedAt.toUtc().toIso8601String(),
        'finishedAt': (finishedAt ?? DateTime.now()).toUtc().toIso8601String(),
        // La nota, la valoración y el lugar son opcionales: si el usuario no los pone, no se mandan
        if (note != null) 'note': note,
        if (rating != null) 'rating': rating,
        if (location != null && location.trim().isNotEmpty) 'location': location.trim(),
        // Las molestias solo se mandan si hay alguna
        if (soreness.isNotEmpty) 'soreness': [for (final s in soreness) s.toJson()],
        'exercises': [
          for (final e in sent)
            {
              'exercise': e.exercise.id,
              'sets': [
                for (final s in e.sets)
                  {'reps': s.reps, 'weight': s.weight, 'type': s.type, if (s.rpe != null) 'rpe': s.rpe, if (s.note != null) 'note': s.note},
              ],
              if (e.supersetGroup != null) 'supersetGroup': e.supersetGroup,
              if (e.height != null) 'height': e.height,
            },
        ],
      },
    );

    // Las series que el servidor marca como récord
    final session = response is Map && response['session'] is Map ? response['session'] as Map : null;
    final saved = session?['exercises'] as List? ?? [];
    final sessionId = session?['_id'] as String?;
    final records = <NewRecord>[];

    for (var i = 0; i < sent.length && i < saved.length; i++) {
      final sets = saved[i]['sets'] as List? ?? [];

      for (var j = 0; j < sets.length && j < sent[i].sets.length; j++) {
        if (sets[j]['isRecord'] == true) {
          records.add(NewRecord(name: sent[i].exercise.name, reps: sent[i].sets[j].reps, weight: sent[i].sets[j].weight));
        }
      }
    }

    // Los logros de peso nuevos. Si el servidor no los manda, no hay ninguno
    final achievements = [
      for (final a in (response is Map ? (response['newAchievements'] as List? ?? []) : []))
        NewAchievement.fromJson(a as Map<String, dynamic>),
    ];

    return SavedSession(records: records, achievements: achievements, sessionId: sessionId);
  }
}

// Lo que cuenta el servidor al guardar un entrenamiento: los récords batidos y los logros nuevos
class SavedSession {
  final List<NewRecord> records;
  final List<NewAchievement> achievements;
  // El id del entrenamiento guardado. Hace falta para pedir sus canciones; puede faltar si la API no lo manda
  final String? sessionId;

  SavedSession({required this.records, required this.achievements, this.sessionId});
}
