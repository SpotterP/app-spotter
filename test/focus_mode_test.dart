// Este archivo usa widgets de material.dart, que Flutter 3.50 marca como obsoleto (el mismo aviso que
// tiene el resto de la app). Se silencia aquí para que este test no sume incidencias nuevas.
// ignore_for_file: deprecated_member_use

import 'package:app_spotter/models/body_muscles.dart';
import 'package:app_spotter/models/workout.dart';
import 'package:app_spotter/providers/auth_provider.dart';
import 'package:app_spotter/screens/training_session_screen.dart';
import 'package:app_spotter/widgets/body_figure.dart';
import 'package:app_spotter/widgets/focus_body.dart';
import 'package:app_spotter/widgets/rest_timer_panel.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'set_helpers.dart';

// El modo enfoque del entrenamiento: solo lo que toca ahora, los puntos de sus series, el descanso y
// el siguiente ejercicio; la rutina completa sigue a un toque y sin perder lo apuntado (issue #190)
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

  Future<void> open(WidgetTester tester, [Workout? workout]) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(800, 2000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    // Los SVG se leen del disco de verdad, fuera del reloj falso del test
    await tester.runAsync(() => Future.wait([BodyAssets.load(BodyView.front), BodyAssets.load(BodyView.back)]));

    await tester.pumpWidget(
      ChangeNotifierProvider(
        create: (_) => AuthProvider(),
        child: MaterialApp(home: TrainingSessionScreen(workout: workout ?? pierna())),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> enterFocus(WidgetTester tester) async {
    await tester.tap(find.byTooltip('Modo enfoque'));
    await tester.pumpAndSettle();
  }

  // La tarjeta del ejercicio que toca en el modo enfoque
  Finder currentCard() => find.ancestor(of: find.text('Toca ahora'), matching: find.byType(Card)).first;

  Finder rich(String text) => find.byWidgetPredicate((w) => w is RichText && w.text.toPlainText() == text);

  // Los puntos de las series: cuántos están hechos de los totales
  (int done, int total) dots(WidgetTester tester) {
    final all = tester.widgetList<SetDot>(find.byType(SetDot)).toList();
    return (all.where((dot) => dot.done).length, all.length);
  }

  testWidgets('en enfoque solo se ve lo que toca, sus puntos de series y el siguiente ejercicio', (tester) async {
    await open(tester);
    await enterFocus(tester);

    expect(find.byType(FocusBody), findsOneWidget);
    expect(find.text('Toca ahora'), findsOneWidget);
    expect(find.text('Sentadilla'), findsOneWidget);
    expect(find.text('Siguiente: Peso muerto'), findsOneWidget);
    // La lista completa no sale: los otros ejercicios no están en pantalla
    expect(find.text('Zancadas'), findsNothing);

    // Cuatro puntos, uno por serie prevista, todos pendientes
    expect(dots(tester), (0, 4));
  });

  testWidgets('al marcar una serie se llena su punto y el descanso sigue a la vista', (tester) async {
    await open(tester);
    await enterFocus(tester);

    await tickSet(tester, weight: '60', within: currentCard());
    await tester.pump();

    expect(dots(tester), (1, 4));
    // La cuenta atrás del descanso no se pierde al entrenar en enfoque
    expect(find.byType(RestTimerPanel), findsOneWidget);
    // Y sigue tocando la sentadilla: falta la serie siguiente
    expect(find.text('Toca ahora'), findsOneWidget);
  });

  testWidgets('al acabar las series de un ejercicio avanza al siguiente', (tester) async {
    await open(tester);
    await enterFocus(tester);

    for (var i = 0; i < 4; i++) {
      await tickSet(tester, weight: '60', within: currentCard());
    }
    await tester.pumpAndSettle();

    expect(find.text('Peso muerto'), findsOneWidget);
    expect(find.text('Siguiente: Zancadas'), findsOneWidget);
    expect(dots(tester), (0, 3));
  });

  testWidgets('en una superserie el siguiente es el otro ejercicio del grupo, no el que ya toca', (tester) async {
    // Sentadilla y peso muerto unidos: se van alternando serie a serie
    final superserie = Workout(
      id: 'w2',
      name: 'Superserie',
      days: [],
      exercises: [
        WorkoutExercise(exercise: Exercise(id: 'e1', name: 'Sentadilla', category: 'LEGS'), sets: 3, reps: 10, supersetGroup: 1),
        WorkoutExercise(exercise: Exercise(id: 'e2', name: 'Peso muerto', category: 'BACK'), sets: 3, reps: 8, supersetGroup: 1),
      ],
    );

    await open(tester, superserie);
    await enterFocus(tester);

    expect(find.descendant(of: currentCard(), matching: find.text('Sentadilla')), findsOneWidget);
    expect(find.text('Siguiente: Peso muerto'), findsOneWidget);

    await tickSet(tester, weight: '60', within: currentCard());
    await tester.pumpAndSettle();

    // Toca el peso muerto y detrás vuelve la sentadilla: el que ya toca no se repite
    expect(find.descendant(of: currentCard(), matching: find.text('Peso muerto')), findsOneWidget);
    expect(find.text('Siguiente: Peso muerto'), findsNothing);
    expect(find.text('Siguiente: Sentadilla'), findsOneWidget);

    await tickSet(tester, weight: '60', within: currentCard());
    await tester.pumpAndSettle();

    expect(find.descendant(of: currentCard(), matching: find.text('Sentadilla')), findsOneWidget);
    expect(find.text('Siguiente: Peso muerto'), findsOneWidget);
  });

  testWidgets('volver a la rutina completa no pierde lo apuntado', (tester) async {
    await open(tester);
    await enterFocus(tester);

    for (var i = 0; i < 2; i++) {
      await tickSet(tester, weight: '60', within: currentCard());
    }
    await tester.pumpAndSettle();

    await tester.tap(find.text('Ver rutina completa'));
    await tester.pumpAndSettle();

    // Vuelve la lista con los tres ejercicios y las series apuntadas siguen ahí
    expect(find.byType(FocusBody), findsNothing);
    expect(rich('2 de 10 series'), findsOneWidget);
    expect(find.text('Zancadas'), findsOneWidget);

    // Y se puede volver al enfoque con lo mismo apuntado
    await enterFocus(tester);
    expect(dots(tester), (2, 4));
  });

  testWidgets('con todo hecho no quedan series pendientes y se puede finalizar', (tester) async {
    await open(tester);
    await enterFocus(tester);

    for (var i = 0; i < 4; i++) {
      expect(find.text('Toca ahora'), findsOneWidget, reason: 'sentadilla, serie $i');
      await tickSet(tester, weight: '60', within: currentCard());
      await tester.pumpAndSettle();
    }
    expect(find.text('Peso muerto'), findsOneWidget, reason: 'tras la sentadilla toca el peso muerto');

    for (var i = 0; i < 3; i++) {
      expect(find.text('Toca ahora'), findsOneWidget, reason: 'peso muerto, serie $i');
      await tickSet(tester, weight: '60', within: currentCard());
      await tester.pumpAndSettle();
    }
    expect(find.text('Zancadas'), findsOneWidget, reason: 'tras el peso muerto tocan las zancadas');

    for (var i = 0; i < 3; i++) {
      expect(find.text('Toca ahora'), findsOneWidget, reason: 'zancadas, serie $i');
      await tickSet(tester, weight: '60', within: currentCard());
      await tester.pumpAndSettle();
    }

    expect(find.text('No quedan series pendientes'), findsOneWidget);
    expect(find.text('Toca ahora'), findsNothing);
    // El botón de finalizar está a mano en la propia pantalla enfocada
    expect(find.widgetWithText(FilledButton, 'Finalizar'), findsWidgets);
  });
}
