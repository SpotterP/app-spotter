import 'package:flutter_test/flutter_test.dart';

import 'package:app_spotter/models/training.dart';
import 'package:app_spotter/models/watch_workout.dart';
import 'package:app_spotter/models/workout.dart';
import 'package:app_spotter/services/rest_timer.dart';
import 'package:app_spotter/services/watch_link.dart';

// Un ejercicio del catálogo para montar entrenamientos en los tests
Exercise exercise(String id, String name, {String category = 'LEGS'}) => Exercise(id: id, name: name, category: category);

// Un entrenamiento con dos ejercicios de tres series y diez repeticiones
List<ActiveExercise> training() => [
      ActiveExercise(exercise: exercise('e1', 'Sentadilla'), plannedSets: 3, plannedReps: 10),
      ActiveExercise(exercise: exercise('e2', 'Peso muerto'), plannedSets: 3, plannedReps: 8),
    ];

WatchCommand setDone({String id = 'c1', String exerciseId = 'e1', int reps = 10, double weight = 60, int? rpe, String? note}) => WatchCommand.setDone(
      id: id,
      createdAt: DateTime.fromMillisecondsSinceEpoch(1000),
      exerciseId: exerciseId,
      exerciseName: 'Sentadilla',
      reps: reps,
      weight: weight,
      rpe: rpe,
      note: note,
    );

