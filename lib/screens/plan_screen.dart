import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:skeletonizer/skeletonizer.dart';

import '../models/workout.dart';
import '../providers/auth_provider.dart';
import '../services/http_client.dart';
import '../services/local_reminder_notifier.dart';
import '../services/progress_service.dart';
import '../services/reminder_service.dart';
import '../services/training_draft_store.dart';
import '../services/usage_tracker.dart';
import '../services/workout_service.dart';
import '../widgets/plan_day_panel.dart';
import '../widgets/plan_routine_card.dart';
import '../widgets/plan_week_strip.dart';
import '../widgets/routine_dialogs.dart';
import '../widgets/state_view.dart';
import '../widgets/trained_month.dart';
import 'routine_edit_screen.dart';
import 'template_picker_screen.dart';
import 'training_session_screen.dart';

// Rutinas de mentira para dibujar el esqueleto mientras llegan las de verdad
final _fakeWorkouts = List.filled(2, Workout(id: '', name: 'Nombre de la rutina', days: [], exercises: []));

// Pestaña "Plan": el calendario y las rutinas. Con el selector en Semana: arriba los siete días con la rutina de cada uno (los hechos marcados
// y hoy destacado) y debajo cada rutina en su tarjeta, donde se asignan o quitan los días. Se guarda en el campo
// days de la rutina. Con Mes enseña el calendario del mes (entrenados, planificados y hoy) y, al tocar un día,
// la rutina de ese día con sus botones. Aquí también se crean, editan, borran las rutinas
// y se copian de una plantilla.
class PlanScreen extends StatefulWidget {
  // El recordatorio de entreno, para que siga los días que cambien aquí. Por defecto usa los avisos del móvil
  final ReminderService? reminders;
  // Sube cuando hay un cambio de datos que afecta a esta pestaña: al cambiar se vuelven a pedir las rutinas
  final int reload;
  // Se avisa cuando aquí se crean, cambian o borran rutinas (Entrenar se refresca en silencio)
  final VoidCallback? onWorkoutsChanged;
  // Se avisa cuando se termina un entrenamiento: cambian los días entrenados y las cifras
  final VoidCallback? onSessionCompleted;

  const PlanScreen({super.key, this.reminders, this.reload = 0, this.onWorkoutsChanged, this.onSessionCompleted});

  @override
  State<PlanScreen> createState() => _PlanScreenState();
}

class _PlanScreenState extends State<PlanScreen> {
  List<Workout>? _workouts;
  String? _error;
  // Los días entrenados de esta semana (AAAA-MM-DD)
  Set<String> _trainedDays = {};
  bool _monthView = false;
  bool _creating = false;
  final _routinesKey = GlobalKey();

  // El mes que se enseña (el primer día), sus días entrenados y el día elegido. Si no se pueden cargar, _monthError lleva el mensaje
  late DateTime _month = DateTime(_today.year, _today.month);
  Set<String> _monthTrained = {};
  String? _monthError;
  int _weeklyStreak = 0;
  late DateTime _selected = DateTime(_today.year, _today.month, _today.day);

  // El lunes de la semana de hoy
  late final DateTime _today = DateTime.now();
  late final DateTime _monday = DateTime(_today.year, _today.month, _today.day - (_today.weekday - 1));

  @override
  void initState() {
    super.initState();
    _load();
    _loadTrained();
    _loadMonth();
  }

