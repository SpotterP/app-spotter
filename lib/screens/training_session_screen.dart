import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/achievements.dart';
import '../models/pending_session.dart';
import '../models/progress.dart';
import '../models/training.dart';
import '../models/training_draft.dart';
import '../models/workout.dart';
import '../providers/auth_provider.dart';
import '../services/http_client.dart';
import '../services/pending_session_store.dart';
import '../services/rest_timer.dart';
import '../services/training_draft_store.dart';
import '../services/workout_service.dart';
import '../theme/app_colors.dart';
import '../widgets/exercise_media.dart';
import '../widgets/rest_timer_panel.dart';
import '../widgets/session_muscles_card.dart';
import '../widgets/session_summary_dialog.dart';
import 'exercise_picker_screen.dart';

// Entrenamiento en curso. Si recibe una rutina, enseña sus ejercicios en orden con las series y
// repeticiones previstas. Si no (workout null), empieza vacío y se van añadiendo ejercicios.
// En cada ejercicio se apuntan las series hechas. Arriba se ve cómo va (series hechas, el ejercicio que toca
// y lo que queda), cada ejercicio dice si está hecho, si toca o si está pendiente, y debajo la figura del
// cuerpo se va coloreando con los músculos trabajados. Al finalizar se guarda (POST /users/me/sessions).
// Mientras se entrena, lo apuntado se guarda en el móvil: si se cierra la app o falla el guardado, se puede
// continuar después con un borrador (draft). Se borra al guardar el entrenamiento o al descartarlo.
class TrainingSessionScreen extends StatefulWidget {
  final Workout? workout;
  // Un entrenamiento a medias que se continúa. Si lo hay, manda sobre la rutina
  final TrainingDraft? draft;

  const TrainingSessionScreen({super.key, this.workout, this.draft});

  @override
  State<TrainingSessionScreen> createState() => _TrainingSessionScreenState();
}

class _TrainingSessionScreenState extends State<TrainingSessionScreen> {
  // Momento en que se empezó el entrenamiento (el del borrador, si se continúa uno)
  late final DateTime _startedAt = widget.draft?.startedAt ?? DateTime.now();

  // La rutina que se hace y su nombre. Salen del borrador o de la rutina elegida; son null en un entrenamiento libre
  String? get _workoutId => widget.draft != null ? widget.draft!.workoutId : widget.workout?.id;
  String? get _workoutName => widget.draft != null ? widget.draft!.workoutName : widget.workout?.name;

  // Ejercicios del entrenamiento, en orden
  late final List<ActiveExercise> _exercises;

  bool _saving = false;

  // Temporizador de descanso entre series. Vive mientras dura el entrenamiento
  final _restTimer = RestTimer();

  // Lo que hizo la última vez en cada ejercicio de la rutina (la clave es el id del ejercicio)
  final Map<String, List<SessionSet>> _lastTime = {};

  @override
  void initState() {
    super.initState();
    _restTimer.load();
    // Con borrador, partimos de lo que había apuntado. Con rutina, de sus ejercicios y de lo que tenía previsto en cada uno
    _exercises = widget.draft != null
        ? widget.draft!.exercises
        : (widget.workout?.exercises ?? []).map((e) => ActiveExercise(exercise: e.exercise, plannedSets: e.sets, plannedReps: e.reps)).toList();
    _loadLastTime();
  }

  // Pide el historial de la rutina y se queda con la última vez de cada ejercicio.
  // Si falla o no hay historial no se enseña nada: el entrenamiento sigue igual.
  Future<void> _loadLastTime() async {
    final workoutId = _workoutId;
    if (workoutId == null) return;

    final auth = context.read<AuthProvider>();
    List<TrainingSession> sessions;

    try {
      sessions = await WorkoutService.workoutHistory(auth, workoutId);
    } on ApiException {
      return;
    }
    if (!mounted) return;

    setState(() {
      // Vienen de la más nueva a la más antigua: la primera vez que sale un ejercicio es su última vez
      for (final session in sessions) {
        for (final item in session.exercises) {
          if (item.id.isNotEmpty && item.sets.isNotEmpty) _lastTime.putIfAbsent(item.id, () => item.sets);
        }
      }
    });
  }

  @override
  void dispose() {
    _restTimer.dispose();
    super.dispose();
  }

  // Al apuntar una serie, el temporizador arranca solo (si Marta lo tiene activado) con el descanso de ese ejercicio.
  // También se repinta la pantalla, para que el resumen y la figura cuenten la serie nueva
  void _onSetAdded(String exerciseId) {
    setState(() {});
    _saveDraft();
    if (_restTimer.autoStart) _restTimer.start(_restTimer.timeFor(exerciseId));
  }

