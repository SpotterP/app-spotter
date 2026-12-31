// Este archivo usa widgets de material.dart, que Flutter 3.50 marca como obsoleto (el mismo aviso que
// tiene el resto de la app). Se silencia aquí para que este test no sume incidencias nuevas.
// ignore_for_file: deprecated_member_use

import 'package:app_spotter/models/training.dart';
import 'package:app_spotter/models/training_draft.dart';
import 'package:app_spotter/models/user.dart';
import 'package:app_spotter/models/workout.dart';
import 'package:app_spotter/providers/auth_provider.dart';
import 'package:app_spotter/screens/training_screen.dart';
import 'package:app_spotter/screens/training_session_screen.dart';
import 'package:app_spotter/services/home_widget_service.dart';
import 'package:app_spotter/services/training_draft_store.dart';
import 'package:app_spotter/services/workout_lock_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'set_helpers.dart';

// Tests de la tarjeta #274: la app publica en el widget de inicio la rutina de hoy (planned)
// mientras no se entrena y el entreno en curso (workout) mientras se entrena.
void main() {
  useAvailableRestAlert();

  late List<HomeWidgetState?> published;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    TrainingDraftStore.current.value = null;
    published = [];
    HomeWidgetService.override = (state) async => published.add(state);
    WorkoutLockScreen.override = (state) async {};
  });
  tearDown(() {
    HomeWidgetService.override = null;
    WorkoutLockScreen.override = null;
  });

  // La rutina Pierna: sentadilla 4×10 y peso muerto 3×8
  Workout pierna() => Workout(
        id: 'w1',
        name: 'Pierna',
        days: [],
        exercises: [
          WorkoutExercise(exercise: Exercise(id: 'e1', name: 'Sentadilla', category: 'LEGS'), sets: 4, reps: 10),
          WorkoutExercise(exercise: Exercise(id: 'e2', name: 'Peso muerto', category: 'BACK'), sets: 3, reps: 8),
        ],
      );

  String todayKey() => weekDays[DateTime.now().weekday - 1].$1;

  Map<String, dynamic> workoutJson(String id, String name, {List<String> days = const [], int exercises = 2}) => {
        '_id': id,
        'name': name,
        'days': days,
        'exercises': [
          for (var i = 1; i <= exercises; i++)
            {'exercise': {'_id': 'e-$id-$i', 'name': 'Ejercicio $i $name'}, 'sets': 3, 'reps': 10},
        ],
      };

  AuthProvider fakeAuth(List<Map<String, dynamic>> workouts) {
    final auth = AuthProvider(httpRequest: (path, {method = 'GET', body, token}) async {
      if (path.startsWith('/exercises?')) {
        return {
          'exercises': [
            {'_id': 'e9', 'name': 'Aperturas', 'category': 'CHEST'},
          ],
          'pagination': {'page': 1, 'limit': 20, 'total': 1, 'hasNextPage': false},
        };
      }
      if (path.startsWith('/users/me/sessions/days')) return {'days': <String>[]};
      if (path.startsWith('/users/me/readiness')) return {'readiness': <String, dynamic>{}};
      return {'workouts': workouts, 'sessions': <dynamic>[], 'templates': <dynamic>[]};
    });
    auth.user = User(id: 'u1', name: 'Marta', email: 'marta@example.com', role: 'USER');
    auth.token = 't';
    auth.refreshToken = 'r';
    return auth;
  }

  group('pestaña Entrenar (planned)', () {
    Future<void> openTraining(WidgetTester tester, List<Map<String, dynamic>> workouts) async {
      tester.view.physicalSize = const Size(360, 2400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(ChangeNotifierProvider<AuthProvider>.value(
        value: fakeAuth(workouts),
        child: const MaterialApp(home: TrainingScreen()),
      ));
      await tester.pumpAndSettle();
    }

    testWidgets('S3: publica planned con la rutina que toca hoy', (tester) async {
      await openTraining(tester, [workoutJson('w1', 'Pierna', days: [todayKey()])]);

      expect(published, isNotEmpty);
      final state = published.last!;
      expect(state.mode, HomeWidgetMode.planned);
      expect(state.routineName, 'Pierna');
      expect(state.exerciseCount, 2);
      expect(state.firstExercises, 'Ejercicio 1 Pierna · Ejercicio 2 Pierna');
    });

    testWidgets('si hoy no toca ninguna rutina publica planned sin rutina', (tester) async {
      await openTraining(tester, [workoutJson('w1', 'Pierna', days: const [])]);

      expect(published, isNotEmpty);
      final state = published.last!;
      expect(state.mode, HomeWidgetMode.planned);
      expect(state.routineName, isNull);
    });

    testWidgets('con un entreno a medias no pisa el estado del entreno en curso', (tester) async {
      TrainingDraftStore.current.value = TrainingDraft(
        userId: 'u1',
        workoutId: 'w1',
        workoutName: 'Pierna',
        startedAt: DateTime.now(),
        exercises: [ActiveExercise(exercise: Exercise(id: 'e1', name: 'Sentadilla'))],
      );

      await openTraining(tester, [workoutJson('w1', 'Pierna', days: [todayKey()])]);

      expect(published.where((s) => s!.mode == HomeWidgetMode.planned), isEmpty);
    });
  });

  group('entreno en curso (workout)', () {
    Finder card(String name) => find.ancestor(of: find.text(name), matching: find.byType(Card)).first;

    Future<void> openSession(WidgetTester tester, Workout workout) async {
      tester.view.physicalSize = const Size(800, 3000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(ChangeNotifierProvider<AuthProvider>.value(
        value: fakeAuth(const []),
        child: MaterialApp(home: TrainingSessionScreen(workout: workout)),
      ));
      await tester.pumpAndSettle();
    }

    testWidgets('al empezar se publica el entreno en curso con el ejercicio y la serie', (tester) async {
      await openSession(tester, pierna());

      final state = published.last!;
      expect(state.mode, HomeWidgetMode.workout);
      expect(state.routineName, 'Pierna');
      expect(state.exercise, 'Sentadilla');
      expect(state.setNumber, 1);
      expect(state.setTotal, 4);
      expect(state.restState, RestLockState.none);
    });

    testWidgets('al apuntar una serie se publica la siguiente con el descanso', (tester) async {
      await openSession(tester, pierna());

      await tickSet(tester, weight: '60', within: card('Sentadilla'));
      await tester.pump();

      final state = published.last!;
      expect(state.mode, HomeWidgetMode.workout);
      expect(state.setNumber, 2);
      expect(state.restState, RestLockState.running);
      expect(state.restEndsAt, isNotNull);

      await tester.tap(find.text('Cancelar'));
      await tester.pump();
    });

    testWidgets('al descartar se vuelve a planned con la rutina', (tester) async {
      await openSession(tester, pierna());

      await tester.tap(find.text('Descartar entrenamiento'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Descartar'));
      await tester.pumpAndSettle();

      final state = published.last!;
      expect(state.mode, HomeWidgetMode.planned);
      expect(state.routineName, 'Pierna');
      expect(state.exerciseCount, 2);
    });

    testWidgets('al guardar se vuelve a planned con la rutina', (tester) async {
      await openSession(tester, pierna());
      await tickSet(tester, weight: '60', within: card('Sentadilla'));

      await tester.tap(find.text('Finalizar'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Ver el resumen'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Guardar entreno'));
      await tester.pumpAndSettle();

      expect(published.where((s) => s!.mode == HomeWidgetMode.workout), isNotEmpty);
      final state = published.last!;
      expect(state.mode, HomeWidgetMode.planned);
      expect(state.routineName, 'Pierna');
    });
  });
}