  @override
  void didUpdateWidget(PlanScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.reload != widget.reload) {
      _load();
      _loadTrained();
      _loadMonth();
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

  // Pide los días entrenados de la semana. Si empieza en un mes y acaba en otro, son dos peticiones.
  // Si fallan, la tira sale sin marcas (el calendario del Mes sí enseña el error)
  Future<void> _loadTrained() async {
    final auth = context.read<AuthProvider>();
    final sunday = DateTime(_monday.year, _monday.month, _monday.day + 6);
    final months = {monthKey(_monday), monthKey(sunday)};

    try {
      final days = <String>{};
      for (final month in months) {
        days.addAll(await ProgressService.trainedDays(auth, month));
      }
      if (!mounted) return;
      setState(() => _trainedDays = days);
    } on ApiException {
      // Sin los días entrenados la semana se ve igual, solo que sin los checks
    }

    try {
      final summary = await ProgressService.summary(auth);
      if (mounted) setState(() => _weeklyStreak = summary.weeklyStreak);
    } catch (_) {}
  }

  // Pide los días entrenados del mes que se ve (GET /users/me/sessions/days)
  Future<void> _loadMonth() async {
    final auth = context.read<AuthProvider>();
    final month = _month;

    try {
      final days = await ProgressService.trainedDays(auth, monthKey(month));
      // Si mientras tanto se cambió de mes, esta respuesta ya no sirve
      if (!mounted || month != _month) return;
      setState(() {
        _monthTrained = days;
        _monthError = null;
      });
    } on ApiException catch (e) {
      if (!mounted || month != _month) return;
      setState(() => _monthError = e.message);
    }
  }

  // Pasa al mes anterior (-1) o al siguiente (1). El día elegido pasa a hoy si es de ese mes, o al día 1
  void _changeMonth(int step) {
    final month = DateTime(_month.year, _month.month + step);
    setState(() {
      _month = month;
      _monthTrained = {};
      _monthError = null;
      _selected = month.year == _today.year && month.month == _today.month ? DateTime(_today.year, _today.month, _today.day) : month;
    });
    _loadMonth();
  }

  // Abre un selector con las rutinas que todavía no están en ese día y, al elegir una, se la asigna
  Future<void> _assign(String day) async {
    final available = (_workouts ?? []).where((w) => !w.days.contains(day)).toList();

    final chosen = await showModalBottomSheet<Workout>(
      context: context,
      builder: (context) => available.isEmpty
          ? const Center(child: Text('No quedan rutinas por asignar'))
          : ListView(
              children: [
                for (final workout in available) ListTile(title: Text(workout.name), onTap: () => Navigator.of(context).pop(workout)),
              ],
            ),
    );

    if (chosen != null) await _toggleDay(chosen, day);
  }

  void _showError(String message) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));

  // Asigna o quita un día de la rutina (PUT /users/me/workouts/:id). El día se marca en el estado
  // local en el acto (actualización optimista) y el PUT sale en segundo plano: la selección no
  // espera a la API. Si el PUT falla se revierte el cambio y se enseña el error; si va bien, se
  // recargan las rutinas para confirmar (la selección ya se ve en pantalla).
  Future<void> _toggleDay(Workout workout, String day) async {
    final auth = context.read<AuthProvider>();
    final days = workout.days.contains(day) ? workout.days.where((d) => d != day).toList() : [...workout.days, day];

    // Actualización optimista: en el mismo fotograma del toque el círculo queda marcado (o se quita)
    if (_workouts != null) {
      setState(() {
        _workouts = [
          for (final w in _workouts!)
            if (w.id == workout.id) Workout(id: w.id, name: w.name, days: days, exercises: w.exercises) else w,
        ];
      });
    }

    try {
      await WorkoutService.updateMyWorkoutDays(auth, workout, days);
      if (!mounted) return;
      // Confirmación silenciosa: la selección ya está en pantalla
      await _load();
      widget.onWorkoutsChanged?.call();
    } on ApiException catch (e) {
      if (!mounted) return;
      // El PUT falló: se revierte el cambio optimista y se enseña el error
      if (_workouts != null) {
        setState(() {
          _workouts = [
            for (final w in _workouts!)
              if (w.id == workout.id) workout else w,
          ];
        });
      }
      _showError(e.message);
    }
  }

  // Pide el nombre, crea la rutina (POST /users/me/workouts) y recarga
  Future<void> _create() async {
    final name = await askRoutineName(context);
    if (name == null || !mounted) return;

    final auth = context.read<AuthProvider>();
    setState(() => _creating = true);

    try {
      await WorkoutService.createMyWorkout(auth, name);
      await _load();
      widget.onWorkoutsChanged?.call();
    } on ApiException catch (e) {
      if (!mounted) return;
      _showError(e.message);
    }

    if (!mounted) return;
    setState(() => _creating = false);
  }

  // Abre las plantillas. Si el usuario copia una, vuelve con la rutina nueva: se avisa y se recarga
  Future<void> _fromTemplate() async {
    final workout = await Navigator.of(context).push<Workout>(MaterialPageRoute(builder: (_) => const TemplatePickerScreen()));
    if (workout == null || !mounted) return;

    _showError('«${workout.name}» copiada a tus rutinas');
    await _load();
    widget.onWorkoutsChanged?.call();
  }

  // Abre la pantalla de edición y, al volver, recarga por si se ha cambiado algo
  Future<void> _edit(Workout workout) async {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => RoutineEditScreen(workoutId: workout.id)));
    _load();
    widget.onWorkoutsChanged?.call();
  }

  Future<void> _delete(Workout workout) async {
    if (!await confirmDeleteRoutine(context, workout) || !mounted) return;

    final auth = context.read<AuthProvider>();

    try {
      await WorkoutService.deleteMyWorkout(auth, workout.id);
      await _load();
      widget.onWorkoutsChanged?.call();
    } on ApiException catch (e) {
      if (!mounted) return;
      _showError(e.message);
    }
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
          await _loadTrained();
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
      await _loadTrained();
      widget.onSessionCompleted?.call();
    }
  }

  void _jumpToRoutines() {
    Scrollable.ensureVisible(
      _routinesKey.currentContext!,
      duration: MediaQuery.disableAnimationsOf(context) ? Duration.zero : const Duration(milliseconds: 300),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    // Sin SafeArea exterior: en los iPhone con notch (padding.top 59) dejaba una
    // banda muerta arriba. El inset superior va al padding del encabezado, y el
    // borde inferior ya lo gestiona la barra de navegación de HomeScreen.
    final topInset = MediaQuery.paddingOf(context).top;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: EdgeInsets.fromLTRB(16, topInset + 12, 16, 0),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Semantics(header: true, child: const Text('PLAN', style: TextStyle(fontSize: 30, fontWeight: FontWeight.w800))),
                      Text('Calendario y rutinas', style: TextStyle(fontSize: 13, color: scheme.onSurfaceVariant)),
                    ],
                  ),
                ),
                IconButton.filledTonal(tooltip: 'Plantillas', onPressed: _fromTemplate, icon: const Icon(Icons.description_outlined)),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: SegmentedButton<bool>(
              showSelectedIcon: false,
              segments: const [
                ButtonSegment(value: false, icon: Icon(Icons.view_list_outlined), label: Text('Semana')),
                ButtonSegment(value: true, icon: Icon(Icons.calendar_month_outlined), label: Text('Mes')),
              ],
              selected: {_monthView},
              onSelectionChanged: (s) => setState(() => _monthView = s.first),
            ),
          ),
          // Semana ↔ Mes se cruza con fundido y un deslizamiento horizontal sutil (260 ms)
          Expanded(
            child: AnimatedSwitcher(
              duration: MediaQuery.disableAnimationsOf(context) ? Duration.zero : const Duration(milliseconds: 260),
              switchInCurve: Curves.easeOutCubic,
              switchOutCurve: Curves.easeOutCubic,
              transitionBuilder: (child, animation) => FadeTransition(
                opacity: animation,
                child: SlideTransition(
                  position: Tween<Offset>(begin: Offset(_monthView ? 0.08 : -0.08, 0), end: Offset.zero).animate(animation),
                  child: child,
                ),
              ),
              child: KeyedSubtree(
                key: ValueKey<bool>(_monthView),
                child: _monthView ? _monthBody() : _week(),
              ),
            ),
          ),
      ],
    );
  }

  Widget _errorView() {
    return Center(child: Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: StateView.error(message: _error, onRetry: _load)));
  }

  // La vista Mes: el calendario y debajo el panel del día elegido
  Widget _monthBody() {
    if (_error != null) return _errorView();

    final workouts = _workouts;
    final dayKeyOfWeek = weekDays[_selected.weekday - 1].$1;

    return Skeletonizer(
      enabled: workouts == null,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
        children: [
          // Las fichas de los días son cuadradas y en un móvil estrecho ya van justas: al ampliar el texto el número
          // y la rutina no caben. El resto de Plan sí crece
          MediaQuery.withClampedTextScaling(
            maxScaleFactor: 1,
            child: TrainedMonth(
              month: _month,
              trainedDays: _monthTrained,
              workouts: workouts ?? [],
              today: _today,
              weeklyStreak: _weeklyStreak,
              selected: dayKey(_selected),
              error: _monthError,
              onSelect: (date) => setState(() => _selected = date),
              onPrevious: () => _changeMonth(-1),
              onNext: () => _changeMonth(1),
            ),
          ),
          const SizedBox(height: 12),
          PlanDayPanel(
            date: _selected,
            today: _today,
            workouts: [for (final w in workouts ?? <Workout>[]) if (w.days.contains(dayKeyOfWeek)) w],
            trained: _monthTrained.contains(dayKey(_selected)),
            onStart: _start,
            onView: _edit,
            onRemove: (w) => _toggleDay(w, dayKeyOfWeek),
            onAssign: () => _assign(dayKeyOfWeek),
          ),
        ],
      ),
    );
  }

  Widget _week() {
    if (_error != null) return _errorView();

    final workouts = _workouts;
    final scheme = Theme.of(context).colorScheme;
    final sunday = DateTime(_monday.year, _monday.month, _monday.day + 6);
    // Hechos: los días de esta semana entrenados, sobre los que tocaban más los entrenados sin estar asignados
    final planned = {
      for (var i = 0; i < 7; i++)
        if ((workouts ?? []).any((w) => w.days.contains(weekDays[i].$1))) dayKey(DateTime(_monday.year, _monday.month, _monday.day + i))
    };
    final trainedThisWeek = _trainedDays.where((d) => d.compareTo(dayKey(_monday)) >= 0 && d.compareTo(dayKey(sunday)) <= 0).toSet();
    final total = {...planned, ...trainedThisWeek}.length;

    return Skeletonizer(
      enabled: workouts == null,
      // Sin lista perezosa: el atajo necesita que la sección de rutinas ya esté construida
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
        child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            children: [
              Semantics(header: true, child: Text('Semana del ${_monday.day} al ${sunday.day}', style: const TextStyle(fontWeight: FontWeight.bold))),
              Text('${trainedThisWeek.length} de $total hechos', style: TextStyle(fontSize: 13, color: scheme.onSurfaceVariant)),
            ],
          ),
          const SizedBox(height: 10),
          PlanWeekStrip(monday: _monday, workouts: workouts ?? [], trainedDays: _trainedDays, today: _today),
          if (workouts != null && workouts.isNotEmpty) ...[
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerLeft,
              child: ActionChip(
                avatar: const Icon(Icons.arrow_downward, size: 16),
                label: Text('Ir a mis rutinas (${workouts.length})'),
                materialTapTargetSize: MaterialTapTargetSize.padded,
                onPressed: _jumpToRoutines,
              ),
            ),
          ],
          const SizedBox(height: 24),
          Wrap(
            key: _routinesKey,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 4,
            children: [
              Semantics(header: true, child: const Text('TUS RUTINAS', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800))),
              // Sin rutinas el estado vacío ya trae su botón Nueva rutina
              if (workouts == null || workouts.isNotEmpty)
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(minimumSize: const Size(48, 48)),
                  onPressed: _creating ? null : _create,
                  icon: const Icon(Icons.add),
                  label: Text(_creating ? 'Creando…' : 'Nueva rutina'),
                ),
            ],
          ),
          Text('Toca un día para asignarla', style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant)),
          const SizedBox(height: 12),
          // Sin rutinas enseñamos un mensaje en vez de una lista vacía
          if (workouts != null && workouts.isEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: StateView.empty(
                icon: Icons.fitness_center,
                title: 'Aún no tienes rutinas',
                message: 'Crea la primera o copia una plantilla.',
                actionLabel: 'Nueva rutina',
                onAction: _creating ? null : _create,
                secondaryLabel: 'Desde plantilla',
                onSecondary: _fromTemplate,
              ),
            ),
          for (final workout in workouts ?? _fakeWorkouts)
            PlanRoutineCard(
              workout: workout,
              onStart: () => _start(workout),
              onEdit: () => _edit(workout),
              onDelete: () => _delete(workout),
              onToggleDay: (day) => _toggleDay(workout, day),
            ),
        ],
        ),
      ),
    );
  }
}
