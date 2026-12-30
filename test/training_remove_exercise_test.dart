// ignore_for_file: deprecated_member_use

import 'package:app_spotter/models/workout.dart';
import 'package:app_spotter/providers/auth_provider.dart';
import 'package:app_spotter/screens/training_session_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'set_helpers.dart';

// Escenarios de la tarjeta #278: quitar un ejercicio durante un entrenamiento en curso
// sin perder el entreno ni los demás ejercicios, y poder seguir marcando series.
void main() {
  Workout pierna() => Workout(
        id: 'w1',
        name: 'Pierna',
        days: [],
        exercises: [
          WorkoutExercise(exercise: Exercise(id: 'e1', name: 'Sentadilla', category: 'LEGS'), sets: 3, reps: 10),
          WorkoutExercise(exercise: Exercise(id: 'e2', name: 'Peso muerto', category: 'BACK'), sets: 3, reps: 8),
          WorkoutExercise(exercise: Exercise(id: 'e3', name: 'Zancadas', category: 'LEGS'), sets: 2, reps: 12),
        ],
      );

  Future<void> open(WidgetTester tester, Workout workout) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(800, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      ChangeNotifierProvider(
        create: (_) => AuthProvider(),
        child: MaterialApp(home: TrainingSessionScreen(workout: workout)),
      ),
    );
    await tester.pumpAndSettle();
  }

  Finder card(String name) => find.ancestor(of: find.text(name), matching: find.byType(Card)).first;

  testWidgets('quitar un ejercicio pendiente lo elimina y deja el entreno y los demás ejercicios intactos', (tester) async {
    await open(tester, pierna());

    await tickSet(tester, weight: '60', within: card('Sentadilla'));

    // Quita "Peso muerto" (ejercicio pendiente)
    await tester.tap(find.descendant(of: card('Peso muerto'), matching: find.byTooltip('Quitar ejercicio')));
    await tester.pumpAndSettle();

    expect(find.text('Peso muerto'), findsNothing);
    expect(find.text('Sentadilla'), findsWidgets);
    expect(find.text('Zancadas'), findsWidgets);

    // El entreno sigue abierto y la serie ya marcada de Sentadilla sigue ahí
    expect(find.byType(TrainingSessionScreen), findsOneWidget);
    expect(find.descendant(of: card('Sentadilla'), matching: find.byTooltip('Desmarcar serie')), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    await tester.pump();
  });

  testWidgets('quitar el ejercicio activo pasa el turno al siguiente y permite seguir marcando series', (tester) async {
    await open(tester, pierna());

    // Quita "Sentadilla" (el que toca ahora)
    await tester.tap(find.descendant(of: card('Sentadilla'), matching: find.byTooltip('Quitar ejercicio')));
    await tester.pumpAndSettle();

    expect(find.text('Sentadilla'), findsNothing);
    expect(find.descendant(of: card('Peso muerto'), matching: find.text('Toca ahora')), findsOneWidget);

    // Se pueden seguir marcando series en el siguiente ejercicio sin perder el entreno
    await tickSet(tester, weight: '80', within: card('Peso muerto'));
    expect(find.descendant(of: card('Peso muerto'), matching: find.byTooltip('Desmarcar serie')), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    await tester.pump();
  });

  testWidgets('quitar todos los ejercicios deja el entreno abierto y vacío en vez de cancelarlo', (tester) async {
    await open(
      tester,
      Workout(
        id: 'w2',
        name: 'Corto',
        days: [],
        exercises: [
          WorkoutExercise(exercise: Exercise(id: 'e1', name: 'Sentadilla', category: 'LEGS'), sets: 2, reps: 10),
        ],
      ),
    );

    await tester.tap(find.byTooltip('Quitar ejercicio'));
    await tester.pumpAndSettle();

    expect(find.byType(TrainingSessionScreen), findsOneWidget);
    expect(find.text('Entrenamiento vacío. Añade el primer ejercicio.'), findsOneWidget);
    expect(find.text('Añadir ejercicio'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    await tester.pump();
  });
}
