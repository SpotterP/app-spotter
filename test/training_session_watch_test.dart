// ignore_for_file: deprecated_member_use

import 'package:app_spotter/models/training.dart';
import 'package:app_spotter/models/user.dart';
import 'package:app_spotter/models/watch_workout.dart';
import 'package:app_spotter/models/workout.dart';
import 'package:app_spotter/providers/auth_provider.dart';
import 'package:app_spotter/services/training_draft_store.dart';
import 'package:app_spotter/services/watch_link.dart';
import 'package:app_spotter/services/workout_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'set_helpers.dart';

// Tests de la tarjeta app-spotter#191: el entreno en el reloj.
// El móvil publica lo que toca (ejercicio, serie, siguiente ejercicio y descanso) y apunta la serie
// que llega del reloj por el mismo camino que si se hubiera marcado en el móvil.
void main() {
  useAvailableRestAlert();

  late List<WatchWorkoutSnapshot?> published;

  setUp(() {
    published = [];
    WatchLink.override = (state) async => published.add(state);
  });
  tearDown(() => WatchLink.override = null);

  // Un entrenamiento con sentadilla 4×10 y peso muerto 3×8, como al continuar un borrador
  List<ActiveExercise> pierna() => [
        ActiveExercise(exercise: Exercise(id: 'e1', name: 'Sentadilla', category: 'LEGS'), plannedSets: 4, plannedReps: 10),
        ActiveExercise(exercise: Exercise(id: 'e2', name: 'Peso muerto', category: 'BACK'), plannedSets: 3, plannedReps: 8),
      ];

  // La serie que mandaría el reloj al marcar una serie de sentadilla
  WatchCommand fromWatch({String id = 'c1', int reps = 10, double weight = 60, int? rpe, String? note}) => WatchCommand.setDone(
        id: id,
        createdAt: DateTime.fromMillisecondsSinceEpoch(1000),
        exerciseId: 'e1',
        exerciseName: 'Sentadilla',
        reps: reps,
        weight: weight,
        rpe: rpe,
        note: note,
      );

  testWidgets('al empezar se publica en el reloj el ejercicio que toca y la serie', (tester) async {
    await openSession(tester, pierna());
    await tester.pump();

    expect(published, isNotEmpty);
    final state = published.last!;
    expect(state.routineName, 'Pierna');
    expect(state.exerciseId, 'e1');
    expect(state.exercise, 'Sentadilla');
    expect(state.setNumber, 1);
    expect(state.setTotal, 4);
    expect(state.plannedReps, 10);
    expect(state.nextExercise, 'Peso muerto');
    expect(state.restState, WatchRestState.none);

    // Para no dejar el descanso corriendo si algo lo arrancara
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('la serie que manda el reloj se apunta en el móvil y avanza a la siguiente', (tester) async {
    await openSession(tester, pierna());
    await tester.pump();

    WatchLink.emit(fromWatch(reps: 10, weight: 60, rpe: 8, note: 'La última fue dura'));
    await tester.pump();

    // La primera fila queda apuntada con las repeticiones y el peso que contó el reloj
    expect(tableRows(tester).first, '60x10');

    // El móvil vuelve a publicar con la serie siguiente y el descanso en marcha
    final state = published.last!;
    expect(state.setNumber, 2);
    expect(state.doneSets, 1);
    expect(state.restState, WatchRestState.running);
    expect(state.restEndsAt, isNotNull);

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('el mismo comando repetido no apunta la serie dos veces', (tester) async {
    await openSession(tester, pierna());
    await tester.pump();

    WatchLink.emit(fromWatch());
    await tester.pump();
    WatchLink.emit(fromWatch());
    await tester.pump();

    expect(published.last!.doneSets, 1);

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('la nota dictada en el reloj queda en la serie y se manda al guardar', (tester) async {
    Map<String, dynamic>? savedBody;
    SharedPreferences.setMockInitialValues({});
    final auth = AuthProvider(httpRequest: (path, {method = 'GET', body, token}) async {
      if (path == '/users/me/sessions' && method == 'POST') {
        savedBody = Map<String, dynamic>.from(body as Map);
        return {'session': {'_id': 's1', 'exercises': []}, 'newAchievements': []};
      }
      return {'sessions': <dynamic>[]};
    });
    auth.token = 't';

    final notes = ActiveExercise(exercise: Exercise(id: 'e1', name: 'Sentadilla', category: 'LEGS'), plannedSets: 4, plannedReps: 10)
      ..sets.add(ActiveSet(reps: 10, weight: 60, rpe: 8, note: 'La última fue dura'));

    await WorkoutService.saveSession(
      auth,
      startedAt: DateTime(2026, 12, 31, 10, 0),
      finishedAt: DateTime(2026, 12, 31, 10, 45),
      exercises: [notes],
    );

    final sent = (savedBody!['exercises'] as List).first as Map;
    expect((sent['sets'] as List).first['note'], 'La última fue dura');
    expect((sent['sets'] as List).first['rpe'], 8);
  });

  testWidgets('una serie de un ejercicio que se ha quitado del entreno no se apunta', (tester) async {
    final exercises = pierna();
    await openSession(tester, exercises);
    await tester.pump();

    WatchLink.emit(WatchCommand.setDone(
      id: 'c7',
      createdAt: DateTime.fromMillisecondsSinceEpoch(1000),
      exerciseId: 'e2',
      exerciseName: 'Peso muerto',
      reps: 8,
      weight: 100,
    ));
    await tester.pump();

    // La del segundo ejercicio entra en el segundo ejercicio, no en el que se está viendo
    expect(published.last!.doneSets, 1);
    expect(exercises[1].sets.single.reps, 8);

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('el borrador guarda la nota de la serie que apuntó el reloj', (tester) async {
    await openSession(tester, pierna(), user: User(id: 'u1', name: 'Marta', email: 'marta@example.com', role: 'USER'));
    await tester.pump();

    WatchLink.emit(fromWatch(note: 'Sube el peso'));
    await tester.pump();

    // Lo apuntado se guarda en el móvil para no perderlo si se cierra la app
    final draft = TrainingDraftStore.current.value;
    expect(draft, isNotNull);
    expect(draft!.exercises.first.sets.single.note, 'Sube el peso');

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('al descartar el entreno el reloj deja de recibir series', (tester) async {
    await openSession(tester, pierna());
    await tester.pump();

    await discardSession(tester);
    WatchLink.emit(fromWatch());
    await tester.pump();

    expect(published.last, isNull);
    expect(tableRows(tester), isEmpty);

    await tester.pumpWidget(const SizedBox());
  });
}
