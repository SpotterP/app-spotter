import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/training.dart';
import '../models/watch_workout.dart';
import 'rest_timer.dart';

// El canal con el reloj (Wear OS en Android, Apple Watch en iOS). El móvil publica lo que toca
// ('update'), lo quita al acabar ('clear') y escucha los comandos del reloj ('command').
// Es el mismo patrón que la pantalla de bloqueo: en la web no hace nada y ningún fallo del reloj
// puede romper el entrenamiento.
class WatchLink {
  static const channelName = 'spotter/watch';

  static const _channel = MethodChannel(channelName);

  // Costura de pruebas: si no es null, sustituye al canal nativo y recibe cada estado publicado
  // (null al limpiar). Los tests apuntan lo que se publica sin tocar el nativo
  static Future<void> Function(WatchWorkoutSnapshot? state)? override;

  // El que atiende los comandos del reloj. Lo pone WatchBridge al empezar a escuchar
  static void Function(WatchCommand command)? onCommand;

  static bool _listening = false;

  // Publica lo que enseña el reloj ahora mismo
  static Future<void> publish(WatchWorkoutSnapshot snapshot) async {
    final hook = override;
    if (hook != null) return hook(snapshot);
    if (kIsWeb) return;

    try {
      await _channel.invokeMethod('update', snapshot.toMap());
    } on MissingPluginException {
      // Sin reloj ni canal nativo (por ejemplo en pruebas): el entreno sigue igual
    } on PlatformException catch (e) {
      debugPrint('No se puede actualizar el reloj: $e');
    } catch (e) {
      debugPrint('No se puede actualizar el reloj: $e');
    }
  }

  // Quita el entreno del reloj (al guardar o descartar)
  static Future<void> clear() async {
    final hook = override;
    if (hook != null) return hook(null);
    if (kIsWeb) return;

    try {
      await _channel.invokeMethod('clear');
    } on MissingPluginException {
      // Sin canal nativo no hay nada que quitar
    } on PlatformException catch (e) {
      debugPrint('No se puede quitar el entreno del reloj: $e');
    } catch (e) {
      debugPrint('No se puede quitar el entreno del reloj: $e');
    }
  }

  // Empieza a escuchar los comandos del reloj. Se puede llamar más de una vez: solo se registra una
  static Future<void> listen(void Function(WatchCommand command) handler) async {
    onCommand = handler;
    if (_listening) return;
    _listening = true;

    _channel.setMethodCallHandler((call) async {
      if (call.method != 'command') return null;

      final command = WatchCommand.fromMap(call.arguments);
      // Un comando roto se ignora: el reloj volverá a mandar el estado al abrirse
      if (command != null) onCommand?.call(command);
      return null;
    });

    if (kIsWeb) return;
    try {
      // El nativo suelta los comandos que se quedaron sin entregar mientras la app estaba cerrada
      await _channel.invokeMethod('listen');
    } on MissingPluginException {
      // Sin reloj ni canal nativo: no hay nada que escuchar
    } on PlatformException catch (e) {
      debugPrint('No se pueden escuchar los comandos del reloj: $e');
    } catch (e) {
      debugPrint('No se pueden escuchar los comandos del reloj: $e');
    }
  }

  // Simula un comando del reloj (lo usan las pruebas y el propio reloj al sincronizar)
  static void emit(WatchCommand command) => onCommand?.call(command);
}

