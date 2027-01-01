import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:skeletonizer/skeletonizer.dart';

import '../models/progress.dart';
import '../models/workout.dart';
import '../providers/auth_provider.dart';
import '../services/http_client.dart';
import '../services/local_reminder_notifier.dart';
import '../services/progress_service.dart';
import '../services/reminder_service.dart';
import '../services/training_draft_store.dart';
import '../services/usage_tracker.dart';
import '../services/workout_service.dart';
import '../widgets/kit/kit.dart';
import '../widgets/plan/day_sheet.dart';
import '../widgets/plan/routine_grid.dart';
import '../widgets/plan/routine_info.dart';
import '../widgets/plan/week_list.dart';
import '../widgets/trained_month.dart' show monthKey;
import '../widgets/routine_dialogs.dart';
import '../widgets/state_view.dart';
import 'routine_edit_screen.dart';
import 'session_detail_screen.dart';
import 'template_picker_screen.dart';
import 'training_session_screen.dart';

// Rutinas de mentira para dibujar el esqueleto mientras llegan las de verdad
final _fakeWorkouts = List.generate(2, (i) => Workout(id: 'fake-$i', name: 'Rutina', days: [weekDays[i * 2].$1], exercises: []));

enum _PlanView { week, routines }

// Pestaña "Plan". Semana: los siete días con su rutina (los hechos marcados y hoy destacado); tocar un
// día abre su hoja para ponerla, cambiarla, quitarla, empezarla o verla. Rutinas: la rejilla de las
// rutinas, desde donde se abren y se crean. Los días se guardan en el campo days de cada rutina.
class PlanScreen extends StatefulWidget {
  // El recordatorio de entreno, para que siga los días que cambien aquí. Por defecto usa los avisos del móvil
  final ReminderService? reminders;
  // Sube cuando hay un cambio de datos que afecta a esta pestaña: al cambiar se vuelven a pedir las rutinas
  final int reload;
  // Se avisa cuando aquí se crean, cambian o borran rutinas (Entrenar se refresca en silencio)
  final VoidCallback? onWorkoutsChanged;
  // Se avisa cuando se termina un entrenamiento: cambian los días entrenados y las cifras
  final VoidCallback? onSessionCompleted;
  // "Ver semanas anteriores": el historial vive en Progreso
  final VoidCallback? onOpenHistory;

  const PlanScreen({super.key, this.reminders, this.reload = 0, this.onWorkoutsChanged, this.onSessionCompleted, this.onOpenHistory});

  @override
  State<PlanScreen> createState() => _PlanScreenState();
}

class _PlanScreenState extends State<PlanScreen> {
  List<Workout>? _workouts;
  String? _error;
  // Los días entrenados de esta semana (AAAA-MM-DD) y los últimos entrenos, para saber qué se hizo
  Set<String> _trainedDays = {};
  List<TrainingSession> _sessions = [];
  _PlanView _view = _PlanView.week;
  bool _creating = false;

  // El lunes de la semana de hoy
  late final DateTime _today = DateTime.now();
  late final DateTime _monday = DateTime(_today.year, _today.month, _today.day - (_today.weekday - 1));

  @override
  void initState() {
    super.initState();
    _load();
    _loadDone();
  }

