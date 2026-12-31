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

import 'set_helpers.dart';

// El entrenamiento en curso: qué toca, lo hecho, lo que queda y la figura que se va coloreando
// (los escenarios de la tarjeta #68)
void main() {
  // En los tests no hay plugin de avisos: se simula uno disponible
  useAvailableRestAlert();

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

  Future<void> open(WidgetTester tester, Workout? workout, {Size size = const Size(412, 892)}) async {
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

  // Apunta n series en el ejercicio que toca; si al final queda un descanso en marcha, lo salta
  Future<void> addSets(WidgetTester tester, int n) async {
    for (var i = 0; i < n; i++) {
      await tickSet(tester, weight: '60');
    }
    if (find.text('Saltar').evaluate().isNotEmpty) await tapShown(tester, find.text('Saltar'));
  }

  // La lista de todos los ejercicios, con la figura de lo trabajado
  Future<void> openList(WidgetTester tester) => tapShown(tester, find.byTooltip('Todos los ejercicios'));

  Future<void> closeList(WidgetTester tester) async {
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();
  }

  Map<String, int> figureLevels(WidgetTester tester) => tester.widget<BodyFigure>(find.byType(BodyFigure)).levels;

  testWidgets('al empezar se ven los tres ejercicios en orden y la sentadilla es la que toca', (tester) async {
    await open(tester, pierna());

    expect(viewedExercise(tester), 'SENTADILLA');
    await openList(tester);
    final squat = tester.getTopLeft(inSheet('Sentadilla')).dy;
    final deadlift = tester.getTopLeft(inSheet('Peso muerto')).dy;
    final lunges = tester.getTopLeft(inSheet('Zancadas')).dy;
    expect(squat, lessThan(deadlift));
    expect(deadlift, lessThan(lunges));
  });

  testWidgets('con dos series apuntadas: 2 de 4 en la sentadilla', (tester) async {
    await open(tester, pierna());

    await addSets(tester, 2);

    expect(find.bySemanticsLabel('Sentadilla, 2 de 4 series'), findsOneWidget);
    expect(find.text('SERIE 3 DE 4'), findsOneWidget);
    await openList(tester);
    expect(inSheet('2 de 4 series'), findsOneWidget);
  });

  testWidgets('al guardar la última serie la sentadilla queda hecha y toca el peso muerto', (tester) async {
    await open(tester, pierna());

    await addSets(tester, 4);

    expect(viewedExercise(tester), 'PESO MUERTO');
    expect(find.bySemanticsLabel('Sentadilla, 4 de 4 series'), findsOneWidget);
    await openList(tester);
    expect(inSheet('Hecho'), findsOneWidget);
  });

  testWidgets('con una serie de sentadilla la pierna sale en color y el resto en gris', (tester) async {
    await open(tester, pierna());

    await addSets(tester, 1);
    await openList(tester);

    final levels = figureLevels(tester);
    for (final muscle in bodyMuscles.values) {
      expect(levels[muscle.id], muscle.category == 'LEGS' ? 1 : 0, reason: muscle.id);
    }
    expect(find.text('Pierna · 1 serie'), findsOneWidget);
  });

  testWidgets('la pierna sube de tono con las series: 3 series es el segundo tono', (tester) async {
    await open(tester, pierna());

    await addSets(tester, 3);
    await openList(tester);

    expect(figureLevels(tester)['QUADS'], 2);
  });

  testWidgets('al desmarcar una serie se descuenta del resumen y de la figura', (tester) async {
    await open(tester, pierna());
    await addSets(tester, 1);

    await tapShown(tester, find.byTooltip('Desmarcar serie'));

    expect(find.bySemanticsLabel('Sentadilla, 0 de 4 series'), findsOneWidget);
    await openList(tester);
    expect(figureLevels(tester)['QUADS'], 0);
  });

  testWidgets('sin ninguna serie toda la figura está en gris', (tester) async {
    await open(tester, pierna());
    await openList(tester);

    expect(figureLevels(tester).values.every((level) => level == 0), isTrue);
    expect(find.text('Apunta tu primera serie y verás aquí los músculos que trabajas.'), findsOneWidget);
    await closeList(tester);
  });

  testWidgets('un entrenamiento vacío invita a añadir el primer ejercicio y no tiene figura', (tester) async {
    await open(tester, null);

    expect(find.text('¿QUÉ VAS A HACER?'), findsOneWidget);
    await openList(tester);
    expect(find.byType(BodyFigure), findsNothing);
  });

  testWidgets('con la sentadilla y el peso muerto hechos, las zancadas son lo que toca', (tester) async {
    await open(tester, pierna());

    await addSets(tester, 4);
    await addSets(tester, 3);

    expect(viewedExercise(tester), 'ZANCADAS');
    expect(find.text('SERIE 1 DE 3'), findsOneWidget);
  });

  testWidgets('con todo hecho se avisa de que se puede acabar', (tester) async {
    await open(tester, pierna());

    await addSets(tester, 4);
    await addSets(tester, 3);
    await addSets(tester, 3);

    expect(find.text('Has hecho todas las series. Acaba y mira cuánto has movido.'), findsOneWidget);
    await openList(tester);
    // Pierna: 7 series (tercer tono); espalda: 3 (segundo tono)
    expect(figureLevels(tester)['QUADS'], 3);
    expect(figureLevels(tester)['LATS'], 2);
  });

  for (final (width, scale) in [(360.0, 1.0), (320.0, 1.3)]) {
    testWidgets('en un móvil de ${width.toInt()} px con el texto a $scale todo cabe sin desbordarse', (tester) async {
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await open(tester, pierna(), size: Size(width, 640));
      expect(tester.takeException(), isNull);

      await addSets(tester, 2);
      expect(tester.takeException(), isNull);

      // Durante el descanso, con el teclado y en la lista tampoco
      await tickSet(tester);
      expect(tester.takeException(), isNull);
      await showFigures(tester);
      await tapShown(tester, find.byKey(const ValueKey('reps')));
      expect(tester.takeException(), isNull);
      await openList(tester);
      expect(tester.takeException(), isNull);
      final figures = find.byWidgetPredicate((w) => w is CustomPaint && w.painter.runtimeType.toString() == '_BodyPainter');
      expect(figures, findsNWidgets(2));
      expect(tester.getRect(figures.at(1)).right, lessThanOrEqualTo(width));
    });
  }
}
