// Este archivo usa widgets de material.dart, que Flutter 3.50 marca como obsoleto (el mismo aviso que
// tiene el resto de la app). Se silencia aquí para que este test no sume incidencias nuevas.
// ignore_for_file: deprecated_member_use

import 'package:app_spotter/models/body_muscles.dart';
import 'package:app_spotter/models/workout.dart';
import 'package:app_spotter/providers/auth_provider.dart';
import 'package:app_spotter/screens/training_session_screen.dart';
import 'package:app_spotter/widgets/body_figure.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

// El entrenamiento en curso: qué toca, lo hecho, lo que queda y la figura que se va coloreando
// (los escenarios de la tarjeta #68)
void main() {
  // La rutina Pierna: sentadilla 4×10, peso muerto 3×8 y zancadas 3×12
  Workout pierna() => Workout(
        id: 'w1',
        name: 'Pierna',
        days: [],
        exercises: [
          WorkoutExercise(exercise: Exercise(id: 'e1', name: 'Sentadilla', category: 'LEGS'), sets: 4, reps: 10),
          WorkoutExercise(exercise: Exercise(id: 'e2', name: 'Peso muerto', category: 'BACK'), sets: 3, reps: 8),
          WorkoutExercise(exercise: Exercise(id: 'e3', name: 'Zancadas', category: 'LEGS'), sets: 3, reps: 12),
        ],
      );

  Future<void> open(WidgetTester tester, Workout? workout, {Size size = const Size(800, 3000)}) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    // Los SVG se leen del disco de verdad, fuera del reloj falso del test
    await tester.runAsync(() => Future.wait([BodyAssets.load(BodyView.front), BodyAssets.load(BodyView.back)]));

    await tester.pumpWidget(
      ChangeNotifierProvider(
        create: (_) => AuthProvider(),
        child: MaterialApp(home: TrainingSessionScreen(workout: workout)),
      ),
    );
    await tester.pumpAndSettle();
  }

  // La tarjeta de un ejercicio
  Finder card(String name) => find.ancestor(of: find.text(name), matching: find.byType(Card)).first;

  // Apunta n series en un ejercicio
  Future<void> addSets(WidgetTester tester, String name, int n) async {
    for (var i = 0; i < n; i++) {
      await tester.enterText(find.descendant(of: card(name), matching: find.widgetWithText(TextField, 'Peso (kg)')), '60');
      await tester.tap(find.descendant(of: card(name), matching: find.byTooltip('Añadir serie')));
      await tester.pump();
    }
  }

  // Lo que dice la etiqueta de estado de un ejercicio
  bool marked(String name, String status) => find.descendant(of: card(name), matching: find.text(status)).evaluate().isNotEmpty;

  // El texto con formato del resumen ("Toca ahora: Sentadilla")
  Finder rich(String text) => find.byWidgetPredicate((w) => w is RichText && w.text.toPlainText() == text);

  Map<String, int> figureLevels(WidgetTester tester) => tester.widget<BodyFigure>(find.byType(BodyFigure)).levels;

  testWidgets('al empezar se ven los tres ejercicios en orden y la sentadilla es la que toca', (tester) async {
    await open(tester, pierna());

    final squat = tester.getTopLeft(find.text('Sentadilla').last).dy;
    final deadlift = tester.getTopLeft(find.text('Peso muerto')).dy;
    final lunges = tester.getTopLeft(find.text('Zancadas')).dy;
    expect(squat, lessThan(deadlift));
    expect(deadlift, lessThan(lunges));

    expect(rich('Toca ahora: Sentadilla'), findsOneWidget);
    expect(marked('Sentadilla', 'Toca ahora'), isTrue);
    expect(marked('Peso muerto', 'Toca ahora'), isFalse);
    expect(find.text('Te quedan 3 ejercicios'), findsOneWidget);
  });

  testWidgets('con dos series apuntadas: 2 de 4 en la sentadilla y 2 de 10 en total', (tester) async {
    await open(tester, pierna());

    await addSets(tester, 'Sentadilla', 2);

    expect(find.descendant(of: card('Sentadilla'), matching: rich('Previsto: 4 series de 10 · llevas 2 de 4')), findsOneWidget);
    expect(rich('2 de 10 series'), findsOneWidget);
    expect(marked('Sentadilla', 'Toca ahora'), isTrue);
  });

  testWidgets('al guardar la última serie la sentadilla queda hecha y toca el peso muerto', (tester) async {
    await open(tester, pierna());

    await addSets(tester, 'Sentadilla', 4);

    expect(marked('Sentadilla', 'Hecho'), isTrue);
    expect(marked('Sentadilla', 'Toca ahora'), isFalse);
    expect(marked('Peso muerto', 'Toca ahora'), isTrue);
    expect(rich('Toca ahora: Peso muerto'), findsOneWidget);
    expect(find.text('1 de 3 ejercicios'), findsOneWidget);
  });

  testWidgets('con una serie de sentadilla la pierna sale en color y el resto en gris', (tester) async {
    await open(tester, pierna());

    await addSets(tester, 'Sentadilla', 1);

    final levels = figureLevels(tester);
    for (final muscle in bodyMuscles.values) {
      expect(levels[muscle.id], muscle.category == 'LEGS' ? 1 : 0, reason: muscle.id);
    }
    expect(find.text('Pierna · 1 serie'), findsOneWidget);
  });

  testWidgets('la pierna sube de tono con las series: 3 series es el segundo tono', (tester) async {
    await open(tester, pierna());

    await addSets(tester, 'Sentadilla', 3);

    expect(figureLevels(tester)['QUADS'], 2);
  });

  testWidgets('al quitar una serie se descuenta del resumen y de la figura', (tester) async {
    await open(tester, pierna());
    await addSets(tester, 'Sentadilla', 1);

    await tester.tap(find.byTooltip('Quitar serie'));
    await tester.pump();

    expect(rich('0 de 10 series'), findsOneWidget);
    expect(figureLevels(tester)['QUADS'], 0);
  });

  testWidgets('sin ninguna serie toda la figura está en gris', (tester) async {
    await open(tester, pierna());

    expect(figureLevels(tester).values.every((level) => level == 0), isTrue);
    expect(find.text('Apunta tu primera serie y verás aquí los músculos que trabajas.'), findsOneWidget);
  });

  testWidgets('un entrenamiento vacío dice que está vacío y no tiene figura', (tester) async {
    await open(tester, null);

    expect(find.text('Entrenamiento vacío. Añade el primer ejercicio.'), findsOneWidget);
    expect(find.byType(BodyFigure), findsNothing);
  });

  testWidgets('con la sentadilla y el peso muerto hechos, las zancadas son lo único pendiente', (tester) async {
    await open(tester, pierna());

    await addSets(tester, 'Sentadilla', 4);
    await addSets(tester, 'Peso muerto', 3);

    expect(marked('Sentadilla', 'Pendiente'), isFalse);
    expect(marked('Peso muerto', 'Pendiente'), isFalse);
    expect(marked('Zancadas', 'Pendiente'), isTrue);
    expect(find.text('Pendiente'), findsOneWidget);
    expect(find.text('Te queda 1 ejercicio'), findsOneWidget);
  });

  testWidgets('con todo hecho se avisa de que se puede finalizar', (tester) async {
    await open(tester, pierna());

    await addSets(tester, 'Sentadilla', 4);
    await addSets(tester, 'Peso muerto', 3);
    await addSets(tester, 'Zancadas', 3);

    expect(find.text('¡Todo hecho! Pulsa Finalizar para guardarlo.'), findsOneWidget);
    expect(find.text('Pendiente'), findsNothing);
    // Pierna: 7 series (tercer tono); espalda: 3 (segundo tono)
    expect(figureLevels(tester)['QUADS'], 3);
    expect(figureLevels(tester)['LATS'], 2);
  });

  testWidgets('en un móvil de 360 px todo cabe sin desbordarse', (tester) async {
    await open(tester, pierna(), size: const Size(360, 2600));
    await addSets(tester, 'Sentadilla', 2);

    expect(tester.takeException(), isNull);
    final figures = find.byWidgetPredicate((w) => w is CustomPaint && w.painter.runtimeType.toString() == '_BodyPainter');
    expect(figures, findsNWidgets(2));
    expect(tester.getRect(figures.at(1)).right, lessThanOrEqualTo(360));
  });
}
