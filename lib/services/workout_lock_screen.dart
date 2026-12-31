import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import '../models/training.dart';
import 'rest_timer.dart';

// En qué estado está el descanso en la pantalla de bloqueo
enum RestLockState { none, running, paused }

// Lo que se enseña en la pantalla de bloqueo mientras se entrena: el ejercicio en curso,
// la serie que toca y, si toca, el descanso. toMap() es el contrato con iOS.
class WorkoutLockState {
  final String exercise;
  final int setNumber;
  final int? setTotal;
  final String? routineName;
  final RestLockState restState;
  // Hora absoluta en la que acaba el descanso (solo si está en marcha)
  final DateTime? restEndsAt;
  // Cuánto dura el descanso, en segundos (si hay descanso en marcha o en pausa)
  final int? restTotalSeconds;
  // Lo que queda, en segundos (solo si está en pausa)
  final int? restRemainingSeconds;

  const WorkoutLockState({
    required this.exercise,
    required this.setNumber,
    this.setTotal,
    this.routineName,
    this.restState = RestLockState.none,
    this.restEndsAt,
    this.restTotalSeconds,
    this.restRemainingSeconds,
  });

  // El mapa que espera el canal nativo de iOS (contrato de la tarjeta #273)
  Map<String, Object?> toMap() => {
        'exercise': exercise,
        'setNumber': setNumber,
        'setTotal': setTotal,
        'routineName': routineName,
        'restState': restState.name,
        'restEndsAtMs': restState == RestLockState.running ? restEndsAt?.millisecondsSinceEpoch : null,
        'restTotalSeconds': restTotalSeconds,
        'restRemainingSeconds': restState == RestLockState.paused ? restRemainingSeconds : null,
      };

  // Se compara por valor para no volver a publicar lo mismo con cada tick del descanso
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is WorkoutLockState &&
          other.exercise == exercise &&
          other.setNumber == setNumber &&
          other.setTotal == setTotal &&
          other.routineName == routineName &&
          other.restState == restState &&
          other.restEndsAt == restEndsAt &&
          other.restTotalSeconds == restTotalSeconds &&
          other.restRemainingSeconds == restRemainingSeconds;

  @override
  int get hashCode => Object.hash(exercise, setNumber, setTotal, routineName, restState, restEndsAt, restTotalSeconds, restRemainingSeconds);
}

// Calcula lo que se enseña en la pantalla de bloqueo a partir de lo que ya hay del entreno.
// Es una función pura para poder probarla sin pantalla. Devuelve null si no hay ejercicios
// (no hay nada que enseñar). Si ya se hicieron todas las series, se queda con el último ejercicio.
WorkoutLockState? buildWorkoutLockState({
  required List<ActiveExercise> exercises,
  String? routineName,
  RestTimerState restState = RestTimerState.idle,
  DateTime? restEndsAt,
  Duration? restTotal,
  Duration? restRemaining,
}) {
  if (exercises.isEmpty) return null;

  final progress = TrainingProgress(exercises);
  final current = progress.current;
  final exercise = current ?? exercises.last;
  final setNumber = current != null ? exercise.sets.length + 1 : (exercise.sets.isEmpty ? 1 : exercise.sets.length);

  final RestLockState lockRest;
  switch (restState) {
    case RestTimerState.running:
      lockRest = RestLockState.running;
    case RestTimerState.paused:
      lockRest = RestLockState.paused;
    case RestTimerState.idle:
    case RestTimerState.finished:
      lockRest = RestLockState.none;
  }
  final hasRest = lockRest != RestLockState.none;

  return WorkoutLockState(
    exercise: exercise.exercise.name,
    setNumber: setNumber,
    // Un ejercicio añadido sobre la marcha no tiene series previstas: el total queda sin saber
    setTotal: exercise.plannedSets,
    routineName: routineName,
    restState: lockRest,
    restEndsAt: lockRest == RestLockState.running ? restEndsAt : null,
    restTotalSeconds: hasRest ? (restTotal ?? restRemaining)?.inSeconds : null,
    restRemainingSeconds: lockRest == RestLockState.paused && restRemaining != null ? (restRemaining.inMilliseconds / 1000).ceil() : null,
  );
}

// Enseña el entreno en curso en la pantalla de bloqueo: en Android con una notificación en curso
// (con cronómetro hacia atrás para el descanso) y en iOS con una Live Activity a través del canal
// 'spotter/workout_lock'. En la web no hace nada y cualquier fallo se traga: no puede romper el entreno.
class WorkoutLockScreen {
  // El aviso del descanso usa el 100 y los recordatorios de entreno del 1 al 7
  static const androidNotificationId = 101;
  static const androidChannelId = 'workout_lock';
  static const androidChannelTitle = 'Entreno en curso';
  static const channelName = 'spotter/workout_lock';

