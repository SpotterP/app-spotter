import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/meal.dart';
import '../models/pending_session.dart';
import '../models/period_muscles.dart';
import '../models/progress.dart';
import '../models/recovery.dart';
import '../models/workout.dart';
import '../providers/auth_provider.dart';
import '../services/home_widget_service.dart';
import '../services/http_client.dart';
import '../services/meal_service.dart';
import '../services/pending_session_store.dart';
import '../services/pending_session_sync.dart';
import '../services/progress_service.dart';
import '../services/training_draft_store.dart';
import '../services/usage_tracker.dart';
import '../services/workout_service.dart';
import '../theme/app_palette.dart';
import '../theme/app_theme.dart';
import '../widgets/chrome_card.dart';
import '../widgets/chrome_scaffold.dart';
import '../widgets/plan_week_strip.dart';
import '../widgets/readiness_card.dart';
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

  const TrainingScreen({super.key, this.reload = 0, this.onOpenPlan, this.onWorkoutsChanged, this.onSessionCompleted});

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
  DayMeals? _meals;
  PeriodMuscles? _muscles;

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

    _loadExtras();
  }

  // Publica en el widget de inicio la rutina que toca hoy (o ninguna). Si hay un entreno a medias,
  // el widget sigue enseñando el entreno en curso y no se pisa
  void _publishHomePlanned(List<Workout> workouts) {
    if (TrainingDraftStore.current.value != null) return;

    final todayKey = weekDays[_today.weekday - 1].$1;
    final todays = workouts.where((w) => w.days.contains(todayKey));
    unawaited(HomeWidgetService.publishPlanned(todays.isEmpty ? null : todays.first));
  }

  // La racha y la mascota, lo comido hoy y la recuperación, para las tarjetitas de debajo del objetivo semanal
  Future<void> _loadExtras() async {
    final auth = context.read<AuthProvider>();
    try {
      final summary = await ProgressService.summary(auth);
      if (mounted) setState(() => _summary = summary);
    } catch (_) {}
    try {
      final meals = await MealService.day(auth, dayKey(_today));
      if (mounted) setState(() => _meals = meals);
    } catch (_) {}
    try {
      final muscles = await ProgressService.muscles(auth, recoveryRange(_today));
      if (mounted) setState(() => _muscles = muscles);
    } catch (_) {}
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
      widget.onWorkoutsChanged?.call();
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

  // Elegir cualquier rutina para empezarla hoy, aunque no toque
  Future<void> _pickRoutine() async {
    final chosen = await showModalBottomSheet<Workout>(
      context: context,
      builder: (context) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            for (final w in _workouts ?? const <Workout>[])
              ListTile(
                title: Text(w.name),
                subtitle: Text(w.exercises.isEmpty ? 'Sin ejercicios todavía' : _exerciseCount(w)),
                enabled: w.exercises.isNotEmpty,
                onTap: () => Navigator.of(context).pop(w),
              ),
          ],
        ),
      ),
    );

    if (chosen != null && mounted) await _start(chosen);
  }

  static String _exerciseCount(Workout w) => '${w.exercises.length} ${w.exercises.length == 1 ? 'ejercicio' : 'ejercicios'}';

  Widget _section(String title) => Padding(
        padding: const EdgeInsets.only(top: 24, bottom: 10),
        child: Semantics(
          header: true,
          child: Text(title, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
        ),
      );

  Widget _quickAction({required IconData icon, required String label, required String tooltip, required VoidCallback? onPressed}) => Tooltip(
        message: tooltip,
        child: OutlinedButton.icon(
          style: OutlinedButton.styleFrom(minimumSize: const Size(48, 48)),
          onPressed: onPressed,
          icon: Icon(icon, size: 18),
          label: Text(label),
        ),
      );

  // Una sola línea con lo siguiente que toca: el calendario entero está en Plan
  Widget _nextWorkout(List<Workout> workouts) {
    final upcoming = upcomingWorkouts(workouts, _today);
    final next = upcoming.isEmpty ? null : upcoming.first;

    return ChromeCard(
      margin: const EdgeInsets.only(top: 8),
      child: ListTile(
        leading: const Icon(Icons.event_outlined),
        title: Text(next == null ? 'Aún no tienes entrenos asignados. Asígnalos en Plan.' : 'Próximo: ${next.workout.name}'),
        subtitle: next == null ? null : Text('${weekDays[next.date.weekday - 1].$2} ${next.date.day} · ${_exerciseCount(next.workout)}'),
        trailing: const Icon(Icons.chevron_right),
        onTap: widget.onOpenPlan,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthProvider>().user;
    final todayKey = weekDays[_today.weekday - 1].$1;
    final workouts = _workouts;
    final todays = (workouts ?? const <Workout>[]).where((w) => w.days.contains(todayKey));

    return ChromeScaffold(
      // Sin SafeArea exterior: en los iPhone con notch (padding.top 59) cortaba las
      // tarjetas a la mitad al hacer scroll y sumaba una banda muerta arriba. El inset
      // superior va al padding de la lista, así el contenido puede deslizar bajo el
      // notch con normalidad.
      body: ListView(
        padding: EdgeInsets.fromLTRB(16, MediaQuery.paddingOf(context).top + 12, 16, 16),
        children: [
            TrainingHeader(name: user?.name ?? '', avatarUrl: user?.avatarUrl, today: _today),
            const SizedBox(height: 16),
            for (final session in _pending) _buildPending(session),
            _section('Hoy'),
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
            _section('Tu semana'),
            WeekGoalCard(
              done: _trainedDays.where((d) => d.compareTo(dayKey(_monday)) >= 0 && d.compareTo(dayKey(DateTime(_monday.year, _monday.month, _monday.day + 6))) <= 0).length,
              goal: user?.weeklyGoal ?? 3,
              weeklyStreak: _summary?.weeklyStreak ?? 0,
              onChange: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const ProfileEditScreen())),
            ),
            _section('¿Cómo te encuentras hoy?'),
            // Aquí no hay series que ajustar: la propuesta de intensidad sale al entrenar.
            // Con un fallo o una subida pendiente a la vista se oculta, para no juntar dos botones Reintentar
            if (_error == null && _pending.isEmpty) ReadinessCard(key: ValueKey(widget.reload), canAdjust: false, onApply: (_) {}),
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(child: CaloriesTodayCard(eaten: _meals?.totalCalories, goal: user?.calorieGoal)),
                  const SizedBox(width: 12),
                  Expanded(child: RecoveryTodayCard(groups: groupsRecovery(_muscles, _today))),
                ],
              ),
            ),
            _section('Accesos rápidos'),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                if (workouts != null && workouts.isNotEmpty)
                  _quickAction(icon: Icons.play_arrow_outlined, label: 'Desde una rutina', tooltip: 'Empezar cualquiera de tus rutinas', onPressed: _pickRoutine),
                _quickAction(icon: Icons.description_outlined, label: 'Ver plantillas', tooltip: 'Copiar una rutina ya hecha', onPressed: _fromTemplate),
                _quickAction(icon: Icons.calendar_month_outlined, label: 'Mis rutinas', tooltip: 'Organizar rutinas y calendario en Plan', onPressed: widget.onOpenPlan),
              ],
            ),
            if (workouts != null && workouts.isNotEmpty) _nextWorkout(workouts),
        ],
      ),
    );
  }
}

