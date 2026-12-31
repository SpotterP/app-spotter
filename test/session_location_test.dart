// ignore_for_file: deprecated_member_use

import 'package:app_spotter/models/pending_session.dart';
import 'package:app_spotter/models/progress.dart';
import 'package:app_spotter/models/training.dart';
import 'package:app_spotter/models/workout.dart';
import 'package:app_spotter/providers/auth_provider.dart';
import 'package:app_spotter/screens/session_detail_screen.dart';
import 'package:app_spotter/screens/session_summary_screen.dart';
import 'package:app_spotter/services/workout_service.dart';
import 'package:app_spotter/widgets/session_tile.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

// Tests de la tarjeta #322: indicar dónde se ha entrenado (sin limitarse a gimnasios)
// y mostrar el lugar al abrir el entrenamiento.
void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  List<ActiveExercise> sampleExercises() {
    final ex = ActiveExercise(exercise: Exercise(id: 'e1', name: 'Dominadas', category: 'BACK'));
    ex.sets.add(ActiveSet(reps: 10, weight: 0));
    return [ex];
  }

  testWidgets('permite elegir un lugar que no es gimnasio y también escribir uno libre en Resumen', (tester) async {
    SessionSummary? result;

    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: FilledButton(
                onPressed: () async {
                  result = await showSessionSummary(
                    context,
                    startedAt: DateTime(2026, 12, 31, 10, 0),
                    exercises: sampleExercises(),
                  );
                },
                child: const Text('Abrir'),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Abrir'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ver el resumen'));
    await tester.pumpAndSettle();

    // Desplaza hasta la sección del lugar (debajo de Nota) y comprueba opciones que no se limitan a gimnasios
    await tester.scrollUntilVisible(
      find.text('Parque de calistenia'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Parque de calistenia'), findsOneWidget);
    expect(find.text('Calle / aire libre'), findsOneWidget);
    expect(find.text('Ruta de running'), findsOneWidget);

    await tester.tap(find.text('Parque de calistenia'));
    await tester.pump();

    // También puede concretar el lugar libremente en el campo de texto
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('session-location-input')),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.enterText(find.byKey(const ValueKey('session-location-input')), 'Parque de calistenia del Retiro');
    await tester.pump();

    await tester.tap(find.text('Guardar entreno'));
    await tester.pumpAndSettle();

    expect(result?.location, 'Parque de calistenia del Retiro');
  });

  test('WorkoutService.saveSession envía location en el body y omite cuando está vacío', () async {
    final bodies = <Map<String, dynamic>>[];
    final auth = AuthProvider(httpRequest: (path, {method = 'GET', body, token}) async {
      if (path == '/users/me/sessions' && method == 'POST') {
        bodies.add(Map<String, dynamic>.from(body as Map));
        return {'session': {'_id': 's1', 'exercises': []}, 'newAchievements': []};
      }
      return {};
    });
    auth.token = 't';

    await WorkoutService.saveSession(
      auth,
      startedAt: DateTime(2026, 12, 31, 10, 0),
      finishedAt: DateTime(2026, 12, 31, 10, 45),
      exercises: sampleExercises(),
      location: '  Ruta del río  ',
    );
    expect(bodies.last['location'], 'Ruta del río');

    await WorkoutService.saveSession(
      auth,
      startedAt: DateTime(2026, 12, 31, 11, 0),
      finishedAt: DateTime(2026, 12, 31, 11, 45),
      exercises: sampleExercises(),
      location: '   ',
    );
    expect(bodies.last.containsKey('location'), isFalse);
  });

  test('TrainingSession.fromJson y PendingSession conservan el lugar del entrenamiento', () {
    final session = TrainingSession.fromJson({
      '_id': 's1',
      'startedAt': '2026-12-31T10:00:00.000Z',
      'finishedAt': '2026-12-31T10:45:00.000Z',
      'location': 'Barras del paseo marítimo',
      'exercises': [],
    });
    expect(session.location, 'Barras del paseo marítimo');
    expect(session.withShared(true).location, 'Barras del paseo marítimo');

    final pending = PendingSession(
      userId: 'u1',
      workoutId: null,
      workoutName: null,
      startedAt: DateTime(2026, 12, 31, 10, 0),
      finishedAt: DateTime(2026, 12, 31, 10, 45),
      exercises: sampleExercises(),
      location: 'Parque de calistenia',
    );
    final restored = PendingSession.fromJson(pending.toJson());
    expect(restored?.location, 'Parque de calistenia');
  });

  testWidgets('SessionDetailScreen y SessionTile muestran dónde se entrenó', (tester) async {
    final session = TrainingSession(
      id: 's1',
      workoutId: null,
      startedAt: DateTime(2026, 12, 31, 10, 0),
      finishedAt: DateTime(2026, 12, 31, 10, 45),
      location: 'Parque de calistenia',
      exercises: [],
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SessionTile(session: session, workoutNames: const {}, allSessions: [session]),
        ),
      ),
    );
    expect(find.textContaining('Parque de calistenia'), findsOneWidget);

    await tester.pumpWidget(
      MaterialApp(
        home: SessionDetailScreen(session: session, routineName: 'Entrenamiento libre'),
      ),
    );
    await tester.pump();
    expect(find.text('Parque de calistenia'), findsOneWidget);
    expect(find.byIcon(Icons.place_outlined), findsOneWidget);
  });
}
