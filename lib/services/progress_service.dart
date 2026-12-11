import '../models/achievements.dart';
import '../models/muscle_rank.dart';
import '../models/period_muscles.dart';
import '../models/progress.dart';
import '../providers/auth_provider.dart';

// Llamadas a la API del progreso del usuario.
// Son rutas protegidas, así que usan auth.authorizedRequest (manda el token y lo renueva si caduca).
class ProgressService {
  // GET /users/me/progress. Número de entrenamientos, días entrenados y ejercicios hechos
  static Future<Progress> progress(AuthProvider auth) async {
    final data = await auth.authorizedRequest('/users/me/progress');

    return Progress.fromJson(data['progress']);
  }

  // GET /users/me/progress/summary. La racha de días, el récord de cada ejercicio y lo levantado cada semana
  static Future<ProgressSummary> summary(AuthProvider auth) async {
    final data = await auth.authorizedRequest('/users/me/progress/summary');

    return ProgressSummary.fromJson(data['summary'] ?? {});
  }

  // GET /users/me/progress/exercises/:id. Récords y evolución del usuario en un ejercicio del catálogo.
  // Si nunca lo ha hecho, todo a 0 y sin puntos; si el ejercicio no existe, la API responde 404
  static Future<ExerciseStats> exerciseStats(AuthProvider auth, String exerciseId) async {
    final data = await auth.authorizedRequest('/users/me/progress/exercises/$exerciseId');

    return ExerciseStats.fromJson(data['stats']);
  }

  // GET /users/me/progress/muscles?from=&to=. Los grupos musculares entrenados entre dos fechas.
  // `from` entra y `to` no. Las fechas se calculan en hora local (periodRange) y se mandan en ISO UTC.
  static Future<PeriodMuscles> muscles(AuthProvider auth, PeriodRange range) async {
    final from = Uri.encodeQueryComponent(range.from.toUtc().toIso8601String());
    final to = Uri.encodeQueryComponent(range.to.toUtc().toIso8601String());
    final data = await auth.authorizedRequest('/users/me/progress/muscles?from=$from&to=$to');

    return PeriodMuscles.fromJson(data['muscles']);
  }

  // GET /users/me/progress/muscle-ranks. El rango de fuerza relativa de cada grupo muscular
  static Future<MuscleRanks> muscleRanks(AuthProvider auth) async {
    final data = await auth.authorizedRequest('/users/me/progress/muscle-ranks');

    return MuscleRanks.fromJson(data['ranks']);
  }

  // GET /users/me/achievements. Por cada ejercicio hecho: los hitos de peso conseguidos y el siguiente
  static Future<List<ExerciseAchievements>> achievements(AuthProvider auth) async {
    final data = await auth.authorizedRequest('/users/me/achievements');

    return [for (final item in (data['achievements'] as List? ?? [])) ExerciseAchievements.fromJson(item as Map<String, dynamic>)];
  }

  // GET /users/me/sessions/days?month=AAAA-MM. Los días (AAAA-MM-DD) de ese mes en los que el usuario entrenó
  static Future<Set<String>> trainedDays(AuthProvider auth, String month) async {
    final data = await auth.authorizedRequest('/users/me/sessions/days?month=$month');

    return {for (final day in (data['days'] as List? ?? [])) day as String};
  }

  // GET /users/me/sessions. Los entrenamientos realizados, del más reciente al más antiguo.
  // La API pagina: pedimos una página (page empieza en 1) y devolvemos la lista con sus metadatos.
  // limit=100 es el máximo que acepta el backend, para traer el menor número de páginas posible.
  static const sessionsPerPage = 100;

  static Future<SessionsPage> sessionsPage(AuthProvider auth, {int page = 1, int limit = sessionsPerPage}) async {
    final data = await auth.authorizedRequest('/users/me/sessions?page=$page&limit=$limit');

    return SessionsPage.fromJson(data);
  }

  // GET /users/me/workouts. Solo nos hace falta el nombre de cada rutina, por su id.
  // La API del entrenamiento solo manda el id de la rutina, no su nombre.
  static Future<Map<String, String>> workoutNames(AuthProvider auth) async {
    final data = await auth.authorizedRequest('/users/me/workouts');

    return {for (final w in data['workouts'] as List) w['_id'] as String: (w['name'] ?? '') as String};
  }
}

// Va pidiendo páginas de entrenamientos y las junta en una sola lista.
// La página siguiente es la que dice el backend (pagination.page + 1) y se para cuando el
// backend contesta que no hay más, así que no hay un contador propio que se pueda desincronizar.
class SessionsPager {
  SessionsPager(this.auth, {this.limit = ProgressService.sessionsPerPage});

  final AuthProvider auth;
  // Cuántos entrenamientos se piden en cada página
  final int limit;

  // Los entrenamientos juntados hasta ahora
  final _sessions = <TrainingSession>[];
  final _ids = <String>{};

  // Página que toca pedir. Empieza en 1 y pasa a null cuando ya no hay más
  int? _nextPage = 1;

  // Lista de solo lectura, para que nadie de fuera la modifique por su cuenta
  List<TrainingSession> get sessions => List.unmodifiable(_sessions);

  int? get nextPage => _nextPage;
  bool get hasMore => _nextPage != null;

  // Pide la página que toca y la junta con las que ya había.
  // Si el backend ya dijo que no hay más, no pide nada (la pantalla puede llamar sin miedo).
  Future<void> loadNext() async {
    final page = _nextPage;
    if (page == null) return;

    final result = await ProgressService.sessionsPage(auth, page: page, limit: limit);

    _merge(result.sessions);
    _nextPage = result.nextPage;
  }

  // Junta una página sin repetir sesiones. Una sesión puede venir en dos páginas seguidas:
  // si mientras el usuario baja se guarda un entrenamiento nuevo, las filas se desplazan
  // y la última de una página vuelve a salir la primera de la siguiente.
  // Se ordena del más reciente al más antiguo, como manda la API; el id desempata para que
  // dos entrenamientos empezados en el mismo segundo no bailen entre cargas.
  void _merge(List<TrainingSession> page) {
    for (final session in page) {
      if (_ids.add(session.id)) _sessions.add(session);
    }

    _sessions.sort((a, b) {
      final byDate = b.startedAt.compareTo(a.startedAt);
      return byDate != 0 ? byDate : b.id.compareTo(a.id);
    });
  }
}
