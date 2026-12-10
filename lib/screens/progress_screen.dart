import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:skeletonizer/skeletonizer.dart';

import '../models/progress.dart';
import '../providers/auth_provider.dart';
import '../services/http_client.dart';
import '../services/progress_service.dart';
import '../services/socket_service.dart';
import '../services/training_draft_store.dart';
import '../widgets/body_measurements_card.dart';
import '../widgets/body_weight_card.dart';
import '../widgets/exercise_stats_panel.dart';
import '../widgets/muscles_card.dart';
import '../widgets/progress_summary_card.dart';
import '../widgets/session_tile.dart';
import '../widgets/soreness_card.dart';
import '../widgets/state_view.dart';
import 'achievements_screen.dart';
import 'progress_photos_screen.dart';
import 'training_session_screen.dart';

// Datos de mentira. Solo sirven para dibujar el esqueleto mientras llegan los de verdad
final _fakeProgress = Progress(
  totalSessions: 0,
  trainedDays: [],
  exercises: [
    ProgressExercise(name: 'Nombre del ejercicio', timesDone: 1),
    ProgressExercise(name: 'Nombre del ejercicio', timesDone: 1),
  ],
);
// Tres entrenamientos en días distintos, para que el resumen tenga tres días entrenados
final _fakeSessions = [
  for (var day = 1; day <= 3; day++) TrainingSession(id: 'fake-$day', workoutId: null, startedAt: DateTime(2026, 1, day), exercises: []),
];

// Pestaña "Progreso": el resumen del usuario (entrenamientos, días y ejercicios)
// y la lista de entrenamientos realizados. Al tocar uno se ve su detalle.
class ProgressScreen extends StatefulWidget {
  const ProgressScreen({super.key});

  @override
  State<ProgressScreen> createState() => _ProgressScreenState();
}

class _ProgressScreenState extends State<ProgressScreen> {
  Progress? _progress;
  List<TrainingSession> _sessions = [];
  // Nombre de cada rutina por su id, para enseñar la rutina de cada entrenamiento
  Map<String, String> _workoutNames = {};
  String? _error;
  // La rutina elegida para filtrar la lista: null son todas, 'free' son los entrenamientos sin rutina
  String? _filter;

  // Historial paginado: pide las páginas al backend y las junta sin repetir ni perder sesiones
  SessionsPager? _pager;
  // true mientras se trae la página siguiente (para no pedirla dos veces a la vez)
  bool _loadingMore = false;
  // Error al traer más entrenamientos: se enseña junto al botón, sin tirar la lista que ya hay
  String? _loadMoreError;

  // Conexión en tiempo real: avisa cuando se guarda un entrenamiento nuevo
  final _socket = SocketService();

  @override
  void initState() {
    super.initState();
    _startRealtime();
  }

  @override
  void dispose() {
    // Al cerrar sesión se quita la pantalla principal y con ella esta pantalla: cerramos la conexión
    _socket.disconnect();
    super.dispose();
  }

  // Carga los datos y despues abre la conexion en tiempo real.
  // Esperamos a la primera carga porque si el token habia caducado, aqui se renueva
  // y asi el socket se conecta ya con un token que vale.
  Future<void> _startRealtime() async {
    final auth = context.read<AuthProvider>();

    await _load();
    if (!mounted) return;

    // Cuando llega un entrenamiento nuevo, volvemos a pedir el resumen y la lista
    _socket.connect(() => auth.token, _load);
  }

  // Pide el resumen, la primera página de entrenamientos y los nombres de las rutinas a la vez
  Future<void> _load() async {
    final auth = context.read<AuthProvider>();

    // Cada carga vuelve a empezar por la primera página: si refrescamos (o llega un entrenamiento
    // nuevo), la lista no puede quedarse a medias con lo que había antes
    final pager = SessionsPager(auth);

    try {
      final results = await Future.wait([
        ProgressService.progress(auth),
        pager.loadNext(),
        ProgressService.workoutNames(auth),
      ]);
      if (!mounted) return;

      setState(() {
        _progress = results[0] as Progress;
        _pager = pager;
        _sessions = pager.sessions;
        _workoutNames = results[2] as Map<String, String>;
        _loadingMore = false;
        _loadMoreError = null;
        _error = null;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _loadingMore = false;
        _error = e.message;
      });
    }
  }

