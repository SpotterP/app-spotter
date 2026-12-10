import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/pending_session.dart';
import '../models/progress.dart';
import '../models/workout.dart';
import '../providers/auth_provider.dart';
import '../services/http_client.dart';
import '../services/pending_session_store.dart';
import '../services/pending_session_sync.dart';
import '../services/progress_service.dart';
import '../services/training_draft_store.dart';
import '../services/workout_service.dart';
import '../widgets/plan_week_strip.dart';
import '../widgets/routine_dialogs.dart';
import '../widgets/state_view.dart';
import '../widgets/today_card.dart';
import '../widgets/trained_month.dart';
import '../widgets/training_header.dart';
import '../widgets/upcoming_workouts_card.dart';
import '../widgets/week_goal_card.dart';
import 'profile_edit_screen.dart';
import 'template_picker_screen.dart';
import 'training_session_screen.dart';

// Pestaña "Entrenar": la tarjeta "Hoy toca" con la rutina asignada a hoy (o el entrenamiento vacío si no hay),
// el objetivo de la semana y los próximos entrenos. Las rutinas se gestionan en Plan.
// Si hay un entrenamiento a medias sale en la barra de abajo (TrainingBar), y antes de empezar otro se avisa.
// También enseña los entrenamientos terminados sin red que aún no están en el servidor, y los va subiendo solos:
// al abrir la pestaña, al volver a la app y cada medio minuto mientras haya alguno esperando.
class TrainingScreen extends StatefulWidget {
  // Cuántas veces se ha vuelto a la pestaña: al cambiar se piden de nuevo las rutinas
  final int reload;
  // Se llama al pulsar "Ver plan" (la barra de abajo pasa a Plan)
  final VoidCallback? onOpenPlan;

  const TrainingScreen({super.key, this.reload = 0, this.onOpenPlan});

  @override
  State<TrainingScreen> createState() => _TrainingScreenState();
}

class _TrainingScreenState extends State<TrainingScreen> with WidgetsBindingObserver {
  // Los entrenamientos terminados que esperan para subirse
  List<PendingSession> _pending = [];
  // Cada cuánto se reintenta la subida mientras haya alguno esperando
  Timer? _retryTimer;
  // true mientras se está subiendo, para no lanzar dos subidas a la vez
  bool _syncing = false;
  // Las rutinas del usuario: null mientras llegan por primera vez (o si la petición ha fallado, con _error)
  List<Workout>? _workouts;
  String? _error;
  // Los días entrenados de esta semana (AAAA-MM-DD)
  Set<String> _trainedDays = {};

  late final DateTime _today = DateTime.now();
  // El lunes de la semana de hoy
  late final DateTime _monday = DateTime(_today.year, _today.month, _today.day - (_today.weekday - 1));

