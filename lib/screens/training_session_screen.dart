import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/pending_session.dart';
import '../models/progress.dart';
import '../models/music.dart';
import '../models/training.dart';
import '../models/training_draft.dart';
import '../models/workout.dart';
import '../providers/auth_provider.dart';
import '../services/health_sync_service.dart';
import '../services/music_service.dart';
import '../services/http_client.dart';
import '../services/pending_session_store.dart';
import '../services/rest_timer.dart';
import '../services/training_draft_store.dart';
import '../services/usage_tracker.dart';
import '../services/workout_service.dart';
import '../utils/weight_load.dart';
import '../widgets/chrome_scaffold.dart';
import '../widgets/exercise_media.dart';
import '../widgets/kit/kit.dart';
import '../widgets/readiness_card.dart';
import '../widgets/record_banner.dart';
import '../widgets/session/saved_dialogs.dart';
import '../widgets/session/session_actions.dart';
import '../widgets/session/session_body.dart';
import '../widgets/session/session_console.dart';
import '../widgets/session/session_controller.dart';
import '../widgets/session/session_header.dart';
import '../widgets/session/session_rows.dart';
import '../widgets/session/session_sheets.dart';
import '../widgets/session/set_rows.dart';
import '../widgets/session_progress_header.dart';
import '../widgets/set_table.dart';
import 'exercise_picker_screen.dart';
import 'session_summary_screen.dart';

// Entrenamiento en curso. Si recibe una rutina, enseña sus ejercicios en orden con las series y
// repeticiones previstas. Si no (workout null), empieza vacío y se van añadiendo ejercicios.
// Se ve un ejercicio cada vez: arriba los tramos de todo el entreno, en medio sus series y abajo el
// panel de la serie que toca (o el descanso). Al finalizar se guarda (POST /users/me/sessions).
// Mientras se entrena, lo apuntado se guarda en el móvil: si se cierra la app o falla el guardado, se puede
// continuar después con un borrador (draft). Se borra al guardar el entrenamiento o al descartarlo.
class TrainingSessionScreen extends StatefulWidget {
  final Workout? workout;
  // Un entrenamiento a medias que se continúa. Si lo hay, manda sobre la rutina
  final TrainingDraft? draft;
  // Repetir un entrenamiento de antes: sus ejercicios y series previstas, vacíos de series hechas.
  // Manda sobre la rutina y trae la suya para que el entreno cuente igual que desde el plan
  final RepeatWorkout? repeat;
  // El servicio de Health Connect / Apple Salud. Por defecto, el real; los tests ponen uno falso
  final HealthSyncService? healthService;

  const TrainingSessionScreen({super.key, this.workout, this.draft, this.repeat, this.healthService});

  @override
  State<TrainingSessionScreen> createState() => _TrainingSessionScreenState();
}

class _TrainingSessionScreenState extends State<TrainingSessionScreen> {
  // Momento en que se empezó el entrenamiento (el del borrador, si se continúa uno)
  late final DateTime _startedAt = widget.draft?.startedAt ?? DateTime.now();

  // La rutina que se hace y su nombre. Salen del borrador, de la rutina elegida o del entreno que se repite;
  // son null en un entrenamiento libre
  String? get _workoutId => widget.draft != null ? widget.draft!.workoutId : (widget.workout?.id ?? widget.repeat?.routineId);
  String? get _workoutName => widget.draft != null ? widget.draft!.workoutName : (widget.workout?.name ?? widget.repeat?.routineName);

  // Los ejercicios, la serie que toca, el descanso y el teclado
  late final SessionController _session;
  List<ActiveExercise> get _exercises => _session.exercises;

  bool _saving = false;
  // El servicio de Health Connect / Apple Salud: envía el entreno si la persona lo tiene conectado
  late final HealthSyncService _health = widget.healthService ?? HealthSyncService();
  // true al salir con el entreno a medias: el temporizador no se para
  bool _minimized = false;
  // Para saber cuánto ocupa el panel y poner los avisos por encima
  final GlobalKey _consoleKey = GlobalKey();

