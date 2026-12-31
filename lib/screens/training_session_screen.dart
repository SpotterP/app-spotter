import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/achievements.dart';
import '../models/pending_session.dart';
import '../models/progress.dart';
import '../models/readiness.dart';
import '../models/music.dart';
import '../models/training.dart';
import '../models/training_draft.dart';
import '../models/workout.dart';
import '../providers/auth_provider.dart';
import '../services/health_sync_service.dart';
import '../services/home_widget_service.dart';
import '../services/music_service.dart';
import '../services/http_client.dart';
import '../services/pending_session_store.dart';
import '../services/rest_timer.dart';
import '../services/training_draft_store.dart';
import '../services/usage_tracker.dart';
import '../services/workout_lock_screen.dart';
import '../services/workout_service.dart';
import '../theme/app_palette.dart';
import '../widgets/elapsed_time.dart';
import '../widgets/current_exercise_card.dart';
import '../widgets/chrome_scaffold.dart';
import '../widgets/focus_body.dart';
import '../widgets/numeric_keypad.dart';
import '../widgets/readiness_card.dart';
import '../widgets/record_banner.dart';
import '../widgets/rest_timer_panel.dart';
import '../widgets/session_muscles_card.dart';
import '../widgets/session_progress_header.dart';
import 'exercise_picker_screen.dart';
import 'session_summary_screen.dart';
import '../widgets/chrome_card.dart';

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
  // El servicio de Health Connect / Apple Salud. Por defecto, el real; los tests ponen uno falso
  final HealthSyncService? healthService;

  const TrainingSessionScreen({super.key, this.workout, this.draft, this.healthService});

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

  // Modo enfoque: solo el ejercicio que toca, sus series, el descanso y el siguiente. La rutina completa
  // vuelve a un toque, con las series ya apuntadas intactas
  bool _focus = false;
  // El servicio de Health Connect / Apple Salud: envía el entreno si la persona lo tiene conectado
  late final HealthSyncService _health = widget.healthService ?? HealthSyncService();

  // Temporizador de descanso entre series. Vive mientras dura el entrenamiento, también minimizado
  late final RestTimer _restTimer;
  // true al salir con el entreno a medias: el temporizador no se para
  bool _minimized = false;
  // Lo último que se publicó en la pantalla de bloqueo, para no repetirlo con cada tick del descanso
  WorkoutLockState? _lockState;
  // true al guardar o descartar: ya no se publica nada más en la pantalla de bloqueo
  bool _lockCleared = false;
  // Casilla activa del teclado numérico propio (null cuando está oculto)
  NumericKeypadTarget? _keypad;

  // Lo que hizo la última vez en cada ejercicio de la rutina (la clave es el id del ejercicio)
  final Map<String, List<SessionSet>> _lastTime = {};
  // Última altura anotada para la máquina de cada ejercicio
  final Map<String, double> _lastHeight = {};

  // La playlist elegida para hoy, si hay cuenta de música conectada. Si no, es null y no se enseña nada
  MusicPlaylist? _playlist;
  // true si hay cuenta de música conectada: al guardar se pedirán las canciones del entreno
  bool _musicConnected = false;

  // Sube cada vez que se aplica el ajuste de la readiness: cambia las claves de las tarjetas para que
  // las tablas se vuelvan a montar con las series previstas nuevas
  int _planVersion = 0;

  // Aplica la propuesta de la readiness (bajar o subir una serie en cada ejercicio con series previstas).
  // Lo ya apuntado no se toca
  void _applyReadiness(String recommendation) {
    setState(() {
      for (final e in _exercises) {
        e.plannedSets = adjustedPlannedSets(e.plannedSets, recommendation);
        e.tableRows = null;
      }
      _planVersion++;
    });
    _saveDraft();
    _publishLock();
  }

  // El aviso de récord que se ha cerrado (su texto): no vuelve a salir hasta que cambie el récord
  String? _closedRecord;

  @override
  void initState() {
    super.initState();
    UsageTracker.instance.screen('Entrenamiento');
    // Con borrador se continúa uno que ya se había apuntado como empezado
    if (widget.draft == null) UsageTracker.instance.workoutStarted();
    final kept = widget.draft == null ? null : TrainingDraftStore.takeRestTimer();
    _restTimer = kept ?? (RestTimer()..load());
    // Con borrador, partimos de lo que había apuntado. Con rutina, de sus ejercicios y de lo que tenía previsto en cada uno
    _exercises = widget.draft != null
        ? widget.draft!.exercises
        : (widget.workout?.exercises ?? []).map((e) => ActiveExercise(exercise: e.exercise, plannedSets: e.sets, plannedReps: e.reps, supersetGroup: e.supersetGroup)).toList();
    _loadLastTime();
    _loadMusic();
    // El descanso avisa cada 250 ms: solo se publica en la pantalla de bloqueo si cambia de verdad algo
    _restTimer.addListener(_onRestTimerChanged);
    _publishLock();
  }

  // Cambia el descanso: se vuelve a calcular lo que se enseña en la pantalla de bloqueo
  void _onRestTimerChanged() => _publishLock();

  // Publica el ejercicio, la serie y el descanso en la pantalla de bloqueo (o lo quita si no hay ejercicios)
  void _publishLock() {
    if (_lockCleared) return;

    final state = buildWorkoutLockState(
      exercises: _exercises,
      routineName: _workoutName,
      restState: _restTimer.state,
      restEndsAt: _restTimer.endsAt,
      restTotal: _restTimer.duration,
      restRemaining: _restTimer.remaining,
    );

    if (state == null) {
      if (_lockState == null) return;
      _lockState = null;
      unawaited(WorkoutLockScreen.clear());
      unawaited(HomeWidgetService.clear());
      return;
    }
    if (state == _lockState) return;
    _lockState = state;
    unawaited(WorkoutLockScreen.show(state));
    // El widget de la pantalla de inicio enseña el mismo entreno en curso
    unawaited(HomeWidgetService.publishWorkout(state));
  }

  // Al guardar o descartar el entreno se quita de la pantalla de bloqueo y el widget de inicio
  // vuelve a la rutina de hoy (la del entreno si venía de una rutina; al volver a Entrenar se refresca)
  void _clearLock() {
    _lockState = null;
    _lockCleared = true;
    unawaited(WorkoutLockScreen.clear());
    unawaited(_publishHomePlanned());
  }

  // El widget de inicio vuelve a planned: con la rutina del entreno (si venía de una), o con su nombre
  // si se continúa un borrador; sin ninguno, planned sin rutina
  Future<void> _publishHomePlanned() async {
    final workout = widget.workout;
    if (workout != null) return HomeWidgetService.publishPlanned(workout);
    await HomeWidgetService.publish(HomeWidgetState.planned(routineName: _workoutName));
  }

  // Pide si hay cuenta de música conectada y su playlist del entreno (GET /users/me/music).
  // Si falla o no hay música, el entrenamiento sigue igual: la playlist es opcional
  Future<void> _loadMusic() async {
    final auth = context.read<AuthProvider>();

    try {
      final status = await MusicService.status(auth);
      if (!mounted) return;
      setState(() {
        _musicConnected = status.connected;
        _playlist = status.connected ? status.playlist : null;
      });
    } catch (_) {
      // Sin música no se enseña nada y el entreno sigue
    }
  }

  // Pide al servidor las canciones que sonaron en el entreno, sin bloquear el guardado:
  // si falla (Spotify caído, sin conexión...), el entreno ya está guardado igual
  Future<void> _attachTracks(AuthProvider auth, String sessionId) async {
    try {
      await MusicService.attachSessionTracks(auth, sessionId);
    } catch (_) {
      // Las canciones son un extra: el entreno ya está guardado
    }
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
          if (item.id.isNotEmpty && item.height != null) _lastHeight.putIfAbsent(item.id, () => item.height!);
        }
      }
    });
  }

  @override
  void dispose() {
    _restTimer.removeListener(_onRestTimerChanged);
    if (_minimized) {
      TrainingDraftStore.keepRestTimer(_restTimer);
    } else {
      _restTimer.dispose();
    }
    super.dispose();
  }

  // Al marcar una serie, se cierra el teclado para dejar el temporizador visible y el descanso arranca solo
  // (si Marta lo tiene activado). También se repinta la pantalla para que el resumen y la figura cuenten la serie
  void _onSetAdded(ActiveExercise exercise) {
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() => _keypad = null);
    _saveDraft();
    // En una superserie no se descansa hasta cerrar la vuelta
    if (_restTimer.autoStart && TrainingProgress(_exercises).restsAfter(exercise)) _restTimer.start(_restTimer.timeFor(exercise.exercise.id));
    _publishLock();
  }

  // Al desmarcar, corregir o quitar una serie solo se repinta (el temporizador no arranca)
  void _onSetRemoved() {
    setState(() {});
    _saveDraft();
    _publishLock();
  }

  // Guarda en el móvil lo que lleva el entrenamiento, para no perderlo. Sin sesión no hay a nombre de quién guardarlo
  void _saveDraft() {
    final user = context.read<AuthProvider>().user;
    if (user == null) return;

    TrainingDraftStore.save(TrainingDraft(userId: user.id, workoutId: _workoutId, workoutName: _workoutName, startedAt: _startedAt, exercises: _exercises));
  }

  // Sale sin terminar: el entreno se queda en la barra de abajo
  void _minimize() {
    if (_saving) return;
    _minimized = true;
    _saveDraft();
    Navigator.of(context).pop();
  }

  // Abre el selector de ejercicios y añade el elegido al final del entrenamiento
  Future<void> _addExercise() async {
    final chosen = await Navigator.of(context).push<Exercise>(
      MaterialPageRoute(builder: (_) => ExercisePickerScreen(selectedIds: _exercises.map((e) => e.exercise.id).toSet())),
    );

    if (chosen != null) {
      setState(() => _exercises.add(ActiveExercise(exercise: chosen)));
      _saveDraft();
      _publishLock();
    }
  }

  // Quita un ejercicio del entrenamiento en curso sin perder los demás ni cerrar el entreno
  void _removeExercise(ActiveExercise exercise) {
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      _exercises.remove(exercise);
      _keypad = null;
    });
    _saveDraft();
    _publishLock();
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
      UsageTracker.instance.workoutDiscarded();
      await TrainingDraftStore.clear();
      _clearLock();
      if (mounted) Navigator.of(context).pop();
    }
  }

  // Manda el entreno a Health Connect o Apple Salud, si la persona lo tiene conectado.
  // El id es la hora en que empezó (como en los entrenos pendientes), así no se envía dos veces
  Future<void> _sendToHealth(DateTime finishedAt) async {
    await _health.syncWorkout(
      sessionId: _startedAt.toUtc().millisecondsSinceEpoch.toString(),
      title: _workoutName ?? 'Entrenamiento de Spotter',
      startTime: _startedAt,
      endTime: finishedAt,
    );
  }

  // Guarda el entrenamiento (POST /users/me/sessions) y vuelve al inicio
  Future<void> _finish() async {
    // Si no se ha apuntado ninguna serie no hay nada que guardar
    if (_exercises.every((e) => e.sets.isEmpty)) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Apunta al menos una serie antes de finalizar')));
      return;
    }

    // Antes de guardar sale la pantalla de resumen, con las cifras, récord, nota, estrellas y agujetas
    final record = sessionRecord(_exercises, _lastTime);
    final summary = await showSessionSummary(
      context,
      startedAt: _startedAt,
      exercises: _exercises,
      recordText: record == null ? null : '${record.name} · ${formatWeight(record.weight)} kg × ${record.reps}',
    );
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
        location: summary.location,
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
          location: summary.location,
          soreness: summary.soreness,
        ));
        // Cuenta como terminado ahora: cuando se suba no se vuelve a apuntar
        UsageTracker.instance.workoutFinished();
        await TrainingDraftStore.clear();
        _clearLock();
        messenger.showSnackBar(const SnackBar(content: Text('Sin conexión: el entrenamiento queda guardado y se subirá cuando vuelva la red')));
        if (mounted) Navigator.of(context).pop();
        return;
      }

      messenger.showSnackBar(SnackBar(content: Text(e.message)));
      setState(() => _saving = false);
      return;
    }

    UsageTracker.instance.workoutFinished();
    // Ya está en el servidor: el borrador sobra y la pantalla de bloqueo también
    await TrainingDraftStore.clear();
    _clearLock();
    // Se envía a la app de salud sin esperar: si falla allí, el entreno ya está guardado en Spotter
    unawaited(_sendToHealth(finishedAt));
    // Con música conectada se piden las canciones del entreno en segundo plano (si falla, no pasa nada)
    final sessionId = saved.sessionId;
    if (_musicConnected && sessionId != null) unawaited(_attachTracks(auth, sessionId));
    messenger.showSnackBar(const SnackBar(content: Text('Entrenamiento guardado')));

    // Si el entreno venía de una rutina, se le pregunta qué hacer con ella: mantenerla como estaba
    // o dejarla con los ejercicios que hizo hoy. El entreno ya está guardado como sea
    final workoutId = _workoutId;
    if (workoutId != null && mounted) {
      final workoutName = _workoutName ?? workoutId;
      final update = await _askUpdateRoutine(workoutName);
      if (update == true) {
        try {
          await WorkoutService.updateMyWorkoutFromSession(auth, id: workoutId, name: workoutName, exercises: _exercises);
          messenger.showSnackBar(const SnackBar(content: Text('Rutina actualizada')));
        } on ApiException catch (e) {
          // Si la rutina no se puede actualizar se avisa: el entreno ya está guardado
          messenger.showSnackBar(SnackBar(content: Text(e.message)));
        }
      }
    }

    if (saved.records.isNotEmpty && mounted) await _showRecords(saved.records);
    if (saved.achievements.isNotEmpty && mounted) await _showAchievements(saved.achievements);
    if (mounted) Navigator.of(context).pop();
  }

  // Pregunta qué hacer con la rutina de la que venía el entreno: mantenerla como estaba o dejarla
  // con los ejercicios que se hicieron hoy. true: guardarlos; false o cerrar sin elegir: mantenerla
  Future<bool?> _askUpdateRoutine(String workoutName) {
    return showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Row(children: [Icon(Icons.fitness_center, color: dialogContext.palette.accent), const SizedBox(width: 8), const Text('¿Y la rutina?')]),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('El entrenamiento ya está guardado. ¿Quieres que «$workoutName» se quede con los ejercicios que hiciste hoy?'),
            const SizedBox(height: 16),
            FilledButton(onPressed: () => Navigator.of(dialogContext).pop(true), child: const Text('Guardar los ejercicios que hice en la rutina')),
            const SizedBox(height: 8),
            TextButton(onPressed: () => Navigator.of(dialogContext).pop(false), child: const Text('Mantener la rutina original')),
          ],
        ),
      ),
    );
  }

  // Avisa de los logros de peso que ha conseguido: el ejercicio y el peso del hito
  Future<void> _showAchievements(List<NewAchievement> achievements) {
    return showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Row(children: [Icon(Icons.military_tech, color: context.palette.accent), const SizedBox(width: 8), const Text('¡Nuevo logro!')]),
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
        title: Row(children: [Icon(Icons.emoji_events, color: context.palette.accent), const SizedBox(width: 8), const Text('¡Nuevo récord!')]),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [for (final r in records) Text('${r.name}: ${r.reps} x ${formatWeight(r.weight)} kg')],
        ),
        actions: [TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Genial'))],
      ),
    );
  }

  // Lo que necesita la tabla de un ejercicio: lo de la última vez y qué hacer al apuntar series o quitar el ejercicio
  ExerciseTableData _tableData(ActiveExercise exercise) => ExerciseTableData(
        lastSets: _lastTime[exercise.exercise.id],
        lastHeight: _lastHeight[exercise.exercise.id],
        onSetDone: () => _onSetAdded(exercise),
        onChanged: _onSetRemoved,
        restTimer: _restTimer,
        onKeypadTarget: (target) => setState(() => _keypad = target),
        onRemove: () => _removeExercise(exercise),
      );

  // Las tarjetas de los ejercicios en orden. Los de una misma superserie seguidos van juntos en una sola tarjeta
  List<Widget> _items(TrainingProgress progress, ActiveExercise? current) {
    final items = <Widget>[];
    var i = 0;

    while (i < _exercises.length) {
      final exercise = _exercises[i];
      final group = exercise.supersetGroup;
      var end = i + 1;
      while (group != null && end < _exercises.length && _exercises[end].supersetGroup == group) {
        end++;
      }

      if (group != null && end - i > 1) {
        items.add(SupersetGroupCard(key: ValueKey('group-$group-${exercise.exercise.id}-$_planVersion'), group: group, exercises: _exercises.sublist(i, end), current: current, dataFor: _tableData));
      } else {
        items.add(SessionExerciseItem(key: ValueKey('${exercise.exercise.id}-$_planVersion'), exercise: exercise, isCurrent: identical(exercise, current), data: _tableData(exercise)));
      }
      i = end;
    }
    return items;
  }

  @override
  Widget build(BuildContext context) {
    final progress = TrainingProgress(_exercises);
    final current = progress.current;
    final record = sessionRecord(_exercises, _lastTime);

    // canPop false: el botón de atrás del móvil minimiza, igual que la cruz
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _minimize();
      },
      child: ChromeScaffold(
        // Arriba: minimizar, el nombre con el tiempo que lleva y Finalizar
        appBar: AppBar(
          leading: IconButton(icon: const Icon(Icons.keyboard_arrow_down), tooltip: 'Minimizar', onPressed: _minimize),
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(_workoutName ?? 'Entrenamiento libre', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
              // En un móvil estrecho el tiempo se encoge en vez de desbordarse
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Row(
                  children: [
                    const Icon(Icons.schedule, size: 12),
                    const SizedBox(width: 4),
                    ElapsedTime(since: _startedAt, style: const TextStyle(fontSize: 12)),
                    const Text(' en curso', style: TextStyle(fontSize: 12)),
                  ],
                ),
              ),
            ],
          ),
          actions: [
            IconButton(
              icon: Icon(_focus ? Icons.view_list_outlined : Icons.center_focus_strong),
              tooltip: _focus ? 'Rutina completa' : 'Modo enfoque',
              onPressed: () => setState(() => _focus = !_focus),
            ),
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: FilledButton(onPressed: _saving ? null : _finish, child: Text(_saving ? 'Guardando…' : 'Finalizar')),
            ),
          ],
        ),
        // Los ajustes del descanso van arriba; la cuenta atrás, fija abajo para tenerla a la vista
        body: Column(
          children: [
            Expanded(
              child: _focus
                  ? SingleChildScrollView(
                      padding: const EdgeInsets.all(16),
                      child: FocusBody(
                        progress: progress,
                        dataFor: _tableData,
                        onShowAll: () => setState(() => _focus = false),
                        onFinish: _saving ? () {} : _finish,
                      ),
                    )
                  : ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  // La playlist elegida para hoy, si hay música conectada y playlist
                  if (_playlist != null) ...[
                    _PlaylistCard(playlist: _playlist!),
                    const SizedBox(height: 12),
                  ],
                  // La readiness solo al empezar un entrenamiento nuevo, no al continuar un borrador
                  if (widget.draft == null)
                    ReadinessCard(canAdjust: _exercises.any((e) => e.plannedSets != null), onApply: _applyReadiness, healthService: _health),
                  // Sin ejercicios no hay nada que contar ni figura: solo el aviso
                  if (_exercises.isEmpty) const Text('Entrenamiento vacío. Añade el primer ejercicio.') else SessionProgressHeader(progress: progress),
                  if (record != null && RecordBanner.textFor(record) != _closedRecord)
                    RecordBanner(record: record, onClose: () => setState(() => _closedRecord = RecordBanner.textFor(record))),
                  RestTimerSettings(timer: _restTimer),
                  ..._items(progress, current),
                  if (_exercises.isNotEmpty) SessionMusclesCard(progress: progress),
                  const SizedBox(height: 8),
                  OutlinedButton.icon(onPressed: _addExercise, icon: const Icon(Icons.add), label: const Text('Añadir ejercicio')),
                  const SizedBox(height: 16),
                  TextButton(
                    onPressed: _saving ? null : _cancel,
                    child: Text('Descartar entrenamiento', style: TextStyle(color: Theme.of(context).colorScheme.error)),
                  ),
                ],
              ),
            ),
            SafeArea(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  RestTimerPanel(timer: _restTimer),
                  if (_keypad != null) NumericKeypad(target: _keypad!, onHide: () => setState(() => _keypad = null)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}


// La playlist que va a sonar durante el entreno, arriba del todo si hay cuenta de música conectada
class _PlaylistCard extends StatelessWidget {
  final MusicPlaylist playlist;

  const _PlaylistCard({required this.playlist});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return ChromeCard(
      margin: EdgeInsets.zero,
      child: ListTile(
        leading: Icon(Icons.music_note, color: scheme.primary),
        title: Text(playlist.name),
        subtitle: const Text('Playlist del entreno'),
      ),
    );
  }
}
