// Este archivo usa widgets de material.dart, que Flutter 3.50 marca como obsoleto (el mismo aviso que
// tiene el resto de la app). Se silencia aquí para que este test no sume incidencias nuevas.
// ignore_for_file: deprecated_member_use

import 'package:app_spotter/models/progress.dart';
import 'package:app_spotter/models/training.dart';
import 'package:app_spotter/models/workout.dart';
import 'package:app_spotter/providers/auth_provider.dart';
import 'package:app_spotter/screens/training_session_screen.dart';
import 'package:app_spotter/widgets/current_exercise_card.dart';
import 'package:app_spotter/widgets/record_banner.dart';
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
    tester.view.physicalSize = const Size(390, 3000);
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

  Finder card(String name) => find.ancestor(of: find.text(name), matching: find.byType(Card)).first;
  Finder rich(String text) => find.byWidgetPredicate((w) => w is RichText && w.text.toPlainText() == text);

  group('cabecera', () {
    testWidgets('arriba están el tiempo, Finalizar y las series hechas de total con su barra', (tester) async {
      await open(tester);

      expect(find.text('Pierna'), findsOneWidget);
      expect(find.textContaining('en curso'), findsOneWidget);
      expect(find.text('Finalizar'), findsOneWidget);
      expect(rich('0 de 9 series'), findsOneWidget);
      expect(tester.widget<LinearProgressIndicator>(find.byType(LinearProgressIndicator)).value, 0);
      expect(rich('Ahora: Sentadilla · quedan 2 ejercicios'), findsOneWidget);
    });

    testWidgets('al hacer una serie la cabecera pasa a 1 de 9 y la barra avanza', (tester) async {
      await open(tester);

      await tickSet(tester, weight: '60', within: card('Sentadilla'));

      expect(rich('1 de 9 series'), findsOneWidget);
      expect(tester.widget<LinearProgressIndicator>(find.byType(LinearProgressIndicator)).value, closeTo(1 / 9, 0.001));
    });
  });

  group('ejercicio que toca', () {
    testWidgets('el que toca sale destacado con su previsto y Ver cómo se hace', (tester) async {
      await open(tester);

      final current = card('Sentadilla');
      expect(find.descendant(of: current, matching: find.text('Toca ahora')), findsOneWidget);
      expect(find.descendant(of: current, matching: find.text('Te toca: 2 series de 8')), findsOneWidget);
      expect(find.descendant(of: current, matching: find.text('Ver cómo se hace')), findsOneWidget);
      expect(find.descendant(of: current, matching: find.text('SERIE')), findsOneWidget);
      expect(find.text('Toca ahora'), findsOneWidget);
    });

    testWidgets('los pendientes salen en lista, plegados y sin tabla', (tester) async {
      await open(tester);

      expect(find.text('4 series de 12 · pendiente'), findsOneWidget);
      expect(find.text('3 series de 12 · pendiente'), findsOneWidget);
      expect(find.text('SERIE'), findsOneWidget);

      // Al tocar uno se despliega su tabla
      await tester.tap(find.text('Prensa'));
      await tester.pumpAndSettle();
      expect(find.text('SERIE'), findsNWidgets(2));
    });

    testWidgets('al acabar el ejercicio se pliega con su resumen y toca el siguiente', (tester) async {
      await open(tester);

      await tickSet(tester, weight: '60', within: card('Sentadilla'));
      await tickSet(tester, weight: '80', within: card('Sentadilla'));

      expect(find.text('2 de 2 series · mejor 80 kg × 8'), findsOneWidget);
      expect(find.descendant(of: card('Prensa'), matching: find.text('Toca ahora')), findsOneWidget);
      expect(find.descendant(of: card('Prensa'), matching: find.text('Te toca: 4 series de 12')), findsOneWidget);
      expect(find.text('SERIE'), findsOneWidget);
    });

    testWidgets('al final de la pantalla están Músculos de hoy y Descartar entrenamiento', (tester) async {
      await open(tester);

      expect(find.text('Descartar entrenamiento'), findsOneWidget);
      expect(find.text('Músculos de hoy'), findsOneWidget);
      expect(tester.getTopLeft(find.text('Músculos de hoy')).dy, lessThan(tester.getTopLeft(find.text('Descartar entrenamiento')).dy));
    });
  });

  group('superseries', () {
    testWidgets('dos ejercicios de la misma superserie van juntos en una tarjeta de grupo con una sola marca', (tester) async {
      SharedPreferences.setMockInitialValues({});
      FlutterSecureStorage.setMockInitialValues({});
      tester.view.physicalSize = const Size(390, 3000);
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

      final group = find.byType(SupersetGroupCard);
      expect(group, findsOneWidget);
      expect(find.descendant(of: group, matching: find.text('Press banca')), findsOneWidget);
      expect(find.descendant(of: group, matching: find.text('Remo con barra')), findsOneWidget);
      expect(find.descendant(of: group, matching: find.text('Curl')), findsNothing);
      expect(find.text('Superserie 1'), findsOneWidget);
      expect(find.descendant(of: group, matching: find.text('Toca ahora')), findsOneWidget);
    });
  });

  group('aviso de récord', () {
    testWidgets('sin superar lo de la última vez no hay aviso', (tester) async {
      await open(tester, sessions: history());

      await tickSet(tester, weight: '70', within: card('Sentadilla'));

      expect(find.textContaining('Nuevo récord'), findsNothing);
    });

    testWidgets('al superar el mejor peso de la última vez sale Nuevo récord y se puede cerrar', (tester) async {
      await open(tester, sessions: history());

      await tickSet(tester, weight: '80', within: card('Sentadilla'));

      expect(find.text('Nuevo récord · Sentadilla 80 kg × 8'), findsOneWidget);

      await tester.tap(find.byTooltip('Cerrar aviso'));
      await tester.pump();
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
