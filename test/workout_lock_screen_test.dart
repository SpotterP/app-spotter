import 'dart:io';

import 'package:app_spotter/models/training.dart';
import 'package:app_spotter/models/workout.dart';
import 'package:app_spotter/services/rest_timer.dart';
import 'package:app_spotter/services/workout_lock_screen.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';

// Tests de la tarjeta #273: la pantalla de bloqueo durante el entrenamiento.
// El estado que se publica (ejercicio, serie y descanso), el texto y la notificación de Android
// y el canal de iOS (contrato con la Live Activity).
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // Un ejercicio con las series ya apuntadas que se le pasen
  ActiveExercise exercise(String name, {int? planned, int done = 0}) {
    final e = ActiveExercise(exercise: Exercise(id: name, name: name), plannedSets: planned, plannedReps: 10);
    for (var i = 0; i < done; i++) {
      e.sets.add(ActiveSet(reps: 10, weight: 60));
    }
    return e;
  }

  WorkoutLockState? build({
    required List<ActiveExercise> exercises,
    String? routineName,
    RestTimerState restState = RestTimerState.idle,
    DateTime? restEndsAt,
    Duration? restTotal,
    Duration? restRemaining,
  }) =>
      buildWorkoutLockState(
        exercises: exercises,
        routineName: routineName,
        restState: restState,
        restEndsAt: restEndsAt,
        restTotal: restTotal,
        restRemaining: restRemaining,
      );

  test('S1: en la segunda serie de Sentadilla enseña el ejercicio, la serie y el total', () {
    final state = build(exercises: [exercise('Sentadilla', planned: 4, done: 1)], routineName: 'Pierna');

    expect(state, isNotNull);
    expect(state!.exercise, 'Sentadilla');
    expect(state.setNumber, 2);
    expect(state.setTotal, 4);
    expect(state.routineName, 'Pierna');
    expect(state.restState, RestLockState.none);
  });

  test('después de apuntar dos series, la que toca es la tercera', () {
    final state = build(exercises: [exercise('Sentadilla', planned: 4, done: 2)]);

    expect(state!.setNumber, 3);
    expect(state.setTotal, 4);
  });

  test('S2: con el descanso en marcha guarda la hora en la que acaba y el total', () {
    final endsAt = DateTime(2026, 1, 1, 10, 1, 30);
    final state = build(
      exercises: [exercise('Sentadilla', planned: 4, done: 1)],
      restState: RestTimerState.running,
      restEndsAt: endsAt,
      restTotal: const Duration(seconds: 90),
      restRemaining: const Duration(seconds: 60),
    );

    expect(state!.restState, RestLockState.running);
    expect(state.restEndsAt, endsAt);
    expect(state.restTotalSeconds, 90);
    // Mientras corre el tiempo lo pinta el cronómetro nativo: no hace falta publicar lo que queda
    expect(state.restRemainingSeconds, isNull);
  });

  test('S2: en pausa guarda el tiempo que queda y no la hora en la que acabaría', () {
    final state = build(
      exercises: [exercise('Sentadilla', planned: 4, done: 1)],
      restState: RestTimerState.paused,
      restEndsAt: DateTime(2026, 1, 1, 10, 1, 30),
      restTotal: const Duration(seconds: 90),
      restRemaining: const Duration(milliseconds: 67300),
    );

    expect(state!.restState, RestLockState.paused);
    expect(state.restEndsAt, isNull);
    expect(state.restTotalSeconds, 90);
    // Los milisegundos se redondean hacia arriba, como en el panel del descanso
    expect(state.restRemainingSeconds, 68);
  });

  test('el estado mientras corre el descanso no cambia con el tick de cada cuarto de segundo', () {
    final endsAt = DateTime(2026, 1, 1, 10, 1, 30);
    final first = build(
      exercises: [exercise('Sentadilla', planned: 4, done: 1)],
      restState: RestTimerState.running,
      restEndsAt: endsAt,
      restTotal: const Duration(seconds: 90),
      restRemaining: const Duration(seconds: 89),
    );
    final later = build(
      exercises: [exercise('Sentadilla', planned: 4, done: 1)],
      restState: RestTimerState.running,
      restEndsAt: endsAt,
      restTotal: const Duration(seconds: 90),
      restRemaining: const Duration(seconds: 88),
    );

    expect(first, later);
    expect(first.hashCode, later.hashCode);
  });

  test('al terminar o cancelar el descanso el estado vuelve a none', () {
    for (final restState in [RestTimerState.idle, RestTimerState.finished]) {
      final state = build(
        exercises: [exercise('Sentadilla', planned: 4, done: 1)],
        restState: restState,
        restTotal: const Duration(seconds: 90),
        restRemaining: const Duration(seconds: 90),
      );

      expect(state!.restState, RestLockState.none, reason: '$restState');
      expect(state.restEndsAt, isNull);
      expect(state.restTotalSeconds, isNull);
      expect(state.restRemainingSeconds, isNull);
    }
  });

  test('S3: al pasar de Press de banca a Dominadas el estado ya es Dominadas', () {
    final state = build(exercises: [exercise('Press de banca', planned: 3, done: 3), exercise('Dominadas', planned: 3)]);

    expect(state!.exercise, 'Dominadas');
    expect(state.setNumber, 1);
    expect(state.setTotal, 3);
  });

  test('sin ejercicios no hay nada que publicar', () {
    expect(build(exercises: []), isNull);
  });

  test('si ya se hicieron todas las series, se queda con el último ejercicio y su última serie', () {
    final state = build(exercises: [exercise('Press de banca', planned: 3, done: 3)]);

    expect(state, isNotNull);
    expect(state!.exercise, 'Press de banca');
    expect(state.setNumber, 3);
    expect(state.setTotal, 3);
  });

  test('un ejercicio añadido sobre la marcha no tiene total de series', () {
    final state = build(exercises: [exercise('Dominadas')]);

    expect(state!.setNumber, 1);
    expect(state.setTotal, isNull);
  });

  test('toMap() lleva las claves exactas del contrato con iOS', () {
    final endsAt = DateTime(2026, 1, 1, 10, 1, 30);
    final state = build(
      exercises: [exercise('Sentadilla', planned: 4, done: 1)],
      routineName: 'Pierna',
      restState: RestTimerState.running,
      restEndsAt: endsAt,
      restTotal: const Duration(seconds: 90),
    );

    final map = state!.toMap();
    expect(map.keys.toSet(), {
      'exercise',
      'setNumber',
      'setTotal',
      'routineName',
      'restState',
      'restEndsAtMs',
      'restTotalSeconds',
      'restRemainingSeconds',
    });
    expect(map, {
      'exercise': 'Sentadilla',
      'setNumber': 2,
      'setTotal': 4,
      'routineName': 'Pierna',
      'restState': 'running',
      'restEndsAtMs': endsAt.millisecondsSinceEpoch,
      'restTotalSeconds': 90,
      'restRemainingSeconds': null,
    });
  });

  test('toMap() en pausa lleva lo que queda y no la hora de fin', () {
    final state = build(
      exercises: [exercise('Sentadilla', planned: 4, done: 1)],
      restState: RestTimerState.paused,
      restTotal: const Duration(seconds: 90),
      restRemaining: const Duration(seconds: 45),
    );

    final map = state!.toMap();
    expect(map['restState'], 'paused');
    expect(map['restEndsAtMs'], isNull);
    expect(map['restTotalSeconds'], 90);
    expect(map['restRemainingSeconds'], 45);
  });

  group('notificación de Android', () {
    test('es en curso, silenciosa, pública y de importancia baja en el canal workout_lock', () {
      final state = build(exercises: [exercise('Sentadilla', planned: 4, done: 1)])!;
      final details = WorkoutLockScreen.androidDetailsFor(state);

      expect(WorkoutLockScreen.androidNotificationId, 101);
      expect(details.channelId, 'workout_lock');
      expect(details.channelName, 'Entreno en curso');
      expect(details.ongoing, isTrue);
      expect(details.onlyAlertOnce, isTrue);
      expect(details.silent, isTrue);
      expect(details.importance, Importance.low);
      expect(details.priority, Priority.low);
      expect(details.showWhen, isTrue);
      expect(details.visibility, NotificationVisibility.public);
    });

    test('S1: el título es el ejercicio y el texto dice la serie y el total', () {
      final state = build(exercises: [exercise('Sentadilla', planned: 4, done: 1)])!;

      expect(WorkoutLockScreen.titleFor(state), 'Sentadilla');
      expect(WorkoutLockScreen.bodyFor(state), 'Serie 2 de 4');
    });

    test('sin total conocido el texto solo dice la serie', () {
      final state = build(exercises: [exercise('Dominadas')])!;

      expect(WorkoutLockScreen.bodyFor(state), 'Serie 1');
    });

    test('S2: con el descanso en marcha el texto lleva el descanso y la notificación cuenta atrás', () {
      final endsAt = DateTime(2026, 1, 1, 10, 1, 30);
      final state = build(
        exercises: [exercise('Sentadilla', planned: 4, done: 1)],
        restState: RestTimerState.running,
        restEndsAt: endsAt,
        restTotal: const Duration(seconds: 90),
      )!;

      expect(WorkoutLockScreen.bodyFor(state), 'Serie 2 de 4 · Descanso 1:30');
      final details = WorkoutLockScreen.androidDetailsFor(state);
      expect(details.usesChronometer, isTrue);
      expect(details.chronometerCountDown, isTrue);
      expect(details.when, endsAt.millisecondsSinceEpoch);
    });

    test('en pausa el texto dice que el descanso está en pausa y no hay cronómetro', () {
      final state = build(
        exercises: [exercise('Sentadilla', planned: 4, done: 1)],
        restState: RestTimerState.paused,
        restTotal: const Duration(seconds: 90),
        restRemaining: const Duration(seconds: 45),
      )!;

      expect(WorkoutLockScreen.bodyFor(state), 'Serie 2 de 4 · Descanso en pausa');
      final details = WorkoutLockScreen.androidDetailsFor(state);
      expect(details.usesChronometer, isFalse);
      expect(details.chronometerCountDown, isFalse);
      expect(details.when, isNull);
    });
  });

  group('iOS (MethodChannel spotter/workout_lock)', () {
    const channel = MethodChannel('spotter/workout_lock');
    late List<MethodCall> calls;

    void setUpChannel({bool registered = true}) {
      calls = [];
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
        channel,
        registered
            ? (call) async {
                calls.add(call);
                return null;
              }
            : null,
      );
      addTearDown(() => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(channel, null));
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);
    }

    test('show manda update con el mapa del contrato y clear manda clear', () async {
      setUpChannel();
      final state = build(
        exercises: [exercise('Sentadilla', planned: 4, done: 1)],
        routineName: 'Pierna',
        restState: RestTimerState.running,
        restEndsAt: DateTime(2026, 1, 1, 10, 1, 30),
        restTotal: const Duration(seconds: 90),
      )!;

      await WorkoutLockScreen.show(state);
      await WorkoutLockScreen.clear();

      expect(calls.map((c) => c.method).toList(), ['update', 'clear']);
      expect(calls.first.arguments, state.toMap());
    });

    test('si el canal nativo no está registrado, show y clear no lanzan', () async {
      setUpChannel(registered: false);
      final state = build(exercises: [exercise('Sentadilla', planned: 4, done: 1)])!;

      await expectLater(WorkoutLockScreen.show(state), completes);
      await expectLater(WorkoutLockScreen.clear(), completes);
    });
  });

  test('en Android sin plugin (tests) show y clear se tragan el fallo y no rompen el entreno', () async {
    final state = build(exercises: [exercise('Sentadilla', planned: 4, done: 1)])!;

    await expectLater(WorkoutLockScreen.show(state), completes);
    await expectLater(WorkoutLockScreen.clear(), completes);
  });

  test('la costura de pruebas sustituye al plugin y recibe también el clear', () async {
    final seen = <WorkoutLockState?>[];
    WorkoutLockScreen.override = (state) async => seen.add(state);
    addTearDown(() => WorkoutLockScreen.override = null);
    final state = build(exercises: [exercise('Sentadilla', planned: 4, done: 1)])!;

    await WorkoutLockScreen.show(state);
    await WorkoutLockScreen.clear();

    expect(seen, [state, null]);
  });

  test('si AppDelegate ya tiene el canal spotter/workout_lock, lo registra con update y clear', () {
    final appDelegate = File('ios/Runner/AppDelegate.swift').readAsStringSync();
    // T1b es el que añade el canal nativo: hasta entonces no se exige
    if (!appDelegate.contains('spotter/workout_lock')) return;

    expect(appDelegate, contains('MethodChannel'));
    expect(appDelegate, contains('update'));
    expect(appDelegate, contains('clear'));
  });
}