  static const _channel = MethodChannel(channelName);
  static final _plugin = FlutterLocalNotificationsPlugin();
  static bool _ready = false;

  // Costura de pruebas: si no es null, sustituye al plugin y al canal nativo y recibe cada estado
  // publicado (null al limpiar). Los tests la usan para apuntar lo que se publica sin tocar el plugin
  static Future<void> Function(WorkoutLockState? state)? override;

  // El título de la notificación: el ejercicio que toca
  static String titleFor(WorkoutLockState state) => state.exercise;

  // El texto de la notificación: la serie que toca y, si hay descanso, cómo va
  static String bodyFor(WorkoutLockState state) {
    final sets = state.setTotal == null ? 'Serie ${state.setNumber}' : 'Serie ${state.setNumber} de ${state.setTotal}';
    switch (state.restState) {
      case RestLockState.none:
        return sets;
      case RestLockState.running:
        final total = state.restTotalSeconds;
        return total == null ? '$sets · Descanso' : '$sets · Descanso ${formatRest(Duration(seconds: total))}';
      case RestLockState.paused:
        return '$sets · Descanso en pausa';
    }
  }

  // La notificación en curso de Android: silenciosa, pública (se ve en la pantalla de bloqueo)
  // y con cronómetro hacia atrás mientras corre el descanso
  static AndroidNotificationDetails androidDetailsFor(WorkoutLockState state) {
    final countingDown = state.restState == RestLockState.running && state.restEndsAt != null;
    return AndroidNotificationDetails(
      androidChannelId,
      androidChannelTitle,
      channelDescription: 'Muestra el ejercicio y el descanso en la pantalla de bloqueo',
      importance: Importance.low,
      priority: Priority.low,
      ongoing: true,
      autoCancel: false,
      onlyAlertOnce: true,
      silent: true,
      playSound: false,
      enableVibration: false,
      showWhen: true,
      when: countingDown ? state.restEndsAt!.millisecondsSinceEpoch : null,
      usesChronometer: countingDown,
      chronometerCountDown: countingDown,
      visibility: NotificationVisibility.public,
    );
  }

  static NotificationDetails detailsFor(WorkoutLockState state) => NotificationDetails(android: androidDetailsFor(state));

  // Prepara el plugin de notificaciones solo la primera vez
  static Future<void> _init() async {
    if (_ready) return;
    await _plugin.initialize(
      settings: const InitializationSettings(android: AndroidInitializationSettings('@mipmap/ic_launcher')),
    );
    _ready = true;
  }

  // Publica el estado del entreno en curso en la pantalla de bloqueo
  static Future<void> show(WorkoutLockState state) async {
    final hook = override;
    if (hook != null) {
      await hook(state);
      return;
    }
    if (kIsWeb) return;

    try {
      if (defaultTargetPlatform == TargetPlatform.iOS) {
        await _channel.invokeMethod('update', state.toMap());
      } else if (defaultTargetPlatform == TargetPlatform.android) {
        await _init();
        await _plugin.show(
          id: androidNotificationId,
          title: titleFor(state),
          body: bodyFor(state),
          notificationDetails: detailsFor(state),
        );
      }
    } on MissingPluginException {
      // Sin canal nativo ni plugin (por ejemplo en pruebas): el entreno sigue igual
    } on PlatformException catch (e) {
      debugPrint('No se puede actualizar la pantalla de bloqueo: $e');
    } catch (e) {
      debugPrint('No se puede actualizar la pantalla de bloqueo: $e');
    }
  }

  // Quita el aviso de la pantalla de bloqueo (al guardar o descartar el entreno)
  static Future<void> clear() async {
    final hook = override;
    if (hook != null) {
      await hook(null);
      return;
    }
    if (kIsWeb) return;

    try {
      if (defaultTargetPlatform == TargetPlatform.iOS) {
        await _channel.invokeMethod('clear');
      } else if (defaultTargetPlatform == TargetPlatform.android) {
        await _init();
        await _plugin.cancel(id: androidNotificationId);
      }
    } on MissingPluginException {
      // Sin canal nativo ni plugin (por ejemplo en pruebas): no hay nada que quitar
    } on PlatformException catch (e) {
      debugPrint('No se puede quitar la pantalla de bloqueo: $e');
    } catch (e) {
      debugPrint('No se puede quitar la pantalla de bloqueo: $e');
    }
  }
}
