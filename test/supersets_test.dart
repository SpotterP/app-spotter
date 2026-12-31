import 'package:app_spotter/models/progress.dart';
import 'package:app_spotter/models/training.dart';
import 'package:app_spotter/models/training_draft.dart';
import 'package:app_spotter/models/user.dart';
import 'package:app_spotter/models/workout.dart';
import 'package:app_spotter/providers/auth_provider.dart';
import 'package:app_spotter/screens/routine_edit_screen.dart';
import 'package:app_spotter/screens/session_detail_screen.dart';
import 'package:app_spotter/screens/training_session_screen.dart';
import 'package:app_spotter/services/training_draft_store.dart';
import 'package:app_spotter/utils/supersets.dart';
import 'package:app_spotter/widgets/current_exercise_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'set_helpers.dart';

// Superseries: unir y separar en la rutina, y entrenarlas sin descanso entre los dos ejercicios
void main() {
  // En los tests no hay plugin de avisos: se simula uno disponible
  useAvailableRestAlert();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    TrainingDraftStore.current.value = null;
  });

  group('números de grupo', () {
    test('los seguidos que van unidos comparten número y los sueltos no llevan', () {
      expect(supersetGroups([true, false, false, true, false]), [1, 1, null, 2, 2]);
      expect(supersetLinks([1, 1, null, 2, 2]), [true, false, false, true, false]);
    });

    test('no deja pasar de cuatro ejercicios', () {
      expect(canLinkSuperset([true, true, false, false, false], 2), isTrue);
      expect(canLinkSuperset([true, true, true, false, false], 3), isFalse);
    });
  });

  group('turnos', () {
    ActiveExercise exercise(String id) => ActiveExercise(exercise: Exercise(id: id, name: id), plannedSets: 2, plannedReps: 10, supersetGroup: 1);
    final set = ActiveSet(reps: 10, weight: 40);

    test('se alternan y solo se descansa al cerrar la vuelta', () {
      final press = exercise('press');
      final remo = exercise('remo');
      final progress = TrainingProgress([press, remo]);

      press.sets.add(set);
      expect(progress.restsAfter(press), isFalse);
      expect(progress.current, remo);

      remo.sets.add(set);
      expect(progress.restsAfter(remo), isTrue);
      expect(progress.current, press);
    });

    test('el borrador guarda la superserie', () {
      final restored = exercisesFromJson(exercisesToJson([exercise('press')]))!;

      expect(restored.single.supersetGroup, 1);
    });
  });

  AuthProvider session(Future<dynamic> Function(String path, String method, Map<String, dynamic>? body) answer) {
    final auth = AuthProvider(httpRequest: (path, {method = 'GET', body, token}) async => answer(path, method, body));
    auth.user = User(id: 'u1', name: 'Marta', email: 'marta@example.com', role: 'USER');
    auth.token = 't';
    auth.refreshToken = 'r';
    return auth;
  }

  Future<void> open(WidgetTester tester, AuthProvider auth, Widget screen) async {
    tester.view.physicalSize = const Size(600, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(ChangeNotifierProvider<AuthProvider>.value(value: auth, child: MaterialApp(home: screen)));
    await tester.pumpAndSettle();
  }

  testWidgets('uno dos ejercicios en la rutina, se guardan juntos y los puedo separar', (tester) async {
    Map<String, dynamic>? saved;
    final auth = session((path, method, body) async {
      if (method == 'PUT') saved = body;
      return {
        'workout': {
          '_id': 'w1',
          'name': 'Torso',
          'exercises': [
            {'exercise': {'_id': 'e1', 'name': 'Press banca'}, 'sets': 4, 'reps': 10},
            {'exercise': {'_id': 'e2', 'name': 'Remo con barra'}, 'sets': 4, 'reps': 10},
          ],
        },
      };
    });
    await open(tester, auth, const RoutineEditScreen(workoutId: 'w1'));

    Future<void> tapText(String text) async {
      await tester.ensureVisible(find.text(text));
      await tester.pumpAndSettle();
      await tester.tap(find.text(text));
      await tester.pumpAndSettle();
    }

    await tapText('Press banca');
    await tapText('Superserie con Remo con barra');
    await tapText('Listo');
    expect(find.byKey(const Key('superset-e1')), findsOneWidget);
    expect(find.text('4 × 10, superserie'), findsNWidgets(2));

    await tester.tap(find.text('Guardar cambios'));
    await tester.pumpAndSettle();
    expect((saved!['exercises'] as List).map((e) => e['supersetGroup']), [1, 1]);

    await tester.pump(const Duration(seconds: 7));
    await tester.pumpAndSettle();
    await tapText('Press banca');
    await tapText('Superserie con Remo con barra');
    await tapText('Listo');
    expect(find.byKey(const Key('superset-e1')), findsNothing);
    expect(find.text('4 × 10'), findsNWidgets(2));
  });

  testWidgets('al entrenar, el descanso solo salta al acabar el segundo ejercicio', (tester) async {
    final workout = Workout(id: 'w1', name: 'Torso', days: [], exercises: [
      WorkoutExercise(exercise: Exercise(id: 'e1', name: 'Press banca'), sets: 2, reps: 10, supersetGroup: 1),
      WorkoutExercise(exercise: Exercise(id: 'e2', name: 'Remo con barra'), sets: 2, reps: 10, supersetGroup: 1),
    ]);
    await open(tester, session((path, method, body) async => {'sessions': <dynamic>[]}), TrainingSessionScreen(workout: workout));

    // Los dos van juntos en una tarjeta de grupo, con la marca una sola vez
    expect(find.text('Superserie 1'), findsOneWidget);
    final group = find.byType(SupersetGroupCard);

    await tickSet(tester, weight: '40', within: group);
    expect(find.text('Descansando'), findsNothing);

    // Se alternan: ahora toca el segundo, que sale desplegado en el mismo grupo
    await tickSet(tester, weight: '40', within: group);
    expect(find.text('Descansando'), findsOneWidget);

    // Se desmonta para que el temporizador no quede encendido al acabar el test
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('en el historial veo los dos ejercicios unidos', (tester) async {
    final done = TrainingSession.fromJson({
      '_id': 's1',
      'startedAt': '2026-12-08T18:00:00.000Z',
      'exercises': [
        for (final name in ['Press banca', 'Remo con barra'])
          {
            'exercise': {'_id': name, 'name': name},
            'supersetGroup': 1,
            'sets': [
              {'reps': 10, 'weight': 40},
            ],
          },
      ],
    });

    await open(tester, session((path, method, body) async => null), SessionDetailScreen(session: done, routineName: 'Torso', allSessions: [done]));

    expect(find.text('Superserie 1'), findsNWidgets(2));
  });
}