// Tarjetita de calorías de hoy: lo comido de lo que toca, con barra; sin objetivo invita a ponerlo
class CaloriesTodayCard extends StatelessWidget {
  final int? eaten;
  final int? goal;

  const CaloriesTodayCard({super.key, this.eaten, this.goal});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return ChromeCard(
      radius: 18,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // La etiqueta en MAYÚSCULAS con aire, y debajo la cifra grande en Spotter Display
            Text('CALORÍAS HOY', style: AppTheme.label(context, size: 9.5)),
            const SizedBox(height: 6),
            if (goal == null)
              Text('Pon tu objetivo de kcal en el perfil', style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant))
            else ...[
              // La cifra de kcal, en Spotter Display y con el tracking apretado
              Text('${eaten ?? 0} / $goal', style: AppTheme.figure(context, size: 22)),
              const SizedBox(height: 8),
              ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(
                  value: goal == 0 ? 0 : ((eaten ?? 0) / goal!).clamp(0.0, 1.0),
                  minHeight: 6,
                  backgroundColor: scheme.surfaceContainerHighest,
                  valueColor: AlwaysStoppedAnimation(scheme.primary),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

// Tarjetita de recuperación en Entrenar: resume qué grupos están listos y cuáles siguen cargados
class RecoveryTodayCard extends StatelessWidget {
  final List<GroupRecovery> groups;

  const RecoveryTodayCard({super.key, required this.groups});

  static const _feminine = {'LEGS', 'BACK'};

  static String _label(GroupRecovery g) {
    final name = categoryNames[g.category] ?? g.category;
    final fem = _feminine.contains(g.category);
    final status = switch (g.state) {
      RecoveryState.recovered => fem ? 'lista' : 'listo',
      RecoveryState.loaded => fem ? 'cargada' : 'cargado',
      RecoveryState.almost => 'casi',
      RecoveryState.noData => 'sin datos',
    };
    return '$name: $status';
  }

  static Color _dotColor(RecoveryState state, ThemeData theme) {
    final palette = theme.extension<AppPalette>() ?? AppPalette.ofTheme(VisualTheme.cromo, theme.brightness);
    final dark = theme.brightness == Brightness.dark;
    return switch (state) {
      RecoveryState.recovered => palette.success,
      RecoveryState.loaded => theme.colorScheme.error,
      // En claro el naranja de la figura no contrasta sobre blanco: va el dorado oscuro
      RecoveryState.almost => dark ? palette.figureRecovery[1] : palette.accentText,
      RecoveryState.noData => theme.colorScheme.outlineVariant,
    };
  }

  // Saca hasta dos grupos con datos: primero uno listo y uno cargado si existen, o los dos primeros activos
  List<GroupRecovery> _highlights() {
    final active = groups.where((g) => g.state != RecoveryState.noData).toList();
    if (active.length <= 2) return active;

    final recovered = active.where((g) => g.state == RecoveryState.recovered).firstOrNull;
    final loaded = active.where((g) => g.state == RecoveryState.loaded).firstOrNull;
    final picked = <GroupRecovery>[
      if (recovered != null) recovered,
      if (loaded != null) loaded,
    ];
    for (final g in active) {
      if (picked.length >= 2) break;
      if (!picked.contains(g)) picked.add(g);
    }
    return picked;
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final items = _highlights();

    return ChromeCard(
      radius: 18,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('RECUPERACIÓN', style: AppTheme.label(context, size: 9.5)),
            const SizedBox(height: 8),
            if (items.isEmpty)
              Text('Sin entrenos esta semana', style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant))
            else
              for (var i = 0; i < items.length; i++) ...[
                if (i > 0) const ChromeHairline(),
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 5),
                  child: Row(
                    children: [
                      Container(
                        width: 8,
                        height: 8,
                        decoration: BoxDecoration(color: _dotColor(items[i].state, Theme.of(context)), shape: BoxShape.circle),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          _label(items[i]),
                          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
          ],
        ),
      ),
    );
  }
}
