import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../models/workout.dart';
import 'workout_lock_screen.dart';

// En qué estado está el widget de la pantalla de inicio: la rutina que toca hoy ('planned')
// o el entreno en curso ('workout', el mismo estado que la pantalla de bloqueo)
enum HomeWidgetMode { planned, workout }

// Lo que se enseña en el widget de inicio. toMap() es el contrato con Android e iOS
// (canal 'spotter/home_widget', tarjeta #274).
class HomeWidgetState {
  final HomeWidgetMode mode;
  // La rutina que toca hoy o la del entreno en curso. null si no hay ninguna
  final String? routineName;
  // En planned: cuántos ejercicios tiene la rutina de hoy y sus primeros nombres (opcional)
  final int? exerciseCount;
  final String? firstExercises;
  // En workout: el ejercicio en curso, la serie que toca y el descanso, igual que en la pantalla de bloqueo
  final String? exercise;
  final int? setNumber;
  final int? setTotal;
  final RestLockState restState;
  final DateTime? restEndsAt;
  final int? restTotalSeconds;
  final int? restRemainingSeconds;
  // Cuándo se publicó (para que el nativo sepa si el estado está fresco)
  final DateTime? updatedAt;

  const HomeWidgetState.planned({
    this.routineName,
    this.exerciseCount,
    this.firstExercises,
    this.updatedAt,
  })  : mode = HomeWidgetMode.planned,
        exercise = null,
        setNumber = null,
        setTotal = null,
        restState = RestLockState.none,
        restEndsAt = null,
        restTotalSeconds = null,
        restRemainingSeconds = null;

  const HomeWidgetState._workout({
    required this.exercise,
    required this.setNumber,
    required this.setTotal,
    required this.routineName,
    required this.restState,
    required this.restEndsAt,
    required this.restTotalSeconds,
    required this.restRemainingSeconds,
    required this.updatedAt,
  })  : mode = HomeWidgetMode.workout,
        exerciseCount = null,
        firstExercises = null;

  // El estado planned de la rutina que toca hoy (null si hoy no toca ninguna)
  factory HomeWidgetState.forPlanned(Workout? workout, {DateTime? updatedAt}) => HomeWidgetState.planned(
        routineName: workout?.name,
        exerciseCount: workout?.exercises.length,
        firstExercises: workout == null ? null : firstExercisesFor(workout),
        updatedAt: updatedAt,
      );

  // El estado workout a partir del de la pantalla de bloqueo, sin repetir la lógica del descanso
  factory HomeWidgetState.fromLock(WorkoutLockState lock, {DateTime? updatedAt}) => HomeWidgetState._workout(
        exercise: lock.exercise,
        setNumber: lock.setNumber,
        setTotal: lock.setTotal,
        routineName: lock.routineName,
        restState: lock.restState,
        restEndsAt: lock.restEndsAt,
        restTotalSeconds: lock.restTotalSeconds,
        restRemainingSeconds: lock.restRemainingSeconds,
        updatedAt: updatedAt,
      );

  // El mapa que esperan los canales nativos (contrato de la tarjeta #274).
  // En planned van las claves de la rutina de hoy; en workout, las del entreno en curso
  Map<String, Object?> toMap() {
    final stamp = (updatedAt ?? DateTime.now()).millisecondsSinceEpoch;

    if (mode == HomeWidgetMode.planned) {
      return {
        'mode': 'planned',
        'routineName': routineName,
        'exerciseCount': exerciseCount,
        'firstExercises': firstExercises,
        'updatedAtMs': stamp,
      };
    }

    return {
      'mode': 'workout',
      'routineName': routineName,
      'exercise': exercise,
      'setNumber': setNumber,
      'setTotal': setTotal,
      'restState': restState.name,
      'restEndsAtMs': restState == RestLockState.running ? restEndsAt?.millisecondsSinceEpoch : null,
      'restTotalSeconds': restTotalSeconds,
      'restRemainingSeconds': restState == RestLockState.paused ? restRemainingSeconds : null,
      'updatedAtMs': stamp,
    };
  }
}

// Los primeros ejercicios de la rutina (hasta tres), separados por « · », para enseñarlos en el widget
String? firstExercisesFor(Workout workout) {
  final names = workout.exercises.take(3).map((e) => e.exercise.displayName()).where((n) => n.isNotEmpty).toList();
  return names.isEmpty ? null : names.join(' · ');
}

// Publica el estado del widget de la pantalla de inicio en Android e iOS por el canal
// 'spotter/home_widget'. En la web no hace nada y cualquier fallo se traga: no puede romper el entreno.
class HomeWidgetService {
  static const channelName = 'spotter/home_widget';
  static const _channel = MethodChannel(channelName);

  // Costura de pruebas: si no es null, sustituye al canal nativo y recibe cada estado publicado
  // (null al limpiar). Los tests la usan para apuntar lo que se publica sin tocar el canal
  static Future<void> Function(HomeWidgetState? state)? override;

  // Publica el estado completo del widget
  static Future<void> publish(HomeWidgetState state) async {
    final hook = override;
    if (hook != null) {
      await hook(state);
      return;
    }
    if (kIsWeb) return;

    try {
      await _channel.invokeMethod('update', state.toMap());
    } on MissingPluginException {
      // Sin canal nativo (por ejemplo en pruebas): el entreno sigue igual
    } on PlatformException catch (e) {
      debugPrint('No se puede actualizar el widget de inicio: $e');
    } catch (e) {
      debugPrint('No se puede actualizar el widget de inicio: $e');
    }
  }

  // Publica la rutina que toca hoy (sin entreno en curso)
  static Future<void> publishPlanned(Workout? workout) => publish(HomeWidgetState.forPlanned(workout));

  // Publica el entreno en curso con el mismo estado que la pantalla de bloqueo
  static Future<void> publishWorkout(WorkoutLockState state) => publish(HomeWidgetState.fromLock(state));

  // Borra el estado guardado del widget (vuelve al texto neutro)
  static Future<void> clear() async {
    final hook = override;
    if (hook != null) {
      await hook(null);
      return;
    }
    if (kIsWeb) return;

    try {
      await _channel.invokeMethod('clear');
    } on MissingPluginException {
      // Sin canal nativo (por ejemplo en pruebas): no hay nada que quitar
    } on PlatformException catch (e) {
      debugPrint('No se puede limpiar el widget de inicio: $e');
    } catch (e) {
      debugPrint('No se puede limpiar el widget de inicio: $e');
    }
  }
}
