import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../models/progress.dart';
import '../../models/readiness.dart';
import '../../models/training.dart';
import '../../models/workout.dart';
import '../../services/home_widget_service.dart';
import '../../services/rest_timer.dart';
import '../../services/workout_lock_screen.dart';
import '../../utils/equipment.dart';
import '../load/load_memory.dart';
import '../numeric_keypad.dart';
import 'session_rows.dart';
import 'set_rows.dart';

// El estado del entreno en marcha: los ejercicios, cuál se ve, qué serie toca, el descanso, el
// teclado y lo que se enseña en la pantalla de bloqueo. La pantalla se repinta cuando avisa
class SessionController extends ChangeNotifier {
  SessionController({required this.exercises, required this.restTimer, required this.saveDraft, this.workout, this.routineName}) {
    _selected = nextSet(allRows, 0)?.rows.exercise;
    _restState = restTimer.state;
    // El descanso avisa cada 250 ms: solo se publica en la pantalla de bloqueo si cambia de verdad algo
    restTimer.addListener(_onRestTimerChanged);
    memory.load().then((_) => _notify());
    publishLock();
  }

  // Ejercicios del entrenamiento, en orden
  final List<ActiveExercise> exercises;
  // Temporizador de descanso entre series. Vive mientras dura el entrenamiento, también minimizado
  final RestTimer restTimer;
  // Guarda en el móvil lo que lleva el entrenamiento
  final VoidCallback saveDraft;
  // La rutina de la que sale el entreno. Es null en uno libre o al continuar un borrador
  final Workout? workout;
  final String? routineName;

  // Las filas de series de cada ejercicio
  final SessionRows rows = SessionRows();
  // La barra y los discos puestos en cada ejercicio
  final LoadMemory memory = LoadMemory();
  // Última altura anotada para la máquina de cada ejercicio
  final Map<String, double> lastHeight = {};

  // El ejercicio que se está viendo
  ActiveExercise? _selected;
  // Durante el descanso, true si se está preparando la serie siguiente en vez de ver el reloj
  bool editing = false;
  // Casilla activa del teclado numérico propio y su serie (null cuando está oculto)
  NumericKeypadTarget? keypad;
  SetPlace? typing;
  late RestTimerState _restState;
  // Lo último que se publicó en la pantalla de bloqueo, para no repetirlo con cada tick del descanso
  WorkoutLockState? _lockState;
  // true al guardar o descartar: ya no se publica nada más en la pantalla de bloqueo
  bool _lockCleared = false;
  bool _disposed = false;

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  List<SetRows> get allRows => [for (final e in exercises) rows.of(e)];

  // El ejercicio que se ve: el elegido o, si ya no está, el primero. Es null sin ejercicios
  ActiveExercise? get viewed {
    if (exercises.isEmpty) return null;
    return exercises.contains(_selected) ? _selected : exercises.first;
  }

  // La serie que toca, mirando desde el ejercicio que se ve. Es null si están todas hechas
  SetPlace? get target {
    final now = viewed;
    return now == null ? null : nextSet(allRows, exercises.indexOf(now));
  }

  bool get resting => restTimer.state == RestTimerState.running || restTimer.state == RestTimerState.paused;

  // Pasa a enseñar el ejercicio de la serie que toca
  void _advance() => _selected = target?.rows.exercise ?? _selected;

  // Si el descanso ha terminado, se pasa a la serie que toca
  void _onRestTimerChanged() {
    final state = restTimer.state;
    if (state != _restState) {
      final ended = (_restState == RestTimerState.running || _restState == RestTimerState.paused) && !resting;
      _restState = state;
      if (ended) {
        editing = false;
        _advance();
      }
      _notify();
    }
    publishLock();
  }

  // Lo que hizo la última vez en cada ejercicio y la altura que anotó
  void setLastTime(Map<String, List<SessionSet>> sets) {
    rows.lastTime = sets;
    _notify();
  }

  // Ha cambiado lo apuntado sin marcar ninguna serie nueva: se repinta y se guarda
  void changed() {
    _notify();
    saveDraft();
    publishLock();
  }

  // Marca una serie con lo escrito o lo que sale en gris. Es false si le falta un dato.
  // El descanso arranca solo y en una superserie se pasa directamente al otro ejercicio
  bool mark(SetPlace place) {
    if (!place.rows.mark(place.index)) return false;

    final exercise = place.rows.exercise;
    hideKeypad();
    editing = false;
    _selected = exercise;
    saveDraft();
    // En una superserie no se descansa hasta cerrar la vuelta. Tampoco si era la última prevista
    final rests = TrainingProgress(exercises).restsAfter(exercise);
    if (!rests || (target == null && exercise.plannedSets != null)) {
      restTimer.cancel();
    } else if (restTimer.autoStart) {
      restTimer.start(restTimer.timeFor(exercise.exercise.id));
    }
    if (!resting) _advance();
    _notify();
    publishLock();
    return true;
  }

  void unmark(SetRows table, int index) {
    table.unmark(index);
    changed();
  }

  // Quita una serie que no es la única de su ejercicio. Devuelve cómo deshacerlo
  VoidCallback removeSet(SetRows table, int index) {
    hideKeypad();
    final data = table.removeAt(index);
    if (target == null) restTimer.cancel();
    changed();
    return () {
      table.insert(index, data);
      changed();
    };
  }

