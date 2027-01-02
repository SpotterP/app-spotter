import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/pending_session.dart';
import '../models/progress.dart';
import '../models/training_draft.dart';
import '../models/workout.dart';
import '../providers/auth_provider.dart';
import '../services/home_widget_service.dart';
import '../services/http_client.dart';
import '../services/pending_session_store.dart';
import '../services/pending_session_sync.dart';
import '../services/progress_service.dart';
import '../services/training_draft_store.dart';
import '../services/usage_tracker.dart';
import '../services/workout_service.dart';
import '../theme/app_palette.dart';
import '../widgets/chrome_card.dart';
import '../widgets/chrome_scaffold.dart';
import '../widgets/home/home_states.dart';
import '../widgets/home/mood_card.dart';
import '../widgets/routine_dialogs.dart';
import '../widgets/state_view.dart';
import '../widgets/today_card.dart';
import '../widgets/trained_month.dart';
import '../widgets/training_header.dart';
import '../widgets/upcoming_workouts_card.dart';
import '../widgets/week_goal_card.dart';
import '../utils/meal_math.dart';
import 'pet_growth_screen.dart';
import 'pet_screen.dart';
import 'profile_edit_screen.dart';
import 'routine_edit_screen.dart';
import 'template_picker_screen.dart';
import 'training_session_screen.dart';

// Pestaña "Entrenar": qué hacer hoy. Arriba la rutina asignada a hoy (o el entrenamiento vacío), luego la semana,
// cómo está Marta y los accesos rápidos. El calendario y las rutinas se organizan en Plan.
// Si hay un entrenamiento a medias sale en la barra de abajo (TrainingBar), y antes de empezar otro se avisa.
// También enseña los entrenamientos terminados sin red que aún no están en el servidor, y los va subiendo solos:
// al abrir la pestaña, al volver a la app y cada medio minuto mientras haya alguno esperando.
class TrainingScreen extends StatefulWidget {
  // Sube cuando hay un cambio de datos que afecta a esta pestaña (rutinas creadas o
  // entrenos terminados en otras pestañas): al cambiar se piden de nuevo las rutinas
  final int reload;
  // Se llama al pulsar "Mis rutinas" o el próximo entreno (la barra de abajo pasa a Plan)
  final VoidCallback? onOpenPlan;
  // Se avisa cuando aquí se crean o cambian rutinas (Plan se refresca en silencio)
  final VoidCallback? onWorkoutsChanged;
  // Se avisa cuando se termina un entrenamiento: cambian los días entrenados y las cifras
  final VoidCallback? onSessionCompleted;

  // Si es la pestaña que se está viendo (la app las tiene todas vivas a la vez)
  final bool visible;

  const TrainingScreen({super.key, this.visible = true, this.reload = 0, this.onOpenPlan, this.onWorkoutsChanged, this.onSessionCompleted});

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
  ProgressSummary? _summary;
  // Para no abrir dos veces la celebración de la mascota
  bool _celebrating = false;

  late final DateTime _today = DateTime.now();
  // El lunes de la semana de hoy
  late final DateTime _monday = DateTime(_today.year, _today.month, _today.day - (_today.weekday - 1));

