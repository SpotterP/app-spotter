// Este archivo usa widgets de material.dart, que Flutter 3.50 marca como obsoleto (el mismo aviso que
// tiene el resto de la app). Se silencia aquí para que este test no sume incidencias nuevas.
// ignore_for_file: deprecated_member_use

import 'package:app_spotter/models/progress.dart';
import 'package:app_spotter/models/workout.dart';
import 'package:app_spotter/providers/auth_provider.dart';
import 'package:app_spotter/screens/session_detail_screen.dart';
import 'package:app_spotter/screens/training_session_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'set_helpers.dart';
import 'session_detail_rows.dart';

// Los récords personales: el modelo, la insignia en el detalle del entrenamiento y el aviso al terminar.
// El servidor dice qué series son récord con `isRecord`; la app no calcula nada.
void main() {
  // En los tests no hay plugin de avisos: se simula uno disponible
  useAvailableRestAlert();

  Map<String, dynamic> sessionJson(List<bool?> records) => {
        '_id': 's1',
        'startedAt': '2026-11-20T18:00:00.000Z',
        'exercises': [
          {
            'exercise': {'_id': 'e1', 'name': 'Press banca'},
            'sets': [
              for (var i = 0; i < records.length; i++) {'reps': 5, 'weight': 80 + i, if (records[i] != null) 'isRecord': records[i]},
            ],
          },
        ],
      };

  test('una serie lee isRecord de la API, y si no lo trae (entrenamiento antiguo) es false', () {
    final session = TrainingSession.fromJson(sessionJson([true, false, null]));
    final sets = session.exercises.first.sets;

    expect(sets.map((s) => s.isRecord), [true, false, false]);
  });

  group('detalle', () {
    Widget detail(TrainingSession session) => MaterialApp(home: SessionDetailScreen(session: session, routineName: 'Pierna'));

    testWidgets('la serie récord lleva la insignia y las demás no', (tester) async {
      await tester.pumpWidget(detail(TrainingSession.fromJson(sessionJson([false, true, false]))));

      await openExerciseRows(tester);
      expect(find.text('Récord'), findsOneWidget);
      expect(find.byIcon(Icons.emoji_events), findsOneWidget);
    });

    testWidgets('sin récords no sale ninguna insignia', (tester) async {
      await tester.pumpWidget(detail(TrainingSession.fromJson(sessionJson([false, false]))));

      expect(find.text('Récord'), findsNothing);
      expect(find.byIcon(Icons.emoji_events), findsNothing);
    });

    testWidgets('un entrenamiento antiguo, sin isRecord, no da errores ni insignias', (tester) async {
      await tester.pumpWidget(detail(TrainingSession.fromJson(sessionJson([null, null]))));

      expect(find.text('Récord'), findsNothing);
      expect(tester.takeException(), isNull);
    });
  });

  group('al terminar el entrenamiento', () {
    setUp(() {
      SharedPreferences.setMockInitialValues({});
      FlutterSecureStorage.setMockInitialValues({});
    });

    // Abre una rutina, apunta una serie de 60 kg y la guarda. `isRecord` es lo que contesta el servidor
    Future<void> finish(WidgetTester tester, {required bool isRecord}) async {
      tester.view.physicalSize = const Size(800, 3000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      final auth = AuthProvider(
        httpRequest: (path, {method = 'GET', body, token}) async {
          if (method == 'POST') {
            return {
              'session': {
                'exercises': [
                  {
                    'exercise': 'e1',
                    'sets': [
                      {'reps': 10, 'weight': 60, 'isRecord': isRecord},
                    ],
                  },
                ],
              },
            };
          }
          return {'sessions': <dynamic>[]};
        },
      );
      auth.token = 'token';
      auth.refreshToken = 'refresh';

      final workout = Workout(
        id: 'w1',
        name: 'Pierna',
        days: [],
        exercises: [WorkoutExercise(exercise: Exercise(id: 'e1', name: 'Sentadilla'), sets: 3, reps: 10)],
      );

      await tester.pumpWidget(
        ChangeNotifierProvider<AuthProvider>.value(
          value: auth,
          child: MaterialApp(home: TrainingSessionScreen(workout: workout)),
        ),
      );
      await tester.pumpAndSettle();

      await tickSet(tester, weight: '60');

      await finishSession(tester);
      await tester.tap(find.text('Guardar entreno'));
      await tester.pumpAndSettle();
      // Al venir de una rutina se pregunta qué hacer con ella: estos tests la mantienen
      await tester.tap(find.text('Mantener la rutina original'));
      await tester.pumpAndSettle();
    }

    testWidgets('si bate un récord, la tarjeta sale dentro de la pantalla de marcas, no en un diálogo', (tester) async {
      await finish(tester, isRecord: true);

      expect(find.text('Récord en Sentadilla'), findsOneWidget);
      expect(find.text('60 kg × 10'), findsOneWidget);
      expect(find.byType(AlertDialog), findsNothing);
      expect(find.text('¡Nuevo récord!'), findsNothing);

      await tester.tap(find.text('Genial'));
      await tester.pumpAndSettle();

      expect(find.text('Récord en Sentadilla'), findsNothing);
    });

    testWidgets('si no bate ningún récord, no sale ninguna tarjeta de récord', (tester) async {
      await finish(tester, isRecord: false);

      // El entreno guardado sí abre su pantalla, pero para la foto, sin récord que enseñar (#376)
      expect(find.text('Entreno guardado'), findsOneWidget);
      expect(find.text('Récord en Sentadilla'), findsNothing);
      expect(find.byType(AlertDialog), findsNothing);
    });
  });
}
