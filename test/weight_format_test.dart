// Este archivo usa widgets de material.dart, que Flutter 3.50 marca como obsoleto (el mismo aviso que
// tiene el resto de la app). Se silencia aquí para que este test no sume incidencias nuevas.
// ignore_for_file: deprecated_member_use

import 'package:app_spotter/models/progress.dart';
import 'package:app_spotter/models/workout.dart';
import 'package:app_spotter/providers/auth_provider.dart';
import 'package:app_spotter/screens/session_detail_screen.dart';
import 'package:app_spotter/screens/training_session_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'set_helpers.dart';
import 'session_detail_rows.dart';

// Los pesos se tienen que leer igual en las dos pantallas donde salen: al apuntar una serie durante
// el entrenamiento y en el detalle de un entrenamiento ya guardado. Un peso entero se ve "60 kg",
// nunca "60.0 kg". En el detalle los decimales van con coma ("12,5 kg").
void main() {
  // En los tests no hay plugin de avisos: se simula uno disponible
  useAvailableRestAlert();

  // El detalle de un entrenamiento con tres series: 60.0 (un entero que llega como decimal), 12.5 y 0
  Widget detail() {
    final session = TrainingSession(
      id: 's1',
      workoutId: null,
      startedAt: DateTime(2026, 3, 5, 10),
      exercises: [
        SessionExercise(name: 'Sentadilla', sets: [
          SessionSet(reps: 10, weight: 60.0),
          SessionSet(reps: 8, weight: 12.5),
          SessionSet(reps: 5, weight: 0),
        ]),
      ],
    );

    return MaterialApp(home: SessionDetailScreen(session: session, routineName: 'Pierna'));
  }

  testWidgets('el detalle de un entrenamiento enseña el peso sin ".0" cuando es entero', (tester) async {
    await tester.pumpWidget(detail());
    await openExerciseRows(tester);

    expect(find.text('60 kg × 10', findRichText: true), findsOneWidget);
    expect(find.text('12,5 kg × 8', findRichText: true), findsOneWidget);
    expect(find.text('0 kg × 5', findRichText: true), findsOneWidget);
    expect(find.textContaining('60.0', findRichText: true), findsNothing);
  });

  testWidgets('al apuntar una serie en el entrenamiento el peso se ve igual que en el detalle', (tester) async {
    final workout = Workout(
      id: 'w1',
      name: 'Pierna',
      days: [],
      exercises: [WorkoutExercise(exercise: Exercise(id: 'e1', name: 'Sentadilla'), sets: 4, reps: 10)],
    );

    // Una pantalla de móvil alta: el entrenamiento enseña arriba cómo va y abajo la figura, y en 800×600
    // el formulario del ejercicio quedaría tapado por el temporizador
    tester.view.physicalSize = const Size(800, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      ChangeNotifierProvider(
        create: (_) => AuthProvider(),
        child: MaterialApp(home: TrainingSessionScreen(workout: workout)),
      ),
    );

    // Los mismos tres pesos que en el detalle: "60.0", "12,5" (con coma) y "0"
    for (final weight in ['60.0', '12,5', '0']) {
      await tickSet(tester, weight: weight);
    }

    // Se prevén 4 series y solo se marcan 3: el ejercicio sigue abierto y su tabla a la vista
    expect(tableRows(tester).take(3), ['60x10', '12.5x10', '0x10']);
  });
}