  @override
  void didUpdateWidget(TrainingScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.reload != widget.reload) _loadPlan();
    // Se crece la primera vez que se vuelve a mirar Entrenar
    if (widget.visible && !oldWidget.visible) unawaited(_celebrateGrowth());
  }

  // Pide las rutinas y los días entrenados de la semana. Si fallan las rutinas se avisa (no se puede saber qué toca hoy);
  // si fallan los días, el objetivo sale a cero
  Future<void> _loadPlan() async {
    final auth = context.read<AuthProvider>();
    if (_error != null) setState(() => _error = null);

    try {
      final workouts = await WorkoutService.myWorkouts(auth);
      if (mounted) {
        setState(() => _workouts = workouts);
        _publishHomePlanned(workouts);
      }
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

    // Con la sesión caducada la pantalla ya no está, y no hay contexto que leer
    if (mounted) _loadExtras();
  }

  // Publica en el widget de inicio la rutina que toca hoy (o ninguna). Si hay un entreno a medias,
  // el widget sigue enseñando el entreno en curso y no se pisa
  void _publishHomePlanned(List<Workout> workouts) {
    if (TrainingDraftStore.current.value != null) return;

    final todayKey = weekDays[_today.weekday - 1].$1;
    final todays = workouts.where((w) => w.days.contains(todayKey));
    unawaited(HomeWidgetService.publishPlanned(todays.isEmpty ? null : todays.first));
  }

  // La racha, para la frase de la mascota
  Future<void> _loadExtras() async {
    final auth = context.read<AuthProvider>();
    try {
      final summary = await ProgressService.summary(auth);
      if (!mounted) return;
      setState(() => _summary = summary);
      await _celebrateGrowth();
    } catch (_) {}
  }

  // Si la mascota ha crecido se enseña, solo cuando Entrenar es lo que se ve
  Future<void> _celebrateGrowth() async {
    final summary = _summary;
    if (summary == null || _celebrating || !widget.visible || !(ModalRoute.of(context)?.isCurrent ?? true)) return;
    _celebrating = true;
    await showPetGrowthIfNeeded(context, summary: summary, userId: context.read<AuthProvider>().user?.id);
    _celebrating = false;
  }

  void _openPet(ProgressSummary summary) {
    final userId = context.read<AuthProvider>().user?.id;
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => PetScreen(summary: summary, userId: userId)));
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
      UsageTracker.instance.workoutDiscarded();
      await TrainingDraftStore.clear();
      return true;
    }
    if (choice == 'continue' && mounted) {
      await Navigator.of(context).push(MaterialPageRoute(builder: (_) => TrainingSessionScreen(draft: draft)));
      // El entreno puede haber terminado: se repiten los datos propios y se avisa a las demás pestañas
      if (mounted) {
        await _loadPlan();
        widget.onSessionCompleted?.call();
      }
    }
    return false;
  }

  // Abre un entrenamiento: con la rutina elegida, o vacío si es null
  Future<void> _start(Workout? workout) async {
    final userId = context.read<AuthProvider>().user?.id;
    if (!await _freeToStart(userId) || !mounted) return;

    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => TrainingSessionScreen(workout: workout)));
    // El entreno puede haber terminado: se repiten los datos propios y se avisa a las demás pestañas
    if (mounted) {
      await _loadPlan();
      widget.onSessionCompleted?.call();
    }
  }

  // Un entrenamiento terminado que aún no está en el servidor: o espera a la red, o el servidor lo ha rechazado
  Widget _buildPending(PendingSession session) {
    final rejected = session.error != null;

    return ChromeCard(
      margin: const EdgeInsets.only(bottom: 16),
      // Banda amarilla tenue: la chapa del tema, teñida del amarillo del aviso
      tint: Theme.of(context).colorScheme.primary.withValues(alpha: 0.14),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(rejected ? 'Entrenamiento rechazado por el servidor' : 'Entrenamiento pendiente de subir', style: const TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 4),
            Text('${session.workoutName ?? 'Entrenamiento libre'}, ${formatDate(session.startedAt)} a las ${formatTime(session.startedAt)}'),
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

  // Pide el nombre y crea la rutina (POST /users/me/workouts); luego abre su editor para añadirle
  // ejercicios y días, en vez de dejarla a cero en la lista (#353)
  Future<void> _createRoutine() async {
    final name = await askRoutineName(context);
    if (name == null || !mounted) return;

    final auth = context.read<AuthProvider>();
    final antes = {for (final w in _workouts ?? const <Workout>[]) w.id};
    try {
      await WorkoutService.createMyWorkout(auth, name);
      await _loadPlan();
      if (!mounted) return;
      widget.onWorkoutsChanged?.call();
      // La rutina nueva, para abrirla en el editor
      final nueva = (_workouts ?? const <Workout>[]).where((w) => !antes.contains(w.id)).toList();
      if (nueva.isEmpty) return;
      await _editRoutine(nueva.first);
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
    widget.onWorkoutsChanged?.call();
  }

  // "Entrenar otra cosa": cualquier rutina, una plantilla o un entreno vacío
  // La de hoy ya tiene su botón "Empezar": aquí van las demás
  Future<void> _other({Workout? except}) async {
    final choice = await askOtherWorkout(context, [for (final w in _workouts ?? const <Workout>[]) if (w.id != except?.id) w]);
    if (choice == null || !mounted) return;
    if (choice.templates) {
      await _fromTemplate();
    } else {
      await _start(choice.workout);
    }
  }

  // Vuelve al entreno a medias
  Future<void> _resume(TrainingDraft draft) async {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => TrainingSessionScreen(draft: draft)));
    if (mounted) {
      await _loadPlan();
      widget.onSessionCompleted?.call();
    }
  }

  // La rutina de hoy aún no tiene ejercicios: se abre para añadirlos
  Future<void> _editRoutine(Workout workout) async {
    final start = await Navigator.of(context).push<Workout>(MaterialPageRoute(builder: (_) => RoutineEditScreen(workoutId: workout.id)));
    if (!mounted) return;
    await _loadPlan();
    widget.onWorkoutsChanged?.call();
    // Allí se ha pulsado "Empezar"
    if (start != null && mounted) await _start(start);
  }

  // Lo siguiente que hay planeado, en una frase
  String _nextText(List<Workout> workouts) {
    final upcoming = upcomingWorkouts(workouts, _today);
    if (upcoming.isEmpty) return 'No tienes entrenos asignados. Asígnalos en Plan.';

    final next = upcoming.first;
    final tomorrow = DateTime(_today.year, _today.month, _today.day + 1);
    final day = next.date == tomorrow ? 'Mañana' : 'El ${weekDays[next.date.weekday - 1].$2.toLowerCase()}';
    return '$day toca ${next.workout.name}.';
  }

  // El bloque de arriba según cómo esté el día
  Widget _hero(TrainingDraft? draft, List<Workout>? workouts, Workout? todays, bool doneToday) {
    final running = draft == null ? null : RunningCard(draft: draft, onResume: () => _resume(draft));
    // Mientras no se sepa qué toca hoy no se dice que no toca nada: carga, o el error con Reintentar
    if (workouts == null) return running ?? _planStatus();
    if (workouts.isEmpty && running == null) return FirstRoutineCard(onTemplates: _fromTemplate, onCreate: _createRoutine, onEmpty: () => _start(null));

    final other = Align(
      alignment: Alignment.centerLeft,
      child: TextButton.icon(
        style: TextButton.styleFrom(minimumSize: const Size(48, 48), foregroundColor: context.palette.accentText),
        onPressed: () => _other(except: doneToday || running != null ? null : todays),
        iconAlignment: IconAlignment.end,
        icon: const Icon(Icons.chevron_right),
        label: Text(doneToday ? 'Entrenar otra vez' : 'Entrenar otra cosa'),
      ),
    );

    // Con un entreno a medias se puede pedir otro: antes avisa de que ya hay uno
    if (running != null) {
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [running, other]);
    }
    if (doneToday) {
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [DoneTodayCard(nextText: _nextText(workouts)), other]);
    }
    if (todays == null) {
      return TodayCard(
        workout: null,
        onStart: _start,
        nextText: _nextText(workouts),
        onTrainAnyway: _other,
        mascot: RestingPet(weeklyStreak: _summary?.weeklyStreak ?? 0),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TodayCard(workout: todays, onStart: _start, onAddExercises: () => _editRoutine(todays)),
        other,
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthProvider>().user;
    final todayKey = weekDays[_today.weekday - 1].$1;
    final workouts = _workouts;
    final todays = (workouts ?? const <Workout>[]).where((w) => w.days.contains(todayKey));

    final doneToday = _trainedDays.contains(dayKey(_today));
    final sunday = DateTime(_monday.year, _monday.month, _monday.day + 6);

    return ChromeScaffold(
      // Sin SafeArea exterior: en los iPhone con notch cortaba las tarjetas al hacer scroll. El inset
      // superior va al padding de la lista
      body: ValueListenableBuilder<TrainingDraft?>(
        valueListenable: TrainingDraftStore.current,
        builder: (context, current, _) {
          final draft = current != null && current.userId == user?.id ? current : null;
          // El ánimo y el sueño van justo debajo del entreno de hoy, y al final el resto de días.
          // Con un fallo o una subida pendiente a la vista se ocultan, para no juntar dos botones Reintentar
          final showMood = draft == null && _error == null && _pending.isEmpty;
          final moodFirst = (workouts != null && workouts.isEmpty) || (todays.isNotEmpty && !doneToday);
          // Aquí no hay series que ajustar: la propuesta de intensidad sale al entrenar
          final mood = MoodCard(key: ValueKey(widget.reload), weeklyStreak: _summary?.weeklyStreak ?? 0);

          return ListView(
            padding: EdgeInsets.fromLTRB(16, MediaQuery.paddingOf(context).top + 12, 16, 16),
            children: [
              TrainingHeader(name: user?.name ?? '', today: _today),
              const SizedBox(height: 16),
              for (final session in _pending) _buildPending(session),
              _hero(draft, workouts, todays.isEmpty ? null : todays.first, doneToday),
              if (showMood && moodFirst) mood,
              WeekGoalCard(
                done: _trainedDays.where((d) => d.compareTo(dayKey(_monday)) >= 0 && d.compareTo(dayKey(sunday)) <= 0).length,
                goal: user?.weeklyGoal ?? 3,
                weeklyStreak: _summary?.weeklyStreak ?? 0,
                monday: _monday,
                trained: _trainedDays,
                planned: {
                  for (var i = 0; i < weekDays.length; i++)
                    if ((workouts ?? const <Workout>[]).any((w) => w.days.contains(weekDays[i].$1))) i + 1,
                },
                onChange: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const ProfileEditScreen())),
                onOpenPet: _summary == null ? null : () => _openPet(_summary!),
              ),
              if (showMood && !moodFirst) mood,
            ],
          );
        },
      ),
    );
  }
}