  // Al quitar una serie solo se repinta (el temporizador no arranca)
  void _onSetRemoved() {
    setState(() {});
    _saveDraft();
  }

  // Guarda en el móvil lo que lleva el entrenamiento, para no perderlo. Sin sesión no hay a nombre de quién guardarlo
  void _saveDraft() {
    final user = context.read<AuthProvider>().user;
    if (user == null) return;

    TrainingDraftStore.save(TrainingDraft(userId: user.id, workoutId: _workoutId, workoutName: _workoutName, startedAt: _startedAt, exercises: _exercises));
  }

  // Abre el selector de ejercicios y añade el elegido al final del entrenamiento
  Future<void> _addExercise() async {
    final chosen = await Navigator.of(context).push<Exercise>(
      MaterialPageRoute(builder: (_) => ExercisePickerScreen(selectedIds: _exercises.map((e) => e.exercise.id).toSet())),
    );

    if (chosen != null) {
      setState(() => _exercises.add(ActiveExercise(exercise: chosen)));
      _saveDraft();
    }
  }

  // Pide confirmación y, si el usuario acepta, descarta el entrenamiento y vuelve atrás
  Future<void> _cancel() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Cancelar entrenamiento'),
        content: const Text('Se perderá lo que has apuntado. ¿Seguro que quieres cancelarlo?'),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(false), child: const Text('Seguir entrenando')),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text('Descartar', style: TextStyle(color: Theme.of(context).colorScheme.error)),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      await TrainingDraftStore.clear();
      if (mounted) Navigator.of(context).pop();
    }
  }

  // Guarda el entrenamiento (POST /users/me/sessions) y vuelve al inicio
  Future<void> _finish() async {
    // Si no se ha apuntado ninguna serie no hay nada que guardar
    if (_exercises.every((e) => e.sets.isEmpty)) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Apunta al menos una serie antes de finalizar')));
      return;
    }

    // Antes de guardar sale el resumen, donde se puede poner una nota y las estrellas
    final summary = await showSessionSummary(context);
    if (summary == null || !mounted) return;

    final auth = context.read<AuthProvider>();
    final messenger = ScaffoldMessenger.of(context);
    // Cuándo termina de verdad el entreno: es la hora en que se pulsa Guardar, aunque luego no haya red
    final finishedAt = DateTime.now();
    setState(() => _saving = true);
    // Los récords que ha batido en este entrenamiento, para avisarle al guardar
    final SavedSession saved;

    try {
      saved = await WorkoutService.saveSession(
        auth,
        workoutId: _workoutId,
        startedAt: _startedAt,
        finishedAt: finishedAt,
        exercises: _exercises,
        note: summary.note,
        rating: summary.rating,
        soreness: summary.soreness,
      );
    } on ApiException catch (e) {
      if (!mounted) return;

      // Sin conexión (status 0) el entreno no se pierde: queda pendiente en el móvil y se sube cuando vuelva la red
      final user = auth.user;
      if (e.status == 0 && user != null) {
        await PendingSessionStore.add(PendingSession(
          userId: user.id,
          workoutId: _workoutId,
          workoutName: _workoutName,
          startedAt: _startedAt,
          finishedAt: finishedAt,
          exercises: _exercises,
          note: summary.note,
          rating: summary.rating,
          soreness: summary.soreness,
        ));
        await TrainingDraftStore.clear();
        messenger.showSnackBar(const SnackBar(content: Text('Sin conexión: el entrenamiento queda guardado y se subirá cuando vuelva la red')));
        if (mounted) Navigator.of(context).pop();
        return;
      }

      messenger.showSnackBar(SnackBar(content: Text(e.message)));
      setState(() => _saving = false);
      return;
    }

    // Ya está en el servidor: el borrador sobra
    await TrainingDraftStore.clear();
    messenger.showSnackBar(const SnackBar(content: Text('Entrenamiento guardado')));
    if (saved.records.isNotEmpty && mounted) await _showRecords(saved.records);
    if (saved.achievements.isNotEmpty && mounted) await _showAchievements(saved.achievements);
    if (mounted) Navigator.of(context).pop();
  }

  // Avisa de los logros de peso que ha conseguido: el ejercicio y el peso del hito
  Future<void> _showAchievements(List<NewAchievement> achievements) {
    return showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Row(children: [Icon(Icons.military_tech, color: AppColors.spot), SizedBox(width: 8), Text('¡Nuevo logro!')]),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [for (final a in achievements) Text('${formatWeight(a.weight)} kg en ${a.name}')],
        ),
        actions: [TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Genial'))],
      ),
    );
  }

  // Avisa de los récords que ha batido: el ejercicio y la serie
  Future<void> _showRecords(List<NewRecord> records) {
    return showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Row(children: [Icon(Icons.emoji_events, color: AppColors.spot), SizedBox(width: 8), Text('¡Nuevo récord!')]),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [for (final r in records) Text('${r.name}: ${r.reps} x ${formatWeight(r.weight)} kg')],
        ),
        actions: [TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Genial'))],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final progress = TrainingProgress(_exercises);
    final current = progress.current;

    // canPop false: el botón de atrás del móvil no sale directamente, pide confirmación como Cancelar
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _cancel();
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(_workoutName ?? 'Entrenamiento libre'),
          leading: IconButton(icon: const Icon(Icons.close), tooltip: 'Cancelar', onPressed: _cancel),
        ),
        // Los ajustes del descanso van arriba; la cuenta atrás, fija abajo para tenerla a la vista
        body: Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  RestTimerSettings(timer: _restTimer),
                  // Sin ejercicios no hay nada que contar ni figura: solo el aviso
                  if (_exercises.isEmpty) const Text('Entrenamiento vacío. Añade el primer ejercicio.') else _ProgressHeader(progress: progress),
                  for (final exercise in _exercises)
                    _ExerciseCard(
                      key: ValueKey(exercise.exercise.id),
                      exercise: exercise,
                      isCurrent: identical(exercise, current),
                      lastSets: _lastTime[exercise.exercise.id],
                      onSetAdded: () => _onSetAdded(exercise.exercise.id),
                      restTimer: _restTimer,
                      onSetRemoved: _onSetRemoved,
                    ),
                  if (_exercises.isNotEmpty) SessionMusclesCard(progress: progress),
                  const SizedBox(height: 8),
                  OutlinedButton.icon(onPressed: _addExercise, icon: const Icon(Icons.add), label: const Text('Añadir ejercicio')),
                  const SizedBox(height: 24),
                  FilledButton(onPressed: _saving ? null : _finish, child: Text(_saving ? 'Guardando…' : 'Finalizar')),
                ],
              ),
            ),
            SafeArea(child: RestTimerPanel(timer: _restTimer)),
          ],
        ),
      ),
    );
  }
}