// La forma que tiene el reloj de enseñar el entrenamiento en curso, calculada a partir de lo que ya
// hay en el móvil. Es una función pura para poder probarla sin pantalla.
// Devuelve null si no hay ejercicios (el reloj enseña que no hay entreno)
WatchWorkoutSnapshot? buildWatchSnapshot({
  required List<ActiveExercise> exercises,
  String? routineName,
  RestTimerState restState = RestTimerState.idle,
  DateTime? restEndsAt,
  Duration? restTotal,
  Duration? restRemaining,
  DateTime? updatedAt,
}) {
  if (exercises.isEmpty) return null;

  final progress = TrainingProgress(exercises);
  final current = progress.current;
  final exercise = current ?? exercises.last;
  final lastSet = exercise.sets.isEmpty ? null : exercise.sets.last;

  final watchRest = switch (restState) {
    RestTimerState.running => WatchRestState.running,
    RestTimerState.paused => WatchRestState.paused,
    RestTimerState.idle || RestTimerState.finished => WatchRestState.none,
  };
  final hasRest = watchRest != WatchRestState.none;

  return WatchWorkoutSnapshot(
    routineName: routineName,
    exerciseId: exercise.exercise.id,
    exercise: exercise.exercise.name,
    setNumber: current != null ? exercise.sets.length + 1 : (exercise.sets.isEmpty ? 1 : exercise.sets.length),
    setTotal: exercise.plannedSets,
    plannedReps: exercise.plannedReps,
    lastReps: lastSet?.reps,
    lastWeight: lastSet?.weight,
    nextExercise: progress.next?.exercise.name,
    doneSets: progress.doneSets,
    plannedSets: progress.plannedSets,
    restState: watchRest,
    restEndsAt: watchRest == WatchRestState.running ? restEndsAt : null,
    restTotalSeconds: hasRest ? (restTotal ?? restRemaining)?.inSeconds : null,
    restRemainingSeconds: watchRest == WatchRestState.paused && restRemaining != null ? (restRemaining.inMilliseconds / 1000).ceil() : null,
    updatedAt: updatedAt ?? DateTime.now(),
  );
}

// Si dos estados enseñan lo mismo en el reloj. La hora de publicación no cuenta, así el descanso
// no obliga a refrescar el reloj en cada tick
bool sameWatchState(WatchWorkoutSnapshot? a, WatchWorkoutSnapshot? b) {
  if (identical(a, b)) return true;
  if (a == null || b == null) return false;

  return a.exerciseId == b.exerciseId &&
      a.exercise == b.exercise &&
      a.setNumber == b.setNumber &&
      a.setTotal == b.setTotal &&
      a.plannedReps == b.plannedReps &&
      a.lastReps == b.lastReps &&
      a.lastWeight == b.lastWeight &&
      a.nextExercise == b.nextExercise &&
      a.doneSets == b.doneSets &&
      a.plannedSets == b.plannedSets &&
      a.restState == b.restState &&
      a.restEndsAt == b.restEndsAt &&
      a.restTotalSeconds == b.restTotalSeconds &&
      a.restRemainingSeconds == b.restRemainingSeconds;
}

// Une el entrenamiento en curso con el reloj: publica lo que toca y aplica las series que llegan del
// reloj por el mismo camino que si se hubieran apuntado en el móvil. Los comandos ya aplicados se
// guardan en el móvil, así un reenvío del canal no apunta la serie dos veces.
class WatchBridge {
  static const _appliedKey = 'watch_applied_commands';

  final List<ActiveExercise> _exercises;
  final String? Function() _routineName;
  // Apunta la serie en el móvil por el mismo camino que si se hubiera marcado ahí. Devuelve si la ha
  // apuntado (false si le faltaba un dato y no ha entrado)
  final bool Function(ActiveExercise exercise, ActiveSet set) _onSetDone;
  final Future<void> Function(List<String> ids) _persistApplied;
  final Future<List<String>> Function() _restoreApplied;
  final DateTime Function() _now;

  // Los ids de los comandos ya aplicados, y si se han terminado de leer del móvil
  final AppliedWatchCommands applied;
  bool _restored = false;

  // Lo último publicado, para no mandar lo mismo dos veces seguidas
  WatchWorkoutSnapshot? _published;

  // true al cerrar la pantalla del entreno: el reloj ya no apunta series en este entrenamiento
  bool _closed = false;

  WatchBridge({
    required List<ActiveExercise> exercises,
    required String? Function() routineName,
    required bool Function(ActiveExercise exercise, ActiveSet set) onSetDone,
    AppliedWatchCommands? applied,
    Future<void> Function(List<String> ids)? persistApplied,
    Future<List<String>> Function()? restoreApplied,
    DateTime Function()? now,
  })  : _exercises = exercises,
        _routineName = routineName,
        _onSetDone = onSetDone,
        applied = applied ?? AppliedWatchCommands(),
        _persistApplied = persistApplied ?? _saveApplied,
        _restoreApplied = restoreApplied ?? _readApplied,
        _now = now ?? DateTime.now;

