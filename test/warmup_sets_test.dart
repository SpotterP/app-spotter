import 'package:app_spotter/models/progress.dart';
import 'package:app_spotter/models/training.dart';
import 'package:app_spotter/models/workout.dart';
import 'package:app_spotter/utils/session_stats.dart';
import 'package:app_spotter/utils/warmup.dart';
import 'package:app_spotter/widgets/record_banner.dart';
import 'package:app_spotter/widgets/session/set_rows.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'set_helpers.dart';

// El calentamiento que propone la app: dos series con el 50 % y el 70 % de la primera de trabajo
void main() {
  useAvailableRestAlert();

  ActiveExercise squat({int? sets = 4, int? reps = 10}) =>
      ActiveExercise(exercise: Exercise(id: 'e1', name: 'Sentadilla'), plannedSets: sets, plannedReps: reps);

  Finder warmupButton() => find.text('Añadir calentamiento');

  test('los pesos salen de la mitad y del 70 %, redondeados a 0,5 kg', () {
    expect(warmupWeights(80), [40, 56]);
    // 30,5 y 42,7: el segundo se queda en 42,5
    expect(warmupWeights(61), [30.5, 42.5]);
    // Sin peso de trabajo no hay nada que proponer
    expect(warmupWeights(0), isEmpty);
    expect(warmupWeights(-5), isEmpty);
  });

  test('sin peso en la primera serie de trabajo no hay propuesta, y con él salen las dos series delante', () {
    final exercise = squat(sets: 3);
    final rows = SetRows(exercise);
    addTearDown(rows.dispose);

    expect(rows.canAddWarmup, isFalse);
    expect(rows.warmupPreview, isEmpty);
    expect(rows.addWarmup(), isEmpty);

    rows.rows.first.weight.text = '80';

    expect(rows.warmupPreview, [40, 56]);
    expect(rows.addWarmup(), [40, 56]);
    expect(rows.rows.map((row) => row.type), ['WARMUP', 'WARMUP', 'NORMAL', 'NORMAL', 'NORMAL']);
    expect(rows.rows.take(2).map((row) => row.weight.text), ['40', '56']);
    // Las series previstas son las de trabajo: el calentamiento no cambia lo que toca hacer
    expect(exercise.plannedSets, 3);
    // Y no se le ofrece otro calentamiento
    expect(rows.canAddWarmup, isFalse);
  });

  testWidgets('sin peso de trabajo no sale el botón del calentamiento', (tester) async {
    await openSession(tester, [squat()]);

    expect(warmupButton(), findsNothing);
  });

  testWidgets('al pedirlo salen dos series de calentamiento con 40 y 56 kg y las de trabajo no cambian', (tester) async {
    final exercise = squat();
    await openSession(tester, [exercise]);

    // La primera serie de trabajo es de 80 kg
    await tester.enterText(find.byKey(const ValueKey('kg')), '80');
    await tester.pumpAndSettle();

    expect(warmupButton(), findsOneWidget);
    expect(find.text('40 y 56 kg'), findsOneWidget);

    await tapShown(tester, warmupButton());

    // Delante de las de trabajo, con su tipo de calentamiento
    expect(tableRows(tester).take(2).toList(), ['40x10', '56x10']);
    expect(find.text('Calentamiento'), findsWidgets);
    // Y las de trabajo, como estaban
    expect(tableRows(tester).skip(2).toList(), ['80x10', '80x10', '80x10', '80x10']);
    expect(exercise.plannedSets, 4);
    // Ya tiene calentamiento: no se le ofrece otro
    expect(warmupButton(), findsNothing);
  });

  testWidgets('el calentamiento no cuenta como serie hecha', (tester) async {
    final exercise = squat();
    await openSession(tester, [exercise]);

    await tester.enterText(find.byKey(const ValueKey('kg')), '80');
    await tester.pumpAndSettle();
    await tapShown(tester, warmupButton());

    // Se marcan las dos series de calentamiento
    await tickSet(tester);
    await tickSet(tester);

    expect(exercise.sets.map((set) => set.type).toList(), ['WARMUP', 'WARMUP']);
    expect(exercise.sets.map((set) => set.weight).toList(), [40, 56]);
    expect(exercise.workingSets, 0);
    expect(exercise.isDone, isFalse);
    // Lo hecho y lo previsto cuentan solo las series de trabajo
    expect(TrainingProgress([exercise]).doneSets, 0);
    expect(TrainingProgress([exercise]).plannedSets, 4);
  });

  test('el calentamiento no sube el volumen ni los récords', () {
    // Lo que se guarda en el servidor
    final saved = [
      SessionSet(reps: 10, weight: 40, type: 'WARMUP'),
      SessionSet(reps: 10, weight: 56, type: 'WARMUP'),
      SessionSet(reps: 10, weight: 80),
    ];
    expect(setsVolume(saved), 800);

    // Y lo que se lleva en el entreno en curso
    final exercise = ActiveExercise(exercise: Exercise(id: 'e1', name: 'Sentadilla'))
      ..sets.addAll([
        ActiveSet(reps: 10, weight: 40, type: 'WARMUP'),
        ActiveSet(reps: 10, weight: 56, type: 'WARMUP'),
        ActiveSet(reps: 10, weight: 80),
      ]);
    expect(sessionRecord([exercise], {
      'e1': [SessionSet(reps: 10, weight: 80)],
    }), isNull);
  });
}
