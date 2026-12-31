// Este archivo usa widgets de material.dart, que Flutter 3.50 marca como obsoleto (el mismo aviso que
// tiene el resto de la app). Se silencia aquí para que este test no sume incidencias nuevas.
// ignore_for_file: deprecated_member_use

import 'package:app_spotter/models/body_muscles.dart';
import 'package:app_spotter/models/workout.dart';
import 'package:app_spotter/providers/auth_provider.dart';
import 'package:app_spotter/screens/training_session_screen.dart';
import 'package:app_spotter/widgets/body_figure.dart';
import 'package:app_spotter/widgets/rest_timer_panel.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'set_helpers.dart';

// El entreno se ve siempre enfocado: solo el ejercicio que toca, sus series, el descanso y lo que viene;
// la rutina completa está a un toque y sin perder lo apuntado (issue #190)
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
    tester.view.physicalSize = const Size(412, 892);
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

  // Cuántas series del ejercicio que se ve están hechas, de cuántas
  (int done, int total) dots(WidgetTester tester) {
    final done = find.byTooltip('Desmarcar serie').evaluate().length;
    return (done, done + find.byTooltip('Serie hecha').evaluate().length);
  }

  // Termina el descanso para que no quede el reloj en marcha
  Future<void> skip(WidgetTester tester) => tapShown(tester, find.text('Saltar'));

  testWidgets('solo se ve el ejercicio que toca, con sus series pendientes', (tester) async {
    await open(tester);

    expect(viewedExercise(tester), 'SENTADILLA');
    // Los otros ejercicios no están en pantalla
    expect(find.text('Peso muerto'), findsNothing);
    expect(find.text('Zancadas'), findsNothing);
    expect(dots(tester), (0, 4));
  });

  testWidgets('al marcar una serie se cuenta y el descanso queda a la vista con lo que viene', (tester) async {
    await open(tester);

    await tickSet(tester, weight: '60');

    expect(dots(tester), (1, 4));
    expect(find.byType(RestTimerPanel), findsOneWidget);
    expect(find.text('Después, serie 2'), findsOneWidget);
    expect(viewedExercise(tester), 'SENTADILLA');
    await skip(tester);
  });

  testWidgets('al acabar las series de un ejercicio avanza al siguiente', (tester) async {
    await open(tester);

    for (var i = 0; i < 4; i++) {
      await tickSet(tester, weight: '60');
    }
    expect(find.text('Después, peso muerto'), findsOneWidget);
    await skip(tester);

    expect(viewedExercise(tester), 'PESO MUERTO');
    expect(dots(tester), (0, 3));
  });

  testWidgets('en una superserie se alterna con el otro ejercicio del grupo', (tester) async {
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

    expect(viewedExercise(tester), 'SENTADILLA');
    expect(find.text('Seguido de Peso muerto, sin descansar'), findsOneWidget);

    await tickSet(tester, weight: '60');
    expect(viewedExercise(tester), 'PESO MUERTO');
    expect(find.text('Seguido de Sentadilla, sin descansar'), findsOneWidget);

    await tickSet(tester, weight: '60');
    // Cerrada la vuelta se descansa y después vuelve la sentadilla
    await skip(tester);
    expect(viewedExercise(tester), 'SENTADILLA');
    expect(dots(tester), (1, 3));
  });

  testWidgets('ver la rutina completa no pierde lo apuntado', (tester) async {
    await open(tester);

    for (var i = 0; i < 2; i++) {
      await tickSet(tester, weight: '60');
    }
    await tapShown(tester, find.byTooltip('Todos los ejercicios'));

    expect(inSheet('2 de 4 series'), findsOneWidget);
    expect(inSheet('Zancadas'), findsOneWidget);

    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();
    expect(dots(tester), (2, 4));
    await skip(tester);
  });

  testWidgets('con todo hecho no queda descanso ni series y se puede acabar', (tester) async {
    await open(tester);

    for (final (name, sets) in [('SENTADILLA', 4), ('PESO MUERTO', 3), ('ZANCADAS', 3)]) {
      expect(viewedExercise(tester), name);
      for (var i = 0; i < sets; i++) {
        await tickSet(tester, weight: '60');
      }
      if (find.text('Saltar').evaluate().isNotEmpty) await skip(tester);
    }

    expect(find.text('RUTINA COMPLETA'), findsOneWidget);
    expect(find.text('Has hecho todas las series. Acaba y mira cuánto has movido.'), findsOneWidget);
    expect(find.text('Saltar'), findsNothing);
    expect(find.text('Acabar entreno'), findsOneWidget);
  });
}