  @override
  void didUpdateWidget(PlanScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.reload != widget.reload) {
      _load();
      _loadDone();
    }
  }

  // Pide las rutinas a la API (GET /users/me/workouts) y reprograma el recordatorio con sus días
  Future<void> _load() async {
    final auth = context.read<AuthProvider>();

    try {
      final workouts = await WorkoutService.myWorkouts(auth);
      if (!mounted) return;
      setState(() {
        _workouts = workouts;
        _error = null;
      });
      (widget.reminders ?? ReminderService(LocalReminderNotifier())).sync(workouts);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _error = e.message);
    }
  }

  // Los días entrenados de la semana (si empieza en un mes y acaba en otro son dos peticiones) y los
  // entrenos. Si fallan, la semana se ve igual, sin marcas o sin los minutos
  Future<void> _loadDone() async {
    final auth = context.read<AuthProvider>();
    final sunday = DateTime(_monday.year, _monday.month, _monday.day + 6);

    try {
      final days = <String>{};
      for (final month in {monthKey(_monday), monthKey(sunday)}) {
        days.addAll(await ProgressService.trainedDays(auth, month));
      }
      if (!mounted) return;
      setState(() => _trainedDays = days);
    } on ApiException {
      // Sin los días entrenados no hay marcas
    }

    try {
      final page = await ProgressService.sessionsPage(auth);
      if (mounted) setState(() => _sessions = page.sessions);
    } catch (_) {
      // Sin los entrenos el día hecho dice solo "Hecho"
    }
  }

  void _showError(String message) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));

  void _setWorkouts(Map<String, List<String>> days) {
    setState(() {
      _workouts = [
        for (final w in _workouts!)
          if (days.containsKey(w.id)) Workout(id: w.id, name: w.name, days: days[w.id]!, exercises: w.exercises) else w,
      ];
    });
  }

  // Cambia las rutinas de un día de la semana (PUT /users/me/workouts/:id con sus days). La pantalla
  // cambia en el acto (actualización optimista); si la API falla vuelve a como estaba y se avisa.
  // Para cambiar una rutina por otra primero se pone la nueva y después se quita la vieja
  Future<void> _setDay(PlanDay day, {Workout? add, List<Workout> remove = const []}) async {
    final auth = context.read<AuthProvider>();
    final before = {for (final w in [if (add != null) add, ...remove]) w.id: w.days};
    final after = {
      if (add != null) add.id: [...add.days, day.key],
      for (final w in remove) w.id: w.days.where((d) => d != day.key).toList(),
    };
    _setWorkouts(after);

    try {
      for (final w in [if (add != null) add, ...remove]) {
        await WorkoutService.updateMyWorkoutDays(auth, w, after[w.id]!);
      }
      if (!mounted) return;
      showNotice(context, '${day.name}: ${add?.name ?? (remove.length < day.planned.length ? 'quitas ${remove.first.name}' : 'descanso')}', bottom: 96);
    } on ApiException catch (e) {
      if (!mounted) return;
      _setWorkouts(before);
      _showError(e.message);
    }
    if (!mounted) return;
    // Lo que ha quedado de verdad (y el recordatorio al día)
    await _load();
    widget.onWorkoutsChanged?.call();
  }

  // La hoja del día y lo que se haya elegido en ella
  Future<void> _openDay(PlanDay day) async {
    final workouts = _workouts;
    if (workouts == null) return;
    final action = await showDaySheet(context, day: day, workouts: workouts);
    if (action == null || !mounted) return;
    final workout = action.workout;

    switch (action.kind) {
      case DayActionKind.pick:
        final on = day.planned.any((w) => w.id == workout!.id);
        if (on) {
          await _setDay(day, remove: [workout!]);
        } else {
          await _setDay(day, add: workout, remove: day.planned.length == 1 ? day.planned : const []);
        }
      case DayActionKind.rest:
        await _setDay(day, remove: day.planned);
      case DayActionKind.start:
        await _start(workout!);
      case DayActionKind.view:
        await _edit(workout!);
      case DayActionKind.session:
        final session = day.session!;
        final name = planDayTitle(day, workouts);
        await Navigator.of(context).push(MaterialPageRoute(builder: (_) => SessionDetailScreen(session: session, routineName: name, allSessions: _sessions)));
      case DayActionKind.templates:
        await _fromTemplate();
    }
  }

  // "Nueva rutina": partir de una plantilla o crear una vacía
  Future<void> _newRoutine() async {
    final template = await showKitSheet<bool>(
      context,
      title: 'Nueva rutina',
      builder: (sheet) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          KitRow(leading: const Icon(Icons.list), title: 'Partir de una plantilla', subtitle: 'Una rutina hecha que luego cambias', trailing: const Icon(Icons.chevron_right), onTap: () => Navigator.of(sheet).pop(true)),
          KitRow(leading: const Icon(Icons.add), title: 'Empezar de cero', subtitle: 'Eliges los ejercicios uno a uno', trailing: const Icon(Icons.chevron_right), onTap: () => Navigator.of(sheet).pop(false), last: true),
        ],
      ),
    );
    if (template == null || !mounted) return;
    template ? await _fromTemplate() : await _create();
  }

  // Pide el nombre, crea la rutina (POST /users/me/workouts), recarga y abre su editor para añadirle
  // ejercicios y días (#353)
  Future<void> _create() async {
    final name = await askRoutineName(context);
    if (name == null || !mounted) return;

    final auth = context.read<AuthProvider>();
    setState(() => _creating = true);
    final antes = {for (final w in _workouts ?? const <Workout>[]) w.id};

    try {
      await WorkoutService.createMyWorkout(auth, name);
      await _load();
      if (!mounted) return;
      widget.onWorkoutsChanged?.call();
    } on ApiException catch (e) {
      if (!mounted) return;
      _showError(e.message);
    }

    if (!mounted) return;
    setState(() => _creating = false);

    // La rutina nueva se abre en el editor; si la recarga no la trajo, se queda en la rejilla
    final nueva = (_workouts ?? const <Workout>[]).where((w) => !antes.contains(w.id)).toList();
    if (nueva.isEmpty) return;
    await _edit(nueva.first);
  }

  // Abre las plantillas. Si el usuario copia una, vuelve con la rutina nueva: se avisa y se recarga
  Future<void> _fromTemplate() async {
    final workout = await Navigator.of(context).push<Workout>(MaterialPageRoute(builder: (_) => const TemplatePickerScreen()));
    if (workout == null || !mounted) return;

    _showError('«${workout.name}» copiada a tus rutinas');
    await _load();
    widget.onWorkoutsChanged?.call();
  }

  // Abre la rutina; al volver se recarga, y si allí se ha pulsado "Empezar" se empieza
  Future<void> _edit(Workout workout) async {
    final start = await Navigator.of(context).push<Workout>(MaterialPageRoute(builder: (_) => RoutineEditScreen(workoutId: workout.id)));
    if (!mounted) return;
    _load();
    widget.onWorkoutsChanged?.call();
    if (start != null) await _start(start);
  }

  // Empieza la rutina. Con un entreno a medias no se empieza otro sin decidir qué hacer con él
  Future<void> _start(Workout workout) async {
    final userId = context.read<AuthProvider>().user?.id;
    final draft = userId == null ? null : await TrainingDraftStore.load(userId);
    if (!mounted) return;

    if (draft != null) {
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
      if (!mounted) return;
      if (choice == 'continue') {
        await Navigator.of(context).push(MaterialPageRoute(builder: (_) => TrainingSessionScreen(draft: draft)));
        // El entreno puede haber terminado: cambian los días entrenados y las cifras
        if (mounted) {
          await _loadDone();
          widget.onSessionCompleted?.call();
        }
      }
      if (choice != 'discard') return;
      UsageTracker.instance.workoutDiscarded();
      await TrainingDraftStore.clear();
      if (!mounted) return;
    }

    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => TrainingSessionScreen(workout: workout)));
    // El entreno puede haber terminado: cambian los días entrenados y las cifras
    if (mounted) {
      await _loadDone();
      widget.onSessionCompleted?.call();
    }
  }

  String get _weekRange {
    final sunday = DateTime(_monday.year, _monday.month, _monday.day + 6);
    final from = _monday.month == sunday.month ? '${_monday.day}' : '${_monday.day} de ${monthName(_monday.month)}';
    return 'Del $from al ${sunday.day} de ${monthName(sunday.month)}';
  }

  @override
  Widget build(BuildContext context) {
    final workouts = _workouts;
    final subtitle = _view == _PlanView.week ? _weekRange : countLabel(workouts?.length ?? 0, 'rutina', 'rutinas');

    // Sin SafeArea exterior: en los iPhone con notch dejaba una banda muerta arriba. El inset superior
    // va al padding de la lista
    return ListView(
      padding: EdgeInsets.fromLTRB(16, MediaQuery.paddingOf(context).top + 12, 16, 24),
      children: [
        Text(subtitle, style: TextStyle(fontSize: 15, color: Theme.of(context).colorScheme.onSurfaceVariant)),
        const SizedBox(height: 4),
        Semantics(header: true, child: Text('TU PLAN', semanticsLabel: 'Tu plan', style: displayStyle(context, size: 31))),
        const SizedBox(height: 16),
        PillSelector<_PlanView>(
          semanticLabel: 'Vista del plan',
          value: _view,
          onChanged: (view) => setState(() => _view = view),
          options: const [
            PillOption(_PlanView.week, 'Semana', key: Key('plan-week')),
            PillOption(_PlanView.routines, 'Rutinas', key: Key('plan-routines')),
          ],
        ),
        const SizedBox(height: 14),
        if (_error != null)
          StateView.error(message: _error, onRetry: _load)
        else
          Skeletonizer(enabled: workouts == null, child: _view == _PlanView.week ? _week(workouts ?? _fakeWorkouts) : _routines(workouts ?? _fakeWorkouts)),
      ],
    );
  }

  Widget _week(List<Workout> workouts) {
    final muted = TextStyle(fontSize: 14, color: Theme.of(context).colorScheme.onSurfaceVariant);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PlanWeekList(
          days: planWeek(monday: _monday, today: _today, workouts: workouts, trained: _trainedDays, sessions: _sessions),
          workouts: workouts,
          onTap: _openDay,
        ),
        const SizedBox(height: 8),
        Text('Toca un día para poner, cambiar o quitar una rutina.', textAlign: TextAlign.center, style: muted),
        if (widget.onOpenHistory != null) ...[
          const SizedBox(height: 8),
          MetalButton(label: 'Ver semanas anteriores', kind: MetalButtonKind.text, onPressed: widget.onOpenHistory),
        ],
      ],
    );
  }

  Widget _routines(List<Workout> workouts) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (workouts.isEmpty) ...[
          Semantics(header: true, child: const Text('Aún no tienes rutinas', style: TextStyle(fontSize: 19, fontWeight: FontWeight.w700))),
          const SizedBox(height: 4),
          const Text('Crea la primera o copia una plantilla.'),
          const SizedBox(height: 14),
        ],
        RoutineGrid(workouts: workouts, onOpen: _edit, onNew: _creating ? null : _newRoutine),
      ],
    );
  }
}