// Cómo va el entrenamiento: series hechas frente a previstas, el ejercicio que toca y cuántos quedan
class _ProgressHeader extends StatelessWidget {
  final TrainingProgress progress;

  const _ProgressHeader({required this.progress});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final current = progress.current;
    final pending = progress.pending;
    final planned = progress.plannedSets;
    final done = progress.doneSets;

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Expanded(
                  child: Text.rich(TextSpan(children: [
                    TextSpan(text: '$done', style: const TextStyle(fontSize: 28, fontWeight: FontWeight.bold, height: 1)),
                    TextSpan(text: ' de $planned series', style: TextStyle(color: scheme.onSurfaceVariant)),
                  ])),
                ),
                const SizedBox(width: 8),
                Text(
                  '${progress.doneExercises} de ${progress.exercises.length} ejercicios',
                  style: TextStyle(color: scheme.onSurfaceVariant),
                ),
              ],
            ),
            const SizedBox(height: 8),
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                value: planned == 0 ? 0 : (done / planned).clamp(0, 1).toDouble(),
                minHeight: 8,
                color: AppColors.spot,
                backgroundColor: scheme.surfaceContainerHighest,
              ),
            ),
            const SizedBox(height: 10),
            if (current == null)
              const Text('¡Todo hecho! Pulsa Finalizar para guardarlo.', style: TextStyle(fontWeight: FontWeight.bold))
            else ...[
              Text.rich(TextSpan(children: [
                TextSpan(text: 'Toca ahora: ', style: TextStyle(color: scheme.onSurfaceVariant)),
                TextSpan(text: current.exercise.displayName(), style: const TextStyle(fontWeight: FontWeight.bold)),
              ])),
              const SizedBox(height: 2),
              Text(
                pending.length == 1 ? 'Te queda 1 ejercicio' : 'Te quedan ${pending.length} ejercicios',
                style: TextStyle(color: scheme.onSurfaceVariant),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

// Un ejercicio del entrenamiento: lo previsto, las series ya apuntadas y el formulario para apuntar otra.
// Arriba dice si está hecho, si es el que toca ahora o si está pendiente.
// Guarda el texto de los campos, por eso es un StatefulWidget aparte.
class _ExerciseCard extends StatefulWidget {
  final ActiveExercise exercise;
  // true si es el ejercicio que toca ahora
  final bool isCurrent;

  // Las series de la última vez que se hizo este ejercicio en la rutina. Es null si no hay
  final List<SessionSet>? lastSets;

  // Se llama al apuntar una serie y al quitarla
  final VoidCallback onSetAdded;
  final VoidCallback onSetRemoved;

  // El temporizador, para ver y cambiar el descanso de este ejercicio
  final RestTimer restTimer;

  const _ExerciseCard({super.key, required this.exercise, required this.isCurrent, required this.lastSets, required this.onSetAdded, required this.onSetRemoved, required this.restTimer});

  @override
  State<_ExerciseCard> createState() => _ExerciseCardState();
}

class _ExerciseCardState extends State<_ExerciseCard> {
  late final _repsController = TextEditingController(text: widget.exercise.plannedReps?.toString() ?? '');
  final _weightController = TextEditingController();
  // El tipo de la próxima serie. Sin tocar nada es normal
  String _type = 'NORMAL';
  String? _error;

  @override
  void dispose() {
    _repsController.dispose();
    _weightController.dispose();
    super.dispose();
  }

  // La foto o el GIF del ejercicio y lo que toca hacer. Es una hoja encima de la lista: al cerrarla se
  // vuelve a la lista tal cual, con las series apuntadas
  void _openMedia() {
    final exercise = widget.exercise;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (sheetContext) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ExerciseMedia(exercise: exercise.exercise),
              const SizedBox(height: 16),
              Text(exercise.exercise.displayName(), style: Theme.of(sheetContext).textTheme.titleLarge),
              if (exercise.plannedSets != null) Text('Te toca: ${exercise.plannedSets} series de ${exercise.plannedReps}'),
            ],
          ),
        ),
      ),
    );
  }

  // Apunta una serie con las repeticiones y el peso escritos.
  // Las repeticiones tienen que ser un entero desde 1 y el peso un número desde 0 (acepta coma o punto)
  void _addSet() {
    final reps = int.tryParse(_repsController.text.trim());
    final weight = double.tryParse(_weightController.text.trim().replaceAll(',', '.'));

    if (reps == null || reps < 1 || weight == null || weight < 0) {
      setState(() => _error = 'Escribe las repeticiones (1 o más) y el peso en kg (0 o más)');
      return;
    }

    setState(() {
      widget.exercise.sets.add(ActiveSet(reps: reps, weight: weight, type: _type));
      _type = 'NORMAL';
      _error = null;
    });
    widget.onSetAdded();
  }

  @override
  Widget build(BuildContext context) {
    final exercise = widget.exercise;
    final scheme = Theme.of(context).colorScheme;
    final done = exercise.isDone;

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      clipBehavior: Clip.antiAlias,
      // El que toca ahora se marca con un borde y una franja en el amarillo de Spotter
      shape: widget.isCurrent ? RoundedRectangleBorder(borderRadius: BorderRadius.circular(12), side: const BorderSide(color: AppColors.spot, width: 2)) : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (widget.isCurrent)
            Container(
              color: AppColors.spot,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              child: const Row(
                children: [
                  Icon(Icons.play_arrow, size: 16, color: AppColors.onSpot),
                  SizedBox(width: 4),
                  Text('Toca ahora', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: AppColors.onSpot)),
                ],
              ),
            ),
          Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Text(exercise.exercise.displayName(), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                    ),
                    // Abre la imagen del ejercicio. En la lista no se carga ninguna: solo al abrirla
                    IconButton(
                      icon: const Icon(Icons.info_outline),
                      tooltip: 'Ver cómo se hace',
                      visualDensity: VisualDensity.compact,
                      onPressed: _openMedia,
                    ),
                    const SizedBox(width: 4),
                    // Hecho o pendiente, con icono para no depender solo del color
                    done ? const _StatusChip(text: 'Hecho', icon: Icons.check_circle, done: true) : const _StatusChip(text: 'Pendiente', icon: Icons.schedule),
                  ],
                ),
                // Lo previsto y, al lado, las series hechas frente a las previstas de este ejercicio
                if (exercise.plannedSets != null)
                  Text.rich(TextSpan(
                    style: TextStyle(color: scheme.onSurfaceVariant),
                    children: [
                      TextSpan(text: 'Previsto: ${exercise.plannedSets} series de ${exercise.plannedReps} · '),
                      TextSpan(
                        text: 'llevas ${exercise.sets.length} de ${exercise.plannedSets}',
                        style: TextStyle(fontWeight: FontWeight.bold, color: scheme.onSurface),
                      ),
                    ],
                  )),
                // El descanso entre las series de este ejercicio, con botones para cambiarlo. Solo si está activado
                ListenableBuilder(
                  listenable: widget.restTimer,
                  builder: (context, _) => !widget.restTimer.autoStart
                      ? const SizedBox.shrink()
                      : Row(
                          children: [
                            Icon(Icons.timer_outlined, size: 18, color: scheme.onSurfaceVariant),
                            const SizedBox(width: 4),
                            Text('Descanso ${formatRest(widget.restTimer.timeFor(exercise.exercise.id))}'),
                            IconButton(
                              icon: const Icon(Icons.remove_circle_outline, size: 20),
                              tooltip: 'Menos descanso',
                              visualDensity: VisualDensity.compact,
                              onPressed: () => widget.restTimer.adjustFor(exercise.exercise.id, -RestTimer.step),
                            ),
                            IconButton(
                              icon: const Icon(Icons.add_circle_outline, size: 20),
                              tooltip: 'Más descanso',
                              visualDensity: VisualDensity.compact,
                              onPressed: () => widget.restTimer.adjustFor(exercise.exercise.id, RestTimer.step),
                            ),
                          ],
                        ),
                ),
                if (widget.lastSets != null)
                  Text(
                    'Última vez: ${lastTimeText(widget.lastSets!)}',
                    style: TextStyle(color: scheme.onSurfaceVariant),
                  ),
                const SizedBox(height: 8),
                // Las series ya apuntadas, cada una con un botón para quitarla
                for (var i = 0; i < exercise.sets.length; i++)
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Serie ${i + 1}${exercise.sets[i].type == 'NORMAL' ? '' : ' (${setTypes[exercise.sets[i].type]})'}: ${exercise.sets[i].reps} repeticiones con ${formatWeight(exercise.sets[i].weight)} kg',
                          // El calentamiento se ve más suave
                          style: exercise.sets[i].type == 'WARMUP' ? TextStyle(fontStyle: FontStyle.italic, color: scheme.onSurfaceVariant) : null,
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.close, size: 18),
                        tooltip: 'Quitar serie',
                        onPressed: () {
                          setState(() => exercise.sets.removeAt(i));
                          widget.onSetRemoved();
                        },
                      ),
                    ],
                  ),
                const SizedBox(height: 8),
                // El tipo de la serie que se va a apuntar
                Wrap(
                  spacing: 8,
                  children: [
                    for (final type in setTypes.entries)
                      ChoiceChip(
                        label: Text(type.value),
                        selected: _type == type.key,
                        onSelected: (_) => setState(() => _type = type.key),
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                // Formulario para apuntar una serie nueva
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _repsController,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(labelText: 'Reps', border: OutlineInputBorder(), isDense: true),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: _weightController,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        decoration: const InputDecoration(labelText: 'Peso (kg)', border: OutlineInputBorder(), isDense: true),
                      ),
                    ),
                    const SizedBox(width: 8),
                    // Es la acción principal de la tarjeta, así que va en el amarillo de Spotter (primaryContainer)
                    IconButton.filled(
                      icon: const Icon(Icons.add),
                      tooltip: 'Añadir serie',
                      onPressed: _addSet,
                      style: IconButton.styleFrom(
                        backgroundColor: Theme.of(context).colorScheme.primaryContainer,
                        foregroundColor: Theme.of(context).colorScheme.onPrimaryContainer,
                      ),
                    ),
                  ],
                ),
                if (_error != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// La etiqueta del estado de un ejercicio: "Hecho" o "Pendiente", con icono para no depender solo del color
class _StatusChip extends StatelessWidget {
  final String text;
  final IconData icon;
  // Los hechos van en el color de "conseguido" del tema
  final bool done;

  const _StatusChip({required this.text, required this.icon, this.done = false});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final success = dark ? AppColors.darkSuccess : AppColors.lightSuccess;
    final background = done ? success.withValues(alpha: 0.16) : scheme.surfaceContainerHighest;
    final foreground = done ? success : scheme.onSurfaceVariant;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(color: background, borderRadius: BorderRadius.circular(999)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: foreground),
          const SizedBox(width: 4),
          Text(text, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: foreground)),
        ],
      ),
    );
  }
}