void main() {
  // El canal del reloj se registra al empezar a escuchar, y para eso hace falta el binding de Flutter
  TestWidgetsFlutterBinding.ensureInitialized();

  group('lo que enseña el reloj', () {
    test('sin ejercicios no hay nada que enseñar', () {
      expect(buildWatchSnapshot(exercises: []), isNull);
    });

    test('enseña el ejercicio que toca, la serie, lo previsto y el siguiente ejercicio', () {
      final exercises = training();
      final snapshot = buildWatchSnapshot(exercises: exercises, routineName: 'Pierna', updatedAt: DateTime.fromMillisecondsSinceEpoch(5000))!;

      expect(snapshot.routineName, 'Pierna');
      expect(snapshot.exerciseId, 'e1');
      expect(snapshot.exercise, 'Sentadilla');
      expect(snapshot.setNumber, 1);
      expect(snapshot.setTotal, 3);
      expect(snapshot.plannedReps, 10);
      expect(snapshot.nextExercise, 'Peso muerto');
      expect(snapshot.doneSets, 0);
      expect(snapshot.plannedSets, 6);
      expect(snapshot.restState, WatchRestState.none);
    });

    test('al apuntar una serie avanza la serie y hereda lo último apuntado', () {
      final exercises = training();
      exercises.first.sets.add(ActiveSet(reps: 9, weight: 62.5));

      final snapshot = buildWatchSnapshot(exercises: exercises)!;

      expect(snapshot.setNumber, 2);
      expect(snapshot.lastReps, 9);
      expect(snapshot.lastWeight, 62.5);
      expect(snapshot.doneSets, 1);
    });

    test('con el descanso en marcha lleva la hora en la que acaba', () {
      final endsAt = DateTime.fromMillisecondsSinceEpoch(9000);
      final snapshot = buildWatchSnapshot(
        exercises: training(),
        restState: RestTimerState.running,
        restEndsAt: endsAt,
        restTotal: const Duration(seconds: 90),
      )!;

      expect(snapshot.restState, WatchRestState.running);
      expect(snapshot.restEndsAt, endsAt);
      expect(snapshot.restTotalSeconds, 90);
      expect(snapshot.restRemainingSeconds, isNull);
    });

    test('con el descanso en pausa lleva lo que queda', () {
      final snapshot = buildWatchSnapshot(
        exercises: training(),
        restState: RestTimerState.paused,
        restTotal: const Duration(seconds: 120),
        restRemaining: const Duration(seconds: 45),
      )!;

      expect(snapshot.restState, WatchRestState.paused);
      expect(snapshot.restEndsAt, isNull);
      expect(snapshot.restRemainingSeconds, 45);
    });

    test('el mapa que viaja al nativo se lee igual de vuelta', () {
      final endsAt = DateTime.fromMillisecondsSinceEpoch(9000);
      final original = buildWatchSnapshot(
        exercises: training(),
        routineName: 'Pierna',
        restState: RestTimerState.running,
        restEndsAt: endsAt,
        restTotal: const Duration(seconds: 90),
        updatedAt: DateTime.fromMillisecondsSinceEpoch(5000),
      )!;

      final back = WatchWorkoutSnapshot.fromMap(original.toMap())!;

      expect(back.exercise, original.exercise);
      expect(back.setNumber, original.setNumber);
      expect(back.setTotal, original.setTotal);
      expect(back.nextExercise, original.nextExercise);
      expect(back.restState, WatchRestState.running);
      expect(back.restEndsAt, endsAt);
      expect(back.updatedAt, original.updatedAt);
    });

    test('un estado roto o sin lo esencial no se lee', () {
      expect(WatchWorkoutSnapshot.fromMap(null), isNull);
      expect(WatchWorkoutSnapshot.fromMap('hola'), isNull);
      expect(WatchWorkoutSnapshot.fromMap({'exercise': 'Sentadilla'}), isNull);
      // Una serie que no puede existir
      expect(WatchWorkoutSnapshot.fromMap({'exercise': 'Sentadilla', 'setNumber': 0, 'updatedAtMs': 1}), isNull);
    });

    test('dos estados con lo mismo se distinguen solo por la hora de publicación', () {
      final a = buildWatchSnapshot(exercises: training(), updatedAt: DateTime.fromMillisecondsSinceEpoch(1000));
      final b = buildWatchSnapshot(exercises: training(), updatedAt: DateTime.fromMillisecondsSinceEpoch(2000));

      expect(sameWatchState(a, b), isTrue);
    });
  });

  group('lo que manda el reloj', () {
    test('una serie hecha con repeticiones, RPE y nota se lee', () {
      final command = WatchCommand.fromMap({
        'id': 'c1',
        'type': 'setDone',
        'createdAtMs': 1000,
        'exerciseId': 'e1',
        'exerciseName': 'Sentadilla',
        'reps': 10,
        'weight': 60.0,
        'rpe': 8,
        'note': '  la última   fue dura ',
      })!;

      expect(command.type, WatchCommandType.setDone);
      expect(command.reps, 10);
      expect(command.weight, 60.0);
      expect(command.rpe, 8);
      expect(command.note, 'la última fue dura');
    });

    test('un comando roto no se lee', () {
      expect(WatchCommand.fromMap(null), isNull);
      expect(WatchCommand.fromMap({'type': 'setDone', 'exerciseId': 'e1', 'reps': 10, 'weight': 60}), isNull);
      expect(WatchCommand.fromMap({'id': 'c1', 'type': 'setDone', 'exerciseId': 'e1', 'reps': 0, 'weight': 60}), isNull);
      expect(WatchCommand.fromMap({'id': 'c1', 'type': 'setDone', 'exerciseId': 'e1', 'reps': 10}), isNull);
      expect(WatchCommand.fromMap({'id': 'c1', 'type': 'setDone', 'reps': 10, 'weight': 60}), isNull);
    });

    test('un RPE fuera de 1 a 10 se descarta pero la serie entra', () {
      final command = WatchCommand.fromMap({'id': 'c1', 'type': 'setDone', 'exerciseId': 'e1', 'reps': 10, 'weight': 60, 'rpe': 12})!;

      expect(command.rpe, isNull);
    });

    test('una nota larguísima se recorta a lo que guarda el servidor', () {
      final command = WatchCommand.fromMap({
        'id': 'c1',
        'type': 'setDone',
        'exerciseId': 'e1',
        'reps': 10,
        'weight': 60,
        'note': 'x' * 500,
      })!;

      expect(command.note!.length, maxSetNoteLength);
    });

    test('pedir el estado se lee aunque no traiga serie', () {
      final command = WatchCommand.fromMap({'id': 'c1', 'type': 'requestSnapshot'})!;

      expect(command.type, WatchCommandType.requestSnapshot);
    });
  });

  group('el puente con el reloj', () {
    late List<ActiveExercise> exercises;
    late List<(ActiveExercise, ActiveSet)> applied;
    late List<String> persisted;

    WatchBridge bridge({bool accepts = true, Iterable<String> alreadyApplied = const []}) => WatchBridge(
          exercises: exercises,
          routineName: () => 'Pierna',
          onSetDone: (exercise, set) {
            if (!accepts) return false;
            exercise.sets.add(set);
            applied.add((exercise, set));
            return true;
          },
          applied: AppliedWatchCommands(alreadyApplied),
          persistApplied: (ids) async {
            persisted = [...ids];
          },
          restoreApplied: () async => [...alreadyApplied],
          now: () => DateTime.fromMillisecondsSinceEpoch(1000),
        );

    setUp(() {
      exercises = training();
      applied = [];
      persisted = [];
    });

    test('la serie que apunta el reloj entra en el ejercicio que toca', () {
      final puente = bridge();

      expect(puente.handle(setDone(reps: 12, weight: 70, rpe: 9, note: 'nota')), isTrue);

      final set = exercises.first.sets.single;
      expect(set.reps, 12);
      expect(set.weight, 70);
      expect(set.rpe, 9);
      expect(set.note, 'nota');
      expect(persisted, contains('c1'));
    });

    test('el mismo comando repetido no apunta la serie dos veces', () {
      final puente = bridge();

      expect(puente.handle(setDone()), isTrue);
      expect(puente.handle(setDone()), isFalse);
      expect(exercises.first.sets.length, 1);
    });

    test('un comando ya aplicado antes de abrir la pantalla no se vuelve a aplicar', () async {
      final puente = bridge(alreadyApplied: ['c1']);
      await puente.listen();

      expect(puente.handle(setDone()), isFalse);
      expect(exercises.first.sets, isEmpty);
    });

    test('si la serie no entra (le falta un dato) se queda para el siguiente aviso', () {
      final puente = bridge(accepts: false);

      expect(puente.handle(setDone()), isFalse);
      expect(persisted, isEmpty);
    });

    test('una serie de un ejercicio que ya no está en el entreno se ignora sin repetirse', () {
      final puente = bridge();
      final otro = WatchCommand.setDone(
        id: 'c9',
        createdAt: DateTime.fromMillisecondsSinceEpoch(1000),
        exerciseId: 'e9',
        exerciseName: 'Press banca',
        reps: 10,
        weight: 40,
      );

      expect(puente.handle(otro), isFalse);
      expect(exercises.first.sets, isEmpty);
      expect(persisted, contains('c9'));
    });

    test('el ejercicio se busca por nombre si el id no está', () {
      final puente = bridge();

      expect(puente.handle(setDone(exerciseId: 'viejo-1')), isTrue);
      expect(exercises.first.sets.length, 1);
    });

    test('pedir el estado no apunta nada', () {
      final puente = bridge();

      expect(puente.handle(WatchCommand.fromMap({'id': 'r1', 'type': 'requestSnapshot'})!), isFalse);
      expect(exercises.first.sets, isEmpty);
    });

    test('al cerrar la pantalla el reloj deja de apuntar series', () {
      final puente = bridge()..dispose();

      expect(puente.handle(setDone()), isFalse);
      expect(exercises.first.sets, isEmpty);
    });

    test('publica lo que toca y no repite lo mismo', () async {
      final publicado = <WatchWorkoutSnapshot?>[];
      WatchLink.override = (state) async => publicado.add(state);
      addTearDown(() => WatchLink.override = null);

      final puente = bridge();
      await puente.publish(puente.snapshot());
      await puente.publish(puente.snapshot());

      expect(publicado.length, 1);
      expect(publicado.single!.exercise, 'Sentadilla');
    });

    test('sin ejercicios el reloj se queda sin entreno', () async {
      final publicado = <WatchWorkoutSnapshot?>[];
      WatchLink.override = (state) async => publicado.add(state);
      addTearDown(() => WatchLink.override = null);

      final puente = bridge();
      await puente.publish(null);

      expect(publicado, [null]);
    });

    test('al limpiar el reloj deja de enseñar el entreno', () async {
      final publicado = <WatchWorkoutSnapshot?>[];
      WatchLink.override = (state) async => publicado.add(state);
      addTearDown(() => WatchLink.override = null);

      final puente = bridge();
      await puente.publish(puente.snapshot());
      await puente.clear();

      expect(publicado.last, isNull);
    });
  });
}