  // Lo que hizo la última vez en cada ejercicio de la rutina (la clave es el id del ejercicio)
  final Map<String, List<SessionSet>> _lastTime = {};

  // La playlist elegida para hoy, si hay cuenta de música conectada. Si no, es null y no se enseña nada
  MusicPlaylist? _playlist;
  // true si hay cuenta de música conectada: al guardar se pedirán las canciones del entreno
  bool _musicConnected = false;

  // El aviso de récord que se ha cerrado (su texto): no vuelve a salir hasta que cambie el récord
  String? _closedRecord;

  // La serie que se llevó a la vista al abrirse el teclado (o al cambiarse a otra): al abrirlo el
  // hueco de la lista se queda pequeño y no se recoloca solo (#363)
  SetPlace? _broughtIntoView;

  @override
  void initState() {
    super.initState();
    UsageTracker.instance.screen('Entrenamiento');
    // Con borrador se continúa uno que ya se había apuntado como empezado
    if (widget.draft == null) UsageTracker.instance.workoutStarted();
    final kept = widget.draft == null ? null : TrainingDraftStore.takeRestTimer();
    _session = SessionController(
      // Con borrador, partimos de lo que había apuntado. Al repetir uno de antes, de sus ejercicios ya
      // montados. Con rutina, de sus ejercicios y de lo que tenía previsto en cada uno
      exercises: widget.repeat != null
          ? widget.repeat!.exercises
          : widget.draft != null
              ? widget.draft!.exercises
              : (widget.workout?.exercises ?? []).map((e) => ActiveExercise(exercise: e.exercise, plannedSets: e.sets, plannedReps: e.reps, supersetGroup: e.supersetGroup)).toList(),
      restTimer: kept ?? (RestTimer()..load()),
      saveDraft: _saveDraft,
      workout: widget.workout,
      routineName: _workoutName,
    )..addListener(_repaint);
    _loadLastTime();
    _loadMusic();
  }

  void _repaint() {
    if (mounted) setState(() {});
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

    // Vienen de la más nueva a la más antigua: la primera vez que sale un ejercicio es su última vez
    for (final session in sessions) {
      for (final item in session.exercises) {
        if (item.id.isNotEmpty && item.sets.isNotEmpty) _lastTime.putIfAbsent(item.id, () => item.sets);
        if (item.id.isNotEmpty && item.height != null) _session.lastHeight.putIfAbsent(item.id, () => item.height!);
      }
    }
    _session.setLastTime(_lastTime);
  }

  @override
  void dispose() {
    _session.removeListener(_repaint);
    if (_minimized) {
      TrainingDraftStore.keepRestTimer(_session.restTimer);
    } else {
      _session.restTimer.dispose();
    }
    _session.dispose();
    super.dispose();
  }

  // Un aviso corto por encima del panel
  void _notice(String message, {VoidCallback? onUndo}) {
    showNotice(context, message, onUndo: onUndo, bottom: (_consoleKey.currentContext?.size?.height ?? 0) + 12);
  }

  // Marca la serie y lleva la lista hasta la siguiente
  void _done(SetPlace place) {
    if (!_session.mark(place)) {
      _notice('Escribe las repeticiones (1 o más) y el peso en kg (0 o más)');
      return;
    }
    _showTarget();
  }

  void _toggle(SetRows rows, int index) {
    if (rows.rows[index].done) return _session.unmark(rows, index);
    _done((rows: rows, index: index));
  }