  @override
  void didUpdateWidget(TrainingScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.reload != widget.reload) _loadPlan();
  }

  // Pide las rutinas y los días entrenados de la semana. Si fallan las rutinas se avisa (no se puede saber qué toca hoy);
  // si fallan los días, el objetivo sale a cero
  Future<void> _loadPlan() async {
    final auth = context.read<AuthProvider>();
    if (_error != null) setState(() => _error = null);

    try {
      final workouts = await WorkoutService.myWorkouts(auth);
      if (mounted) setState(() => _workouts = workouts);
    } on ApiException catch (e) {
      // Si ya había rutinas de antes se dejan; si no, sale el error con Reintentar
      if (mounted && _workouts == null) setState(() => _error = e.message);
    }

    // Si la semana empieza en un mes y acaba en otro, son dos peticiones
    final sunday = DateTime(_monday.year, _monday.month, _monday.day + 6);
    try {
      final days = <String>{};
      for (final month in {monthKey(_monday), monthKey(sunday)}) {
        days.addAll(await ProgressService.trainedDays(auth, month));
      }
      if (mounted) setState(() => _trainedDays = days);
    } on ApiException {
      // Sin los días, el objetivo sale a cero
    }
  }

  @override
  void initState() {
    super.initState();
    _loadPlan();
    WidgetsBinding.instance.addObserver(this);
    // La subida enseña un aviso (ScaffoldMessenger), y eso no se puede pedir dentro de initState: se hace al acabar de pintar
    WidgetsBinding.instance.addPostFrameCallback((_) => _sync());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _retryTimer?.cancel();
    super.dispose();
  }

  // Al volver a la app (por ejemplo, tras recuperar la cobertura) se intenta subir lo pendiente
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _sync();
  }

  // Lee los pendientes y deja el reintento automático puesto solo si hay alguno que esperar
  // (uno rechazado por el servidor no se reintenta solo)
  Future<void> _loadPending() async {
    final userId = context.read<AuthProvider>().user?.id;
    if (userId == null) return;

    final pending = await PendingSessionStore.list(userId);
    if (!mounted) return;
    setState(() => _pending = pending);

    final waiting = pending.any((p) => p.error == null);
    if (waiting && _retryTimer == null) {
      _retryTimer = Timer.periodic(const Duration(seconds: 30), (_) => _sync());
    } else if (!waiting) {
      _retryTimer?.cancel();
      _retryTimer = null;
    }
  }

  // Intenta subir los pendientes y avisa de los que se han subido
  Future<void> _sync() async {
    if (_syncing) return;
    _syncing = true;

    final auth = context.read<AuthProvider>();
    final messenger = ScaffoldMessenger.of(context);
    try {
      final result = await PendingSessionSync.syncAll(auth);
      if (result.uploaded > 0) {
        messenger.showSnackBar(SnackBar(content: Text(result.uploaded == 1 ? 'Entrenamiento subido' : '${result.uploaded} entrenamientos subidos')));
      }
    } finally {
      _syncing = false;
    }
    await _loadPending();
  }

  // Quita el error de un rechazado y lo vuelve a intentar
  Future<void> _retryPending(PendingSession session) async {
    session.error = null;
    await PendingSessionStore.add(session);
    await _sync();
  }

  // Pide confirmación y, si el usuario acepta, borra el entreno pendiente
  Future<void> _discardPending(PendingSession session) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Descartar entrenamiento'),
        content: const Text('Se perderá este entrenamiento, que no se ha subido. ¿Seguro?'),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(false), child: const Text('Volver')),
          TextButton(onPressed: () => Navigator.of(context).pop(true), child: const Text('Descartar')),
        ],
      ),
    );

    if (confirmed != true) return;
    await PendingSessionStore.remove(session);
    await _loadPending();
  }

  // Con un entreno a medias no se puede empezar otro sin decidir qué hacer con él.
  // Devuelve true si se puede seguir (no había ninguno o se ha descartado)
  Future<bool> _freeToStart(String? userId) async {
    if (userId == null) return true;

    final draft = await TrainingDraftStore.load(userId);
    if (draft == null) return true;
    if (!mounted) return false;

    final choice = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Ya tienes un entrenamiento en curso'),
        content: Text(draft.workoutName ?? 'Entrenamiento libre'),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop('discard'), child: const Text('Descartar y empezar otro')),
          FilledButton(onPressed: () => Navigator.of(context).pop('continue'), child: const Text('Continuar')),
        ],
      ),
    );

    if (choice == 'discard') {
      await TrainingDraftStore.clear();
      return true;
    }
    if (choice == 'continue' && mounted) {
      await Navigator.of(context).push(MaterialPageRoute(builder: (_) => TrainingSessionScreen(draft: draft)));
    }
    return false;
  }

  // Abre un entrenamiento: con la rutina elegida, o vacío si es null
  Future<void> _start(Workout? workout) async {
    final userId = context.read<AuthProvider>().user?.id;
    if (!await _freeToStart(userId) || !mounted) return;

    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => TrainingSessionScreen(workout: workout)));
  }

  // Un entrenamiento terminado que aún no está en el servidor: o espera a la red, o el servidor lo ha rechazado
  Widget _buildPending(PendingSession session) {
    final rejected = session.error != null;

    return Card(
      margin: const EdgeInsets.only(bottom: 16),
      // Banda amarilla tenue
      color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.14),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(rejected ? 'Entrenamiento rechazado por el servidor' : 'Entrenamiento pendiente de subir', style: const TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 4),
            Text('${session.workoutName ?? 'Entrenamiento libre'} · ${formatDate(session.startedAt)} a las ${formatTime(session.startedAt)}'),
            const SizedBox(height: 4),
            Text(rejected ? session.error! : 'Se subirá cuando vuelva la red'),
            const SizedBox(height: 8),
            Row(
              children: [
                FilledButton(onPressed: () => rejected ? _retryPending(session) : _sync(), child: Text(rejected ? 'Reintentar' : 'Subir ahora')),
                const SizedBox(width: 8),
                if (rejected) TextButton(onPressed: () => _discardPending(session), child: const Text('Descartar')),
              ],
            ),
          ],
        ),
      ),
    );
  }

  // El hueco de Hoy toca y Próximos entrenos mientras no hay rutinas: cargando, o el error con Reintentar
  Widget _planStatus() => _error == null ? const StateView.loading() : StateView.error(message: _error, onRetry: _loadPlan);

  // Pide el nombre y crea la rutina (POST /users/me/workouts); luego recarga
  Future<void> _createRoutine() async {
    final name = await askRoutineName(context);
    if (name == null || !mounted) return;

    final auth = context.read<AuthProvider>();
    try {
      await WorkoutService.createMyWorkout(auth, name);
      await _loadPlan();
    } on ApiException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  // Abre las plantillas; si se copia una, se avisa y se recarga
  Future<void> _fromTemplate() async {
    final workout = await Navigator.of(context).push<Workout>(MaterialPageRoute(builder: (_) => const TemplatePickerScreen()));
    if (workout == null || !mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('«${workout.name}» copiada a tus rutinas')));
    await _loadPlan();
  }

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthProvider>().user;
    final todayKey = weekDays[_today.weekday - 1].$1;
    final workouts = _workouts;
    final todays = (workouts ?? const <Workout>[]).where((w) => w.days.contains(todayKey));

    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            TrainingHeader(name: user?.name ?? '', avatarUrl: user?.avatarUrl, today: _today),
            const SizedBox(height: 16),
            for (final session in _pending) _buildPending(session),
            // Mientras no se sepa qué toca hoy no se dice que no toca nada: carga, o el error con Reintentar
            if (workouts == null) _planStatus(),
            if (workouts != null && workouts.isEmpty)
              StateView.empty(
                icon: Icons.fitness_center,
                title: 'Aún no tienes rutinas',
                message: 'Crea la primera o copia una plantilla.',
                actionLabel: 'Nueva rutina',
                onAction: _createRoutine,
                secondaryLabel: 'Desde plantilla',
                onSecondary: _fromTemplate,
              ),
            // Sin rutinas el entrenamiento vacío sigue a mano, bajo el estado vacío
            if (workouts != null && workouts.isEmpty) Center(child: TextButton(onPressed: () => _start(null), child: const Text('Empezar entrenamiento vacío'))),
            if (workouts != null && workouts.isNotEmpty) TodayCard(workout: todays.isEmpty ? null : todays.first, onStart: _start),
            const SizedBox(height: 16),
            WeekGoalCard(
              done: _trainedDays.where((d) => d.compareTo(dayKey(_monday)) >= 0 && d.compareTo(dayKey(DateTime(_monday.year, _monday.month, _monday.day + 6))) <= 0).length,
              goal: user?.weeklyGoal ?? 3,
              onChange: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const ProfileEditScreen())),
            ),
            if (workouts != null && workouts.isNotEmpty) ...[
              const SizedBox(height: 16),
              UpcomingWorkoutsCard(upcoming: upcomingWorkouts(workouts, _today), onOpenPlan: widget.onOpenPlan),
            ],
          ],
        ),
      ),
    );
  }
}
