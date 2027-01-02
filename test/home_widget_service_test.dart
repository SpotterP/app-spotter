import 'dart:io';

import 'package:app_spotter/models/training.dart';
import 'package:app_spotter/models/workout.dart';
import 'package:app_spotter/services/home_widget_service.dart';
import 'package:app_spotter/services/rest_timer.dart';
import 'package:app_spotter/services/workout_lock_screen.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

// Tests de la tarjeta #274: el widget de la pantalla de inicio.
// El estado que se publica (planned y workout), el contrato con Android e iOS por el canal
// 'spotter/home_widget' y los ficheros nativos que lo atienden.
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

  // La rutina Pierna: sentadilla 4×10 y peso muerto 3×8
  Workout pierna() => Workout(
        id: 'w1',
        name: 'Pierna',
        days: ['MONDAY'],
        exercises: [
          WorkoutExercise(exercise: Exercise(id: 'e1', name: 'Sentadilla', category: 'LEGS'), sets: 4, reps: 10),
          WorkoutExercise(exercise: Exercise(id: 'e2', name: 'Peso muerto', category: 'BACK'), sets: 3, reps: 8),
        ],
      );

  group('estado planned (antes de empezar a entrenar)', () {
    test('S3: lleva las claves exactas del contrato con la rutina que toca hoy', () {
      final at = DateTime(2026, 1, 1, 9);
      final state = HomeWidgetState.planned(
        routineName: 'Pierna',
        exerciseCount: 2,
        firstExercises: 'Sentadilla · Peso muerto',
        updatedAt: at,
      );

      final map = state.toMap();
      expect(map.keys.toSet(), {'mode', 'routineName', 'exerciseCount', 'firstExercises', 'updatedAtMs'});
      expect(map, {
        'mode': 'planned',
        'routineName': 'Pierna',
        'exerciseCount': 2,
        'firstExercises': 'Sentadilla · Peso muerto',
        'updatedAtMs': at.millisecondsSinceEpoch,
      });
    });

    test('sin rutina hoy el modo sigue siendo planned y el nombre va null', () {
      final at = DateTime(2026, 1, 1, 9);
      final state = HomeWidgetState.planned(updatedAt: at);

      expect(state.toMap(), {
        'mode': 'planned',
        'routineName': null,
        'exerciseCount': null,
        'firstExercises': null,
        'updatedAtMs': at.millisecondsSinceEpoch,
      });
    });

    test('los primeros ejercicios son hasta tres, separados por « · »', () {
      final w = Workout(
        id: 'w1',
        name: 'Full',
        days: [],
        exercises: [
          for (final name in ['Sentadilla', 'Peso muerto', 'Dominadas', 'Press banca'])
            WorkoutExercise(exercise: Exercise(id: name, name: name), sets: 3, reps: 10),
        ],
      );

      expect(firstExercisesFor(w), 'Sentadilla · Peso muerto · Dominadas');
    });

    test('una rutina sin ejercicios no tiene primeros ejercicios', () {
      expect(firstExercisesFor(Workout(id: 'w1', name: 'Vacía', days: [], exercises: [])), isNull);
    });

    test('sin rutina no hay cuenta ni primeros ejercicios', () {
      final state = HomeWidgetState.forPlanned(null);

      expect(state.mode, HomeWidgetMode.planned);
      expect(state.routineName, isNull);
      expect(state.exerciseCount, isNull);
      expect(state.firstExercises, isNull);
    });

    test('con rutina cuenta sus ejercicios y saca los primeros', () {
      final state = HomeWidgetState.forPlanned(pierna());

      expect(state.mode, HomeWidgetMode.planned);
      expect(state.routineName, 'Pierna');
      expect(state.exerciseCount, 2);
      expect(state.firstExercises, 'Sentadilla · Peso muerto');
    });
  });

  group('estado workout (entreno en curso)', () {
    test('reutiliza el estado de la pantalla de bloqueo con las claves exactas del contrato', () {
      final endsAt = DateTime(2026, 1, 1, 10, 1, 30);
      final at = DateTime(2026, 1, 1, 10, 0);
      final lock = buildWorkoutLockState(
        exercises: [exercise('Sentadilla', planned: 4, done: 1)],
        routineName: 'Pierna',
        restState: RestTimerState.running,
        restEndsAt: endsAt,
        restTotal: const Duration(seconds: 90),
      )!;

      final state = HomeWidgetState.fromLock(lock, updatedAt: at);
      final map = state.toMap();

      expect(map.keys.toSet(), {
        'mode',
        'routineName',
        'exercise',
        'setNumber',
        'setTotal',
        'restState',
        'restEndsAtMs',
        'restTotalSeconds',
        'restRemainingSeconds',
        'updatedAtMs',
      });
      expect(map, {
        'mode': 'workout',
        'routineName': 'Pierna',
        'exercise': 'Sentadilla',
        'setNumber': 2,
        'setTotal': 4,
        'restState': 'running',
        'restEndsAtMs': endsAt.millisecondsSinceEpoch,
        'restTotalSeconds': 90,
        'restRemainingSeconds': null,
        'updatedAtMs': at.millisecondsSinceEpoch,
      });
    });

    test('en pausa lleva lo que queda y no la hora de fin', () {
      final at = DateTime(2026, 1, 1, 10, 0);
      final lock = buildWorkoutLockState(
        exercises: [exercise('Sentadilla', planned: 4, done: 1)],
        restState: RestTimerState.paused,
        restTotal: const Duration(seconds: 90),
        restRemaining: const Duration(seconds: 45),
      )!;

      final map = HomeWidgetState.fromLock(lock, updatedAt: at).toMap();

      expect(map['restState'], 'paused');
      expect(map['restEndsAtMs'], isNull);
      expect(map['restTotalSeconds'], 90);
      expect(map['restRemainingSeconds'], 45);
      // Un entrenamiento libre no tiene nombre de rutina
      expect(map['routineName'], isNull);
    });

    test('sin descanso el estado va en none y sin tiempos', () {
      final lock = buildWorkoutLockState(exercises: [exercise('Dominadas')], routineName: 'Espalda')!;

      final map = HomeWidgetState.fromLock(lock, updatedAt: DateTime(2026, 1, 1)).toMap();

      expect(map['mode'], 'workout');
      expect(map['routineName'], 'Espalda');
      expect(map['exercise'], 'Dominadas');
      expect(map['setNumber'], 1);
      expect(map['setTotal'], isNull);
      expect(map['restState'], 'none');
      expect(map['restEndsAtMs'], isNull);
      expect(map['restTotalSeconds'], isNull);
      expect(map['restRemainingSeconds'], isNull);
    });
  });

  group('canal spotter/home_widget', () {
    const channel = MethodChannel('spotter/home_widget');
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
    }

    test('publishPlanned manda update con el estado planned de la rutina', () async {
      setUpChannel();

      await HomeWidgetService.publishPlanned(pierna());

      expect(calls, hasLength(1));
      expect(calls.single.method, 'update');
      final map = calls.single.arguments as Map;
      expect(map['mode'], 'planned');
      expect(map['routineName'], 'Pierna');
      expect(map['exerciseCount'], 2);
      expect(map['firstExercises'], 'Sentadilla · Peso muerto');
      expect(map['updatedAtMs'], isA<int>());
    });

    test('publishPlanned(null) manda update con planned y la rutina a null', () async {
      setUpChannel();

      await HomeWidgetService.publishPlanned(null);

      final map = calls.single.arguments as Map;
      expect(map['mode'], 'planned');
      expect(map['routineName'], isNull);
      expect(map['exerciseCount'], isNull);
      expect(map['firstExercises'], isNull);
    });

    test('publishWorkout manda update con el estado del entreno en curso', () async {
      setUpChannel();
      final lock = buildWorkoutLockState(exercises: [exercise('Sentadilla', planned: 4, done: 1)], routineName: 'Pierna')!;

      await HomeWidgetService.publishWorkout(lock);

      expect(calls.single.method, 'update');
      final map = calls.single.arguments as Map;
      expect(map['mode'], 'workout');
      expect(map['routineName'], 'Pierna');
      expect(map['exercise'], 'Sentadilla');
      expect(map['setNumber'], 2);
      expect(map['setTotal'], 4);
      expect(map['restState'], 'none');
      expect(map['updatedAtMs'], isA<int>());
    });

    test('clear manda clear', () async {
      setUpChannel();

      await HomeWidgetService.clear();

      expect(calls.single.method, 'clear');
      expect(calls.single.arguments, isNull);
    });

    test('si el canal nativo no está registrado, publish y clear no lanzan', () async {
      setUpChannel(registered: false);

      await expectLater(HomeWidgetService.publishPlanned(pierna()), completes);
      await expectLater(HomeWidgetService.clear(), completes);
    });

    test('la costura de pruebas recibe los estados y el clear', () async {
      final seen = <HomeWidgetState?>[];
      HomeWidgetService.override = (state) async => seen.add(state);
      addTearDown(() => HomeWidgetService.override = null);
      final lock = buildWorkoutLockState(exercises: [exercise('Sentadilla', planned: 4)], routineName: 'Pierna')!;

      await HomeWidgetService.publishWorkout(lock);
      await HomeWidgetService.publishPlanned(pierna());
      await HomeWidgetService.clear();

      expect(seen, hasLength(3));
      expect(seen[0]!.mode, HomeWidgetMode.workout);
      expect(seen[1]!.mode, HomeWidgetMode.planned);
      expect(seen[1]!.routineName, 'Pierna');
      expect(seen[2], isNull);
    });
  });

  group('Android (widget nativo)', () {
    const kotlin = 'android/app/src/main/kotlin/com/example/ea_seminari9_flutter';

    test('el manifest registra SpotterWidgetProvider con APPWIDGET_UPDATE y su meta-data', () {
      final manifest = File('android/app/src/main/AndroidManifest.xml').readAsStringSync();

      expect(manifest, contains('SpotterWidgetProvider'));
      expect(manifest, contains('android.appwidget.action.APPWIDGET_UPDATE'));
      expect(manifest, contains('android.appwidget.provider'));
      expect(manifest, contains('@xml/spotter_widget_info'));
    });

    test('existen el provider, el layout y la info del widget', () {
      expect(File('$kotlin/SpotterWidgetProvider.kt').existsSync(), isTrue);

      final layout = File('android/app/src/main/res/layout/spotter_widget.xml').readAsStringSync();
      expect(layout, contains('@+id/widget_title'));

      final info = File('android/app/src/main/res/xml/spotter_widget_info.xml').readAsStringSync();
      expect(info, contains('android:updatePeriodMillis="0"'));
      expect(info, contains('home_screen'));
      expect(info, contains('@layout/spotter_widget'));
    });

    test('el layout solo usa vistas que RemoteViews entiende', () {
      final layout = File('android/app/src/main/res/layout/spotter_widget.xml').readAsStringSync();
      final tags = RegExp(r'<([A-Za-z][A-Za-z0-9_.]*)').allMatches(layout).map((m) => m.group(1)!).toSet();

      expect(tags, isNotEmpty);
      expect(tags.difference({'LinearLayout', 'TextView', 'ImageView'}), isEmpty);
    });

    test('el provider lee el estado guardado y pinta planned, workout y el texto neutro', () {
      final provider = File('$kotlin/SpotterWidgetProvider.kt').readAsStringSync();

      expect(provider, contains('AppWidgetProvider'));
      expect(provider, contains('spotter_home_widget'));
      expect(provider, contains('AppWidgetManager'));
      expect(provider, contains('RemoteViews'));
      expect(provider, contains('Hoy toca'));
      expect(provider, contains('R.string.spotter_widget_empty'));
      expect(provider, contains('MainActivity'));

      final strings = File('android/app/src/main/res/values/strings.xml').readAsStringSync();
      expect(strings, contains('Abre Spotter para ver tu entreno'));
    });

    test('MainActivity atiende el canal spotter/home_widget con update y clear', () {
      final main = File('$kotlin/MainActivity.kt').readAsStringSync();

      expect(main, contains('spotter/home_widget'));
      expect(main, contains('"update"'));
      expect(main, contains('"clear"'));
      expect(main, contains('MethodChannel'));
    });
  });
}
