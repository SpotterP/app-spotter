// Este archivo usa widgets de material.dart, que Flutter 3.50 marca como obsoleto (el mismo aviso que
// tiene el resto de la app). Se silencia aquí para que este test no sume incidencias nuevas.
// ignore_for_file: deprecated_member_use

import 'package:app_spotter/models/progress.dart';
import 'package:app_spotter/models/training.dart';
import 'package:app_spotter/models/workout.dart';
import 'package:app_spotter/providers/auth_provider.dart';
import 'package:app_spotter/screens/training_session_screen.dart';
import 'package:app_spotter/widgets/elapsed_time.dart';
import 'package:app_spotter/widgets/record_banner.dart';
import 'package:app_spotter/widgets/session/session_header.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'set_helpers.dart';

// Entrenamiento en curso (pantalla 02 del mockup): cabecera de progreso, ejercicio que toca y aviso de récord
void main() {
  // En los tests no hay plugin de avisos: se simula uno disponible
  useAvailableRestAlert();

  Workout pierna() => Workout(
        id: 'w1',
        name: 'Pierna',
        days: [],
        exercises: [
          WorkoutExercise(exercise: Exercise(id: 'e1', name: 'Sentadilla', category: 'LEGS'), sets: 2, reps: 8),
          WorkoutExercise(exercise: Exercise(id: 'e2', name: 'Prensa', category: 'LEGS'), sets: 4, reps: 12),
          WorkoutExercise(exercise: Exercise(id: 'e3', name: 'Curl femoral', category: 'LEGS'), sets: 3, reps: 12),
        ],
      );

  // La última vez: la sentadilla se hizo a 70 kg
  List<Map<String, dynamic>> history() => [
        {
          '_id': 's1',
          'workout': 'w1',
          'startedAt': '2026-11-20T18:00:00.000Z',
          'exercises': [
            {
              'exercise': {'_id': 'e1', 'name': 'Sentadilla'},
              'sets': [
                {'reps': 8, 'weight': 70},
                {'reps': 8, 'weight': 70},
              ],
            },
          ],
        },
      ];

  Future<void> open(WidgetTester tester, {List<Map<String, dynamic>> sessions = const []}) async {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
    tester.view.physicalSize = const Size(390, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final auth = AuthProvider(httpRequest: (path, {method = 'GET', body, token}) async => {'sessions': sessions});
    auth.token = 'token';
    auth.refreshToken = 'refresh';

    await tester.pumpWidget(
      ChangeNotifierProvider<AuthProvider>.value(
        value: auth,
        child: MaterialApp(home: TrainingSessionScreen(workout: pierna())),
      ),
    );
    await tester.pumpAndSettle();
  }

  // Lo que anuncia el tramo de un ejercicio
  Finder segment(String name, int done, int total) => find.bySemanticsLabel('$name, $done de $total series');

  group('cabecera', () {
    testWidgets('arriba están el nombre, Acabar y un tramo por ejercicio', (tester) async {
      await open(tester);

      expect(find.descendant(of: find.byType(SessionHeader), matching: find.text('Pierna')), findsOneWidget);
      expect(find.byType(ElapsedTime), findsOneWidget);
      expect(find.text('Acabar'), findsOneWidget);
      expect(segment('Sentadilla', 0, 2), findsOneWidget);
      expect(segment('Prensa', 0, 4), findsOneWidget);
      expect(segment('Curl femoral', 0, 3), findsOneWidget);
    });

    testWidgets('al hacer una serie su tramo pasa a 1 de 2', (tester) async {
      await open(tester);

      await tickSet(tester, weight: '60');

      expect(segment('Sentadilla', 1, 2), findsOneWidget);
    });

    testWidgets('al tocar un tramo se pasa a ese ejercicio', (tester) async {
      await open(tester);

      await tapShown(tester, segment('Prensa', 0, 4));

      expect(viewedExercise(tester), 'PRENSA');
      expect(find.text('SERIE 1 DE 4'), findsOneWidget);
    });
  });

  group('ejercicio que toca', () {
    testWidgets('el que toca sale en grande, con sus series, su panel y Ver cómo se hace', (tester) async {
      await open(tester);

      expect(viewedExercise(tester), 'SENTADILLA');
      expect(find.text('SERIE 1 DE 2'), findsOneWidget);
      expect(find.byTooltip('Serie hecha'), findsNWidgets(2));
      expect(find.bySemanticsLabel('Ver cómo se hace Sentadilla'), findsOneWidget);
    });

    testWidgets('los pendientes salen en la lista de todos y al tocar uno se ven sus series', (tester) async {
      await open(tester);

      await tapShown(tester, find.byTooltip('Todos los ejercicios'));
      expect(inSheet('4 series de 12'), findsOneWidget);
      expect(inSheet('3 series de 12'), findsOneWidget);

      await tapShown(tester, inSheet('Prensa'));
      expect(viewedExercise(tester), 'PRENSA');
      expect(find.byTooltip('Serie hecha'), findsNWidgets(4));
    });

    testWidgets('al acabar el ejercicio, tras el descanso toca el siguiente', (tester) async {
      await open(tester);

      await tickSet(tester, weight: '60');
      await tickSet(tester, weight: '80');
      // Mientras se descansa sigue a la vista lo hecho y abajo lo que viene
      expect(viewedExercise(tester), 'SENTADILLA');
      expect(find.text('Después, prensa'), findsOneWidget);

      await tapShown(tester, find.text('Saltar'));

      expect(viewedExercise(tester), 'PRENSA');
      expect(find.text('SERIE 1 DE 4'), findsOneWidget);
      await tapShown(tester, find.byTooltip('Todos los ejercicios'));
      expect(inSheet('Hecho'), findsOneWidget);
    });

    testWidgets('los músculos de hoy van con la lista y descartar, al acabar', (tester) async {
      await open(tester);

      await tapShown(tester, find.byTooltip('Todos los ejercicios'));
      expect(inSheet('Músculos de hoy'), findsOneWidget);
      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();

      await tapShown(tester, find.text('Acabar'));
      expect(inSheet('Descartar el entreno'), findsOneWidget);
    });
  });

  group('superseries', () {
    testWidgets('en una superserie se dice con quién va y se pasa al otro sin descansar', (tester) async {
      SharedPreferences.setMockInitialValues({});
      FlutterSecureStorage.setMockInitialValues({});
      tester.view.physicalSize = const Size(390, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      final workout = Workout(id: 'w2', name: 'Torso', days: [], exercises: [
        WorkoutExercise(exercise: Exercise(id: 'a', name: 'Press banca'), sets: 2, reps: 10, supersetGroup: 1),
        WorkoutExercise(exercise: Exercise(id: 'b', name: 'Remo con barra'), sets: 2, reps: 10, supersetGroup: 1),
        WorkoutExercise(exercise: Exercise(id: 'c', name: 'Curl'), sets: 3, reps: 12),
      ]);
      final auth = AuthProvider(httpRequest: (path, {method = 'GET', body, token}) async => {'sessions': <dynamic>[]});
      auth.token = 'token';
      auth.refreshToken = 'refresh';

      await tester.pumpWidget(ChangeNotifierProvider<AuthProvider>.value(value: auth, child: MaterialApp(home: TrainingSessionScreen(workout: workout))));
      await tester.pumpAndSettle();

      expect(find.text('Seguido de Remo con barra, sin descansar'), findsOneWidget);

      await tickSet(tester, weight: '60');

      expect(viewedExercise(tester), 'REMO CON BARRA');
      expect(find.text('Seguido de Press banca, sin descansar'), findsOneWidget);
      expect(find.text('Saltar'), findsNothing);
    });
  });

  group('aviso de récord', () {
    testWidgets('sin superar lo de la última vez no hay aviso', (tester) async {
      await open(tester, sessions: history());

      await tickSet(tester, weight: '70');

      expect(find.textContaining('Nuevo récord'), findsNothing);
    });

    testWidgets('al superar el mejor peso de la última vez sale Nuevo récord y se puede cerrar', (tester) async {
      await open(tester, sessions: history());

      await tickSet(tester, weight: '80');

      expect(find.text('Nuevo récord: Sentadilla, 80 kg × 8'), findsOneWidget);

      await tapShown(tester, find.byTooltip('Cerrar aviso'));
      expect(find.textContaining('Nuevo récord'), findsNothing);
    });

    test('sessionRecord devuelve la mejor serie que supera la última vez, y null sin historial', () {
      final squat = ActiveExercise(exercise: Exercise(id: 'e1', name: 'Sentadilla'), plannedSets: 2, plannedReps: 8)
        ..sets.addAll([ActiveSet(reps: 8, weight: 60), ActiveSet(reps: 6, weight: 80)]);
      final last = {'e1': [SessionSet(reps: 8, weight: 70)]};

      final record = sessionRecord([squat], last)!;
      expect((record.name, record.weight, record.reps), ('Sentadilla', 80, 6));
      expect(sessionRecord([squat], {}), isNull);
      // El calentamiento no cuenta
      final warmup = ActiveExercise(exercise: Exercise(id: 'e1', name: 'Sentadilla'))..sets.add(ActiveSet(reps: 8, weight: 90, type: 'WARMUP'));
      expect(sessionRecord([warmup], last), isNull);
    });
  });
}