  static Future<List<String>> _readApplied() async {
    final prefs = await SharedPreferences.getInstance();
    try {
      final saved = jsonDecode(prefs.getString(_appliedKey) ?? '[]');
      return [for (final id in saved as List) if (id is String) id];
    } catch (_) {
      return [];
    }
  }

  static Future<void> _saveApplied(List<String> ids) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_appliedKey, jsonEncode(ids));
  }

  // Lo que el reloj tiene que enseñar ahora mismo (null si el entreno ya no tiene ejercicios)
  WatchWorkoutSnapshot? snapshot({RestTimerState restState = RestTimerState.idle, DateTime? restEndsAt, Duration? restTotal, Duration? restRemaining}) {
    return buildWatchSnapshot(
      exercises: _exercises,
      routineName: _routineName(),
      restState: restState,
      restEndsAt: restEndsAt,
      restTotal: restTotal,
      restRemaining: restRemaining,
      updatedAt: _now(),
    );
  }

  // Publica en el reloj lo que toca. Solo si ha cambiado algo de lo que se ve (la hora de publicación
  // no cuenta): el descanso lo cuenta el reloj solo y no hace falta refrescarlo cada segundo
  Future<void> publish(WatchWorkoutSnapshot? snapshot) async {
    if (snapshot == null) return clear();
    if (sameWatchState(snapshot, _published)) return;
    _published = snapshot;
    await WatchLink.publish(snapshot);
  }

  // Deja el reloj sin entreno (al guardar o descartar)
  Future<void> clear() async {
    _published = null;
    await WatchLink.clear();
  }

  // Empieza a escuchar el reloj y recupera los comandos ya aplicados antes de aceptar ninguno
  Future<void> listen() async {
    if (!_restored) {
      for (final id in await _restoreApplied()) {
        applied.add(id);
      }
      _restored = true;
    }
    await WatchLink.listen(handle);
  }

  // Aplica un comando del reloj. Devuelve true si ha cambiado el entrenamiento (la serie apuntada)
  bool handle(WatchCommand command) {
    if (_closed) return false;
    // Pedir el estado es inofensivo: responder dos veces no apunta nada de más
    if (command.type == WatchCommandType.requestSnapshot) return false;
    // Un comando repetido no se aplica dos veces: la serie ya está en el móvil
    if (applied.contains(command.id)) return false;

    final exercise = _exerciseFor(command);
    // El ejercicio ya no está en el entreno (se quitó en el móvil mientras el reloj apuntaba):
    // el comando se da por aplicado y el reloj recibirá el estado nuevo
    final done = exercise == null || _onSetDone(
          exercise,
          ActiveSet(
            reps: command.reps!,
            weight: command.weight!,
            rpe: command.rpe,
            note: cleanSetNote(command.note),
          ),
        );
    // Si no ha entrado (le faltaba un dato) se queda sin apuntar de verdad: el móvil lo volverá a recibir
    if (!done) return false;

    applied.add(command.id);
    unawaited(_persistApplied(applied.ids));
    return exercise != null;
  }

  // La pantalla del entreno se ha cerrado: los comandos que lleguen a partir de ahora ya no son suyos
  void dispose() {
    _closed = true;
  }

  // El ejercicio del comando, por id y, si no está, por nombre: el reloj puede venir de un catálogo
  // un poco más viejo que el del móvil
  ActiveExercise? _exerciseFor(WatchCommand command) {
    for (final exercise in _exercises) {
      if (exercise.exercise.id == command.exerciseId) return exercise;
    }
    final name = command.exerciseName?.toLowerCase().trim();
    if (name == null || name.isEmpty) return null;
    for (final exercise in _exercises) {
      if (exercise.exercise.name.toLowerCase().trim() == name) return exercise;
    }
    return null;
  }
}