  void addSet(SetRows table) {
    table.add();
    changed();
  }

  // Propone el calentamiento del ejercicio: dos series con el 50 % y el 70 % de su primera serie
  // de trabajo. Devuelve los pesos puestos, o vacío si todavía no hay peso del que sacarlos
  List<double> addWarmup(SetRows table) {
    hideKeypad();
    final weights = table.addWarmup();
    if (weights.isNotEmpty) changed();
    return weights;
  }

  void addExercise(Exercise chosen) {
    final exercise = ActiveExercise(exercise: chosen);
    exercises.add(exercise);
    _selected = exercise;
    changed();
  }

  // Cambia un ejercicio por otro del catálogo, en el mismo sitio y con las series previstas del anterior.
  // Devuelve cómo deshacerlo
  VoidCallback replaceExercise(ActiveExercise current, Exercise replacement) {
    hideKeypad();
    final index = exercises.indexOf(current);
    if (index < 0) return () {};

    final next = ActiveExercise(
      exercise: replacement,
      plannedSets: current.plannedSets,
      plannedReps: current.plannedReps,
      supersetGroup: current.supersetGroup,
    );
    exercises[index] = next;
    _selected = next;
    editing = false;
    if (target == null) restTimer.cancel();
    changed();
    return () {
      final now = exercises.indexOf(next);
      if (now < 0) return;
      exercises[now] = current;
      _selected = current;
      editing = false;
      changed();
    };
  }

  // Quita un ejercicio sin perder los demás ni cerrar el entreno. Devuelve cómo deshacerlo
  VoidCallback removeExercise(ActiveExercise exercise) {
    hideKeypad();
    final index = exercises.indexOf(exercise);
    exercises.remove(exercise);
    editing = false;
    if (identical(_selected, exercise)) _selected = exercises.isEmpty ? null : exercises[math.min(index, exercises.length - 1)];
    if (target == null) restTimer.cancel();
    changed();
    return () {
      exercises.insert(math.min(index, exercises.length), exercise);
      _selected = exercise;
      changed();
    };
  }

  // Pasa a ver otro ejercicio
  void select(ActiveExercise exercise) {
    hideKeypad();
    _selected = exercise;
    editing = false;
    _notify();
  }

  // Durante el descanso, pasa del reloj a preparar la serie siguiente y al revés
  void setEditing(bool value) {
    hideKeypad();
    editing = value;
    if (value) _advance();
    _notify();
  }

  // Aplica la propuesta de la readiness (bajar o subir una serie en cada ejercicio con series previstas).
  // Lo ya apuntado no se toca
  void applyReadiness(String recommendation) {
    hideKeypad();
    for (final e in exercises) {
      e.plannedSets = adjustedPlannedSets(e.plannedSets, recommendation);
      e.tableRows = null;
    }
    rows.reset();
    _advance();
    changed();
  }

  void hideKeypad() {
    if (keypad == null) return;
    FocusManager.instance.primaryFocus?.unfocus();
    keypad = null;
    typing = null;
    _notify();
  }

  // Abre el teclado propio en el peso o en las repeticiones de una serie
  void edit(SetPlace place, bool weight) {
    final table = place.rows;
    final row = table.rows[place.index];

    _selected = table.exercise;
    if (resting) editing = true;
    typing = place;
    keypad = NumericKeypadTarget(
      controller: weight ? row.weight : row.reps,
      decimal: weight,
      label: '${weight ? 'Kg' : 'Reps'} de la serie ${place.index + 1}',
      replaceOnType: true,
      baseWeight: () => table.lastWeightBefore(place.index),
      onChanged: () {
        final done = table.typed(table.rows.indexOf(row));
        _notify();
        if (!done) return;
        saveDraft();
        publishLock();
      },
      // De los kg a las repeticiones y de ahí a la serie de debajo
      onNext: () => weight ? edit(place, false) : _editNext(place),
    );
    _notify();
  }

  void _editNext(SetPlace place) {
    final next = place.index + 1;
    if (next >= place.rows.rows.length) return hideKeypad();
    edit((rows: place.rows, index: next), timeUnitOf(place.rows.exercise.exercise) == null);
  }

  // Publica el ejercicio, la serie y el descanso en la pantalla de bloqueo (o lo quita si no hay ejercicios)
  void publishLock() {
    if (_lockCleared) return;

    final state = buildWorkoutLockState(
      exercises: exercises,
      routineName: routineName,
      restState: restTimer.state,
      restEndsAt: restTimer.endsAt,
      restTotal: restTimer.duration,
      restRemaining: restTimer.remaining,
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
  void clearLock() {
    _lockState = null;
    _lockCleared = true;
    unawaited(WorkoutLockScreen.clear());
    unawaited(_publishHomePlanned());
  }

  // El widget de inicio vuelve a planned: con la rutina del entreno (si venía de una), o con su nombre
  // si se continúa un borrador; sin ninguno, planned sin rutina
  Future<void> _publishHomePlanned() async {
    final planned = workout;
    if (planned != null) return HomeWidgetService.publishPlanned(planned);
    await HomeWidgetService.publish(HomeWidgetState.planned(routineName: routineName));
  }

  // El temporizador no se libera aquí: al minimizar sigue vivo
  @override
  void dispose() {
    _disposed = true;
    restTimer.removeListener(_onRestTimerChanged);
    rows.dispose();
    super.dispose();
  }
}
