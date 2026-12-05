// Este archivo usa widgets de material.dart, que Flutter 3.50 marca como obsoleto (el mismo aviso que
// tiene el resto de la app). Se silencia aquí para que este test no sume incidencias nuevas.
// ignore_for_file: deprecated_member_use

import 'package:app_spotter/models/progress.dart';
import 'package:app_spotter/models/soreness.dart';
import 'package:app_spotter/models/workout.dart';
import 'package:app_spotter/providers/auth_provider.dart';
import 'package:app_spotter/screens/session_detail_screen.dart';
import 'package:app_spotter/screens/training_session_screen.dart';
import 'package:app_spotter/services/http_client.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

// Las molestias musculares: el modelo, el resumen al finalizar y el detalle del entreno
void main() {
  group('modelo', () {
    final json = {'_id': 's1', 'startedAt': '2026-11-20T18:00:00.000Z', 'exercises': <dynamic>[]};

    test('lee las molestias de la API', () {
      final session = TrainingSession.fromJson({
        ...json,
        'soreness': [
          {'category': 'CHEST', 'level': 4},
          {'category': 'SHOULDERS', 'level': 2},
        ],
      });

      expect(session.soreness.map((s) => [s.category, s.level]).toList(), [
        ['CHEST', 4],
        ['SHOULDERS', 2],
      ]);
    });

    test('un entrenamiento antiguo no trae el campo: sin molestias y sin errores', () {
      expect(TrainingSession.fromJson(json).soreness, isEmpty);
      expect(TrainingSession.fromJson({...json, 'soreness': null}).soreness, isEmpty);
    });

    test('salta el nivel 0 y lo que no se entiende', () {
      final session = TrainingSession.fromJson({
        ...json,
        'soreness': [
          {'category': 'BACK', 'level': 0},
          {'category': 'CHEST'},
          'pecho',
          {'category': 'ARMS', 'level': 3},
        ],
      });

      expect(session.soreness.map((s) => s.category).toList(), ['ARMS']);
    });

    test('ordena de la más fuerte a la más suave, y con el mismo nivel por el orden de los grupos', () {
      final sorted = sortedSoreness([
        Soreness(category: 'SHOULDERS', level: 2),
        Soreness(category: 'ARMS', level: 3),
        Soreness(category: 'BACK', level: 3),
        Soreness(category: 'CHEST', level: 4),
      ]);

      expect(sorted.map((s) => s.category).toList(), ['CHEST', 'BACK', 'ARMS', 'SHOULDERS']);
    });
  });

  group('detalle', () {
    Widget detail(TrainingSession session) => MaterialApp(home: SessionDetailScreen(session: session, routineName: 'Pecho'));

    TrainingSession session(List<Soreness> soreness) =>
        TrainingSession(id: 's1', workoutId: null, startedAt: DateTime(2026, 11, 20), exercises: [], soreness: soreness);

    testWidgets('enseña las molestias, la más fuerte primero, y no los grupos sin molestia', (tester) async {
      await tester.pumpWidget(detail(session([Soreness(category: 'SHOULDERS', level: 2), Soreness(category: 'CHEST', level: 4)])));

      expect(find.text('Molestias'), findsOneWidget);
      expect(find.text('Pecho 4 de 5'), findsOneWidget);
      expect(find.text('Hombros 2 de 5'), findsOneWidget);
      expect(find.textContaining('Espalda'), findsNothing);
      expect(tester.getTopLeft(find.text('Pecho 4 de 5')).dy, lessThan(tester.getTopLeft(find.text('Hombros 2 de 5')).dy));
    });

    testWidgets('un entrenamiento sin molestias no enseña la sección', (tester) async {
      await tester.pumpWidget(detail(session([])));

      expect(find.text('Molestias'), findsNothing);
      expect(tester.takeException(), isNull);
    });
  });

  group('resumen al finalizar', () {
    late List<Map<String, dynamic>> saved;
    late bool failNext;

    setUp(() {
      SharedPreferences.setMockInitialValues({});
      FlutterSecureStorage.setMockInitialValues({});
      saved = [];
      failNext = false;
    });

    Future<void> openAndDoOneSet(WidgetTester tester) async {
      tester.view.physicalSize = const Size(800, 3000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      final auth = AuthProvider(
        httpRequest: (path, {method = 'GET', body, token}) async {
          if (method == 'POST') {
            saved.add(body!);
            if (failNext) throw ApiException('level debe ser menor o igual a 5', 422);
          }
          return {'sessions': <dynamic>[]};
        },
      );
      auth.token = 'token';
      auth.refreshToken = 'refresh';

      final workout = Workout(
        id: 'w1',
        name: 'Pecho',
        days: [],
        exercises: [WorkoutExercise(exercise: Exercise(id: 'e1', name: 'Press de banca'), sets: 3, reps: 10)],
      );

      await tester.pumpWidget(
        ChangeNotifierProvider<AuthProvider>.value(value: auth, child: MaterialApp(home: TrainingSessionScreen(workout: workout))),
      );
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField).last, '60');
      await tester.tap(find.byTooltip('Añadir serie'));
      await tester.pump();

      await tester.tap(find.text('Finalizar'));
      await tester.pumpAndSettle();
    }

    // Elige un nivel en el selector de un grupo
    Future<void> marcar(WidgetTester tester, String category, String nivel) async {
      await tester.tap(find.byKey(ValueKey('soreness-$category')));
      await tester.pumpAndSettle();
      await tester.tap(find.text(nivel).last);
      await tester.pumpAndSettle();
    }

    testWidgets('Marta marca Pecho con un 4 y se guarda solo el pecho', (tester) async {
      await openAndDoOneSet(tester);

      expect(find.text('¿Qué músculos te duelen?'), findsOneWidget);
      await marcar(tester, 'CHEST', '4');
      await tester.tap(find.text('Guardar'));
      await tester.pumpAndSettle();

      expect(saved.length, 1);
      expect(saved.first['soreness'], [
        {'category': 'CHEST', 'level': 4},
      ]);
    });

    testWidgets('si no marca nada, se guarda como antes: sin molestias en la petición', (tester) async {
      await openAndDoOneSet(tester);

      await tester.tap(find.text('Guardar'));
      await tester.pumpAndSettle();

      expect(saved.length, 1);
      expect(saved.first.containsKey('soreness'), isFalse);
    });

    testWidgets('si marca un nivel y lo vuelve a poner en Ninguna, no se manda', (tester) async {
      await openAndDoOneSet(tester);

      await marcar(tester, 'BACK', '3');
      await marcar(tester, 'BACK', 'Ninguna');
      await tester.tap(find.text('Guardar'));
      await tester.pumpAndSettle();

      expect(saved.first.containsKey('soreness'), isFalse);
    });

    testWidgets('si la API rechaza el entreno, sale el mensaje y no se pierde lo apuntado', (tester) async {
      failNext = true;
      await openAndDoOneSet(tester);

      await marcar(tester, 'CHEST', '4');
      await tester.tap(find.text('Guardar'));
      await tester.pumpAndSettle();

      expect(find.text('level debe ser menor o igual a 5'), findsOneWidget);
      // Sigue en la pantalla del entreno, con su serie apuntada
      expect(find.text('Finalizar'), findsOneWidget);
    });
  });
}
