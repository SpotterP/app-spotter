// Este archivo usa widgets de material.dart, que Flutter 3.50 marca como obsoleto (el mismo aviso que
// tiene el resto de la app). Se silencia aquí para que este test no sume incidencias nuevas.
// ignore_for_file: deprecated_member_use

import 'package:app_spotter/models/body_muscles.dart';
import 'package:app_spotter/widgets/body_figure.dart';
import 'package:app_spotter/models/workout.dart';
import 'package:app_spotter/providers/auth_provider.dart';
import 'package:app_spotter/screens/training_session_screen.dart';
import 'package:app_spotter/widgets/exercise_media.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

// Ver cómo se hace un ejercicio mientras se entrena (issue #71): la sentadilla búlgara tiene GIF, el remo no.
void main() {
  Workout rutina() => Workout(
        id: 'w1',
        name: 'Pierna',
        days: [],
        exercises: [
          WorkoutExercise(
            exercise: Exercise(id: 'e1', name: 'Sentadilla búlgara', category: 'LEGS', mediaUrl: 'http://files/exercise-media/bulgara.gif', mediaType: 'GIF'),
            sets: 4,
            reps: 10,
          ),
          WorkoutExercise(exercise: Exercise(id: 'e2', name: 'Remo con barra', category: 'BACK'), sets: 3, reps: 8),
        ],
      );

  Future<void> open(WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(800, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.runAsync(() => Future.wait([BodyAssets.load(BodyView.front), BodyAssets.load(BodyView.back)]));

    await tester.pumpWidget(
      ChangeNotifierProvider(
        create: (_) => AuthProvider(),
        child: MaterialApp(home: TrainingSessionScreen(workout: rutina())),
      ),
    );
    await tester.pumpAndSettle();
  }

  Finder card(String name) => find.ancestor(of: find.text(name), matching: find.byType(Card)).first;

  Finder infoButton(String name) => find.descendant(of: card(name), matching: find.byTooltip('Ver cómo se hace'));

  testWidgets('la lista del entrenamiento no carga ninguna imagen', (tester) async {
    await open(tester);

    expect(find.byType(Image), findsNothing);
  });

  testWidgets('al abrir la sentadilla búlgara se ve su GIF y lo que toca hacer', (tester) async {
    await open(tester);

    await tester.tap(infoButton('Sentadilla búlgara'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    expect(find.byType(ExerciseMedia), findsOneWidget);
    expect(find.byType(Image), findsOneWidget);
    expect(find.text('Te toca: 4 series de 10'), findsOneWidget);
  });

  testWidgets('un ejercicio sin imagen enseña el hueco con su nombre y ningún error', (tester) async {
    await open(tester);

    await tester.tap(infoButton('Remo con barra'));
    await tester.pumpAndSettle();

    expect(find.byType(ExerciseMedia), findsOneWidget);
    expect(find.byType(Image), findsNothing);
    expect(find.byIcon(Icons.broken_image), findsNothing);
    expect(find.text('Te toca: 3 series de 8'), findsOneWidget);
  });

  testWidgets('al volver a la lista las series apuntadas siguen ahí', (tester) async {
    await open(tester);

    await tester.enterText(find.descendant(of: card('Sentadilla búlgara'), matching: find.widgetWithText(TextField, 'Peso (kg)')), '60');
    await tester.tap(find.descendant(of: card('Sentadilla búlgara'), matching: find.byTooltip('Añadir serie')));
    await tester.pump();

    await tester.tap(infoButton('Sentadilla búlgara'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byType(ExerciseMedia), findsOneWidget);

    // Se cierra la ficha tocando fuera
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();

    expect(find.byType(ExerciseMedia), findsNothing);
    expect(find.byType(TrainingSessionScreen), findsOneWidget);
    expect(
      find.descendant(
        of: card('Sentadilla búlgara'),
        matching: find.byWidgetPredicate((w) => w is RichText && w.text.toPlainText() == 'Previsto: 4 series de 10 · llevas 1 de 4'),
      ),
      findsOneWidget,
    );
  });
}