  // Trae la página siguiente del historial. Qué página toca lo decide el backend: el paginador
  // usa su "pagination", así que aquí no hay ningún contador de páginas que se pueda desincronizar.
  Future<void> _loadMore() async {
    final pager = _pager;
    if (pager == null || _loadingMore || !pager.hasMore) return;

    setState(() {
      _loadingMore = true;
      _loadMoreError = null;
    });

    try {
      await pager.loadNext();
      // Si mientras tanto la pantalla se ha recargado, esta página ya no vale para la lista nueva
      if (!mounted || !identical(_pager, pager)) return;

      setState(() {
        _sessions = pager.sessions;
        _loadingMore = false;
      });
    } on ApiException catch (e) {
      if (!mounted || !identical(_pager, pager)) return;
      setState(() {
        _loadMoreError = e.message;
        _loadingMore = false;
      });
    }
  }

  // Empieza un entrenamiento vacío; si hay uno a medias, lo continúa en vez de pisarlo
  Future<void> _startWorkout() async {
    final userId = context.read<AuthProvider>().user?.id;
    final draft = userId == null ? null : await TrainingDraftStore.load(userId);
    if (!mounted) return;

    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => TrainingSessionScreen(draft: draft)));
  }

  // Clave de filtro de un entrenamiento: su rutina, o 'free' si no tiene
  String _filterKey(TrainingSession session) => session.workoutId ?? 'free';

  @override
  Widget build(BuildContext context) {
    final progress = _progress;
    final loading = progress == null;
    // Con datos de mentira mientras carga, y con los de verdad cuando llegan
    final sessions = loading ? _fakeSessions : _sessions;
    // Las rutinas que aparecen en el historial, para el selector. Si la elegida ya no está, se ven todas
    final filterKeys = {for (final session in sessions) _filterKey(session)}.toList();
    final filter = filterKeys.contains(_filter) ? _filter : null;
    final shown = filter == null ? sessions : sessions.where((s) => _filterKey(s) == filter).toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Progreso'),
        actions: [IconButton(icon: const Icon(Icons.refresh), tooltip: 'Actualizar', onPressed: _load)],
      ),
      body: _error != null
          ? Center(child: Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: StateView.error(message: _error, onRetry: _load)))
          // Mientras cargan se pintan datos de mentira, y Skeletonizer los deja como esqueleto
          : Skeletonizer(
              enabled: loading,
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  // Entrada a los logros de peso por ejercicio
                  if (progress != null) ...[
                    Card(
                      child: ListTile(
                        leading: const Icon(Icons.military_tech),
                        title: const Text('Logros'),
                        subtitle: const Text('Tus medallas por pesos clave en cada ejercicio'),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const AchievementsScreen())),
                      ),
                    ),
                    const SizedBox(height: 16),
                    // Entrada a las fotos de progreso
                    Card(
                      child: ListTile(
                        leading: const Icon(Icons.photo_library_outlined),
                        title: const Text('Fotos de progreso'),
                        subtitle: const Text('Sube tus fotos y mira cómo cambias'),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const ProgressPhotosScreen())),
                      ),
                    ),
                    const SizedBox(height: 16),
                  ],
                  // Arriba del todo: la racha, los récords y el volumen por semana
                  if (progress != null) ...[
                    ProgressSummaryCard(
                      // Si cambia el objetivo semanal se vuelve a pedir el resumen
                      key: ValueKey(context.select<AuthProvider, int?>((auth) => auth.user?.weeklyGoal)),
                      refreshKey: progress,
                      userId: context.read<AuthProvider>().user?.id,
                    ),
                    const SizedBox(height: 16),
                  ],
                  _buildSummary(progress ?? _fakeProgress, sessions),
                  // Los músculos: los trabajados esta semana o este mes, o cómo se recupera cada grupo, con un selector
                  // para ver una figura u otra en el mismo sitio. Se vuelve a pedir cuando se recarga el progreso
                  if (progress != null) ...[
                    const SizedBox(height: 16),
                    MusclesCard(refreshKey: progress),
                    // Las molestias anotadas en el último mes, con aviso si un grupo duele varios entrenamientos seguidos
                    const SizedBox(height: 16),
                    SorenessCard(sessions: sessions),
                  ],
                  // Récords y evolución del ejercicio que se elija. refreshKey cambia con cada recarga (por ejemplo
                  // al guardarse un entrenamiento nuevo), y entonces las estadísticas se vuelven a pedir
                  if (progress != null && progress.exercises.any((e) => e.id.isNotEmpty)) ...[
                    const SizedBox(height: 16),
                    ExerciseStatsPanel(exercises: progress.exercises.where((e) => e.id.isNotEmpty).toList(), refreshKey: progress),
                  ],
                  // El peso corporal: apuntar el de hoy y ver cómo cambia
                  if (progress != null) ...[
                    const SizedBox(height: 16),
                    const BodyWeightCard(),
                    const SizedBox(height: 16),
                    const BodyMeasurementsCard(),
                  ],
                  const SizedBox(height: 24),
                  const Text('Entrenamientos', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 8),
                  if (sessions.isEmpty)
                    StateView.empty(
                      icon: Icons.calendar_today_outlined,
                      title: 'Todavía no has entrenado',
                      message: 'Cuando termines un entreno, aparecerá aquí.',
                      actionLabel: 'Empezar entreno',
                      onAction: _startWorkout,
                    ),
                  if (!loading && filterKeys.length > 1)
                    DropdownButton<String?>(
                      isExpanded: true,
                      value: filter,
                      hint: const Text('Rutina'),
                      items: [
                        const DropdownMenuItem(value: null, child: Text('Todas las rutinas')),
                        for (final key in filterKeys)
                          DropdownMenuItem(
                            value: key,
                            child: Text(key == 'free' ? 'Entrenamiento libre' : (_workoutNames[key] ?? 'Rutina borrada')),
                          ),
                      ],
                      onChanged: (value) => setState(() => _filter = value),
                    ),
                  for (final session in shown)
                    SessionTile(session: session, workoutNames: _workoutNames, allSessions: _sessions),
                  // «Cargar más» solo aparece mientras el backend diga que hay más páginas
                  if (_pager?.hasMore ?? false) ...[
                    const SizedBox(height: 8),
                    if (_loadingMore)
                      // Mientras carga se dice qué está pasando, para que no parezca que se ha colgado
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 12),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)),
                            SizedBox(width: 8),
                            Text('Cargando más entrenamientos...'),
                          ],
                        ),
                      )
                    else ...[
                      if (_loadMoreError != null)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: Text(
                            _loadMoreError!,
                            textAlign: TextAlign.center,
                            style: TextStyle(color: Theme.of(context).colorScheme.error),
                          ),
                        ),
                      Center(
                        child: OutlinedButton(
                          onPressed: _loadMore,
                          child: Text(_loadMoreError == null
                              ? 'Cargar más entrenamientos'
                              : 'Reintentar'),
                        ),
                      ),
                    ],
                  ],
                ],
              ),
            ),
    );
  }

  // El resumen: número de entrenamientos, días entrenados y ejercicios hechos.
  // El total y los ejercicios vienen tal cual de GET /users/me/progress; los días entrenados
  // se calculan en local con las sesiones ya cargadas, para que el calendario y la lista de
  // abajo digan el mismo día (el backend los agrupa en UTC y una sesión de noche se iba al día
  // anterior). Si hay más páginas sin cargar, los días son los del historial cargado.
  Widget _buildSummary(Progress progress, List<TrainingSession> sessions) {
    final trainedDays = localTrainedDays(sessions);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('${progress.totalSessions}', style: const TextStyle(fontSize: 36, fontWeight: FontWeight.bold)),
            Text('entrenamientos', style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant)),
            const SizedBox(height: 16),
            const Text('Días que has entrenado', style: TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            if (trainedDays.isEmpty) const Text('Ninguno todavía'),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [for (final day in trainedDays) Chip(label: Text(formatDay(day)))],
            ),
            const SizedBox(height: 16),
            const Text('Ejercicios que has hecho', style: TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            if (progress.exercises.isEmpty) const Text('Ninguno todavía'),
            for (final exercise in progress.exercises)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 2),
                child: Row(
                  children: [
                    Expanded(child: Text(exercise.displayName())),
                    Text(exercise.timesDone == 1 ? '1 vez' : '${exercise.timesDone} veces'),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}