  // Lleva la lista hasta la serie dada, si no se ve
  void _ensureVisible(SetPlace? place) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || place == null) return;
      final row = SetTable.rowKey(place.rows.rows[place.index]).currentContext;
      if (row == null) return;
      Scrollable.ensureVisible(
        row,
        duration: MediaQuery.disableAnimationsOf(context) ? Duration.zero : const Duration(milliseconds: 250),
        alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
      );
    });
  }

  // Lleva la lista hasta la serie que toca, si no se ve
  void _showTarget() => _ensureVisible(_session.target);

  Future<void> _openSet(SetRows rows, int index) => openSetSheet(context, _session, rows, index, onDelete: () => _delete(rows, index));

  // Borra una serie, con «Deshacer». Sin series, el ejercicio también se va
  void _delete(SetRows rows, int index) {
    if (index < 0) return;
    if (rows.rows.length == 1) return _removeExercise(rows.exercise);

    final undo = _session.removeSet(rows, index);
    _notice('Serie ${index + 1} borrada', onUndo: () {
      if (mounted && !_saving) undo();
    });
  }

  void _removeExercise(ActiveExercise exercise) {
    final undo = _session.removeExercise(exercise);
    _notice('${exercise.exercise.displayName()}, quitado', onUndo: () {
      if (mounted && !_saving) undo();
    });
  }

  Future<void> _openOptions(ActiveExercise exercise) async {
    _session.hideKeypad();
    final option = await showOptionsSheet(
      context,
      exercise: exercise,
      timer: _session.restTimer,
      lastHeight: _session.lastHeight[exercise.exercise.id],
      onHeight: _session.changed,
    );
    if (!mounted || option == null) return;

    switch (option) {
      case ExerciseOption.howTo:
        showExerciseMediaSheet(context, exercise);
      case ExerciseOption.replace:
        await _replaceExercise(exercise);
      case ExerciseOption.add:
        await _addExercise();
      case ExerciseOption.remove:
        _removeExercise(exercise);
    }
  }

  // La rutina completa en una hoja
  Future<void> _openList() async {
    _session.hideKeypad();
    final chosen = await showExercisesSheet(context, name: _workoutName ?? 'Entrenamiento libre', exercises: _exercises, rows: _session.rows);
    if (!mounted || chosen == null) return;
    if (chosen.add) return _addExercise();
    _session.select(chosen.exercise!);
  }

  // «Acabar»: con todo hecho se va directo al resumen; si no, se pregunta antes
  Future<void> _askFinish() async {
    _session.hideKeypad();
    final all = _session.allRows;
    final total = all.fold(0, (sum, rows) => sum + rows.rows.length);
    final done = all.fold(0, (sum, rows) => sum + rows.doneCount);
    if (done > 0 && done == total) return _finish();

    final choice = await showFinishSheet(context, done: done, total: total);
    if (!mounted) return;
    if (choice == FinishChoice.finish) await _finish();
    if (choice == FinishChoice.discard) await _cancel();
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
    _session.hideKeypad();
    final chosen = await Navigator.of(context).push<Exercise>(
      MaterialPageRoute(builder: (_) => ExercisePickerScreen(selectedIds: _exercises.map((e) => e.exercise.id).toSet())),
    );

    if (chosen != null) _session.addExercise(chosen);
  }

  // Pone las dos series de calentamiento que propone la app: la mitad y el 70 % de la primera
  // serie de trabajo. Solo salen mientras el ejercicio no tenga ya calentamiento
  void _addWarmup(SetRows rows) {
    final weights = _session.addWarmup(rows);
    if (weights.isEmpty) return;
    _notice('Calentamiento: ${kilos(weights.first)} y ${kilos(weights.last)} kg');
    _showTarget();
  }

  // Abre el selector y cambia el ejercicio por el elegido, en el mismo sitio de la lista
  Future<void> _replaceExercise(ActiveExercise current) async {
    _session.hideKeypad();
    final chosen = await Navigator.of(context).push<Exercise>(
      MaterialPageRoute(builder: (_) => ExercisePickerScreen(selectedIds: _exercises.map((e) => e.exercise.id).toSet())),
    );
    if (!mounted || chosen == null || chosen.id == current.exercise.id) return;

    final undo = _session.replaceExercise(current, chosen);
    _notice('${current.exercise.displayName()} sustituido por ${chosen.displayName()}', onUndo: () {
      if (mounted && !_saving) undo();
    });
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
      _session.clearLock();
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
        _session.clearLock();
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
    _session.clearLock();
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
      final update = await askUpdateRoutine(context, workoutName);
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

    // Récords y logros nuevos: dentro de la pantalla de marcas (tarjetas, como en el resumen),
    // no en dos diálogos seguidos con «Genial» (#354). Si no hubo ninguno, no se abre nada
    if ((saved.records.isNotEmpty || saved.achievements.isNotEmpty) && mounted) {
      await showSavedMarks(context, records: saved.records, achievements: saved.achievements);
    }
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final viewed = _session.viewed;
    final target = _session.target;
    final shown = _session.typing ?? target;
    final record = sessionRecord(_exercises, _lastTime);

    // Con el teclado abierto, la lista se recoloca hasta la serie que se está editando: el hueco
    // que queda por encima del teclado es pequeño y la serie puede quedarse fuera (#363)
    final keypad = _session.keypad;
    if (keypad == null) {
      _broughtIntoView = null;
    } else if (_session.typing != _broughtIntoView) {
      _broughtIntoView = _session.typing;
      _ensureVisible(_session.typing);
    }

    // canPop false: el botón de atrás del móvil minimiza, igual que la flecha
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _minimize();
      },
      child: ChromeScaffold(
        body: SafeArea(
          bottom: false,
          child: LayoutBuilder(
            builder: (context, constraints) => Column(
              children: [
                SessionHeader(
                  name: _workoutName ?? 'Entrenamiento libre',
                  startedAt: _startedAt,
                  saving: _saving,
                  onMinimize: _minimize,
                  onMusic: _playlist == null ? null : () => showMusicSheet(context, playlist: _playlist!, routineName: _workoutName),
                  onList: _openList,
                  onFinish: _askFinish,
                ),
                if (viewed != null)
                  SessionProgressHeader(
                    exercises: _session.allRows,
                    current: _session.rows.of(viewed),
                    target: target == null ? null : (target.rows, target.index),
                    onSelect: (chosen) => _session.select(chosen.exercise),
                  ),
                Expanded(
                  key: const ValueKey('session-body'),
                  child: SessionBody(
                    session: _session,
                    // La readiness solo al empezar un entrenamiento nuevo, no al continuar un borrador
                    readiness: widget.draft != null
                        ? null
                        : ReadinessCard(canAdjust: _exercises.any((e) => e.plannedSets != null), onApply: _session.applyReadiness, healthService: _health),
                    onOptions: _openOptions,
                    onSet: _openSet,
                    onToggle: _toggle,
                    onDelete: _delete,
                    onAddExercise: _addExercise,
                    onAddWarmup: _addWarmup,
                  ),
                ),
                if (viewed != null)
                  // En pantallas bajas el panel no se come las series: se desplaza por dentro
                  ConstrainedBox(
                    key: _consoleKey,
                    constraints: BoxConstraints(maxHeight: constraints.maxHeight * 0.72),
                    child: SingleChildScrollView(
                      child: SessionConsole(
                        timer: _session.restTimer,
                        memory: _session.memory,
                        viewed: viewed,
                        target: shown,
                        keypad: _session.keypad,
                        editing: _session.editing,
                        saving: _saving,
                        lastHeight: _session.lastHeight[shown?.rows.exercise.exercise.id],
                        banner: record == null || RecordBanner.textFor(record) == _closedRecord
                            ? null
                            : RecordBanner(record: record, onClose: () => setState(() => _closedRecord = RecordBanner.textFor(record))),
                        onDone: _done,
                        onChanged: (_) => _session.changed(),
                        onEdit: _session.edit,
                        onLoad: (place) => openLoadSheet(context, _session, place),
                        onSet: (place) => _openSet(place.rows, place.index),
                        onEditing: _session.setEditing,
                        onHideKeypad: _session.hideKeypad,
                        onAddSet: () => _session.addSet(_session.rows.of(viewed)),
                        onAddExercise: _addExercise,
                        onFinish: _finish,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
