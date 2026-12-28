import 'package:app_spotter/models/progress.dart';
import 'package:app_spotter/models/training.dart';
import 'package:app_spotter/models/workout.dart';
import 'package:app_spotter/widgets/set_table.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'set_helpers.dart';

// La tabla de series: Serie, Anterior, Kg, Reps y el tick
void main() {
  var done = 0;
  var changed = 0;

  setUp(() {
    done = 0;
    changed = 0;
  });

  ActiveExercise squat({int? sets = 3, int? reps = 10}) =>
      ActiveExercise(exercise: Exercise(id: 'e1', name: 'Sentadilla'), plannedSets: sets, plannedReps: reps);

  Future<void> open(WidgetTester tester, ActiveExercise exercise, {List<SessionSet>? last, double width = 360}) async {
    tester.view.physicalSize = Size(width, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: ListView(
          padding: const EdgeInsets.all(28),
          children: [SetTable(exercise: exercise, lastSets: last, onSetDone: () => done++, onChanged: () => changed++)],
        ),
      ),
    ));
  }

  testWidgets('salen las columnas y una fila por cada serie prevista, sin desbordar en un móvil estrecho', (tester) async {
    await open(tester, squat(sets: 4), last: [SessionSet(reps: 12, weight: 12.5)], width: 360);

    for (final column in ['SERIE', 'ANTERIOR', 'KG', 'REPS']) {
      expect(find.text(column), findsOneWidget);
    }
    expect(find.byTooltip('Serie hecha'), findsNWidgets(4));
    expect(find.text('12.5kg x 12'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('solo cuentan las series con tick', (tester) async {
    final exercise = squat();
    await open(tester, exercise);

    await tester.enterText(find.byKey(const ValueKey('kg')).at(0), '45');
    await tester.enterText(find.byKey(const ValueKey('kg')).at(1), '50');
    await tester.pump();
    expect(exercise.sets, isEmpty);

    await tickSet(tester);

    expect(exercise.sets.single.weight, 45);
    expect(exercise.sets.single.reps, 10);
    expect(done, 1);
  });

  testWidgets('con las casillas vacías el tick apunta lo de la última vez', (tester) async {
    final exercise = squat();
    await open(tester, exercise, last: [SessionSet(reps: 8, weight: 40)]);

    await tickSet(tester);

    expect(exercise.sets.single.weight, 40);
    expect(exercise.sets.single.reps, 8);
    expect(tableRows(tester).first, '40x8');
  });

  testWidgets('sin historial, la fila siguiente toma el peso de la de arriba', (tester) async {
    final exercise = squat();
    await open(tester, exercise);

    await tickSet(tester, weight: '60');
    await tickSet(tester);

    expect(exercise.sets.map((s) => s.weight), [60, 60]);
  });

  testWidgets('sin peso ni valor anterior avisa y no marca', (tester) async {
    final exercise = squat();
    await open(tester, exercise);

    await tickSet(tester);

    expect(exercise.sets, isEmpty);
    expect(done, 0);
    expect(find.textContaining('Escribe las repeticiones'), findsOneWidget);
  });

  testWidgets('se puede corregir una serie ya marcada sin volver a empezar el descanso', (tester) async {
    final exercise = squat();
    await open(tester, exercise);
    await tickSet(tester, weight: '60');

    await tester.enterText(find.byKey(const ValueKey('kg')).first, '62,5');
    await tester.pump();

    expect(exercise.sets.single.weight, 62.5);
    expect(done, 1);
    expect(changed, 1);
  });

  testWidgets('desmarcar quita la serie y deja lo escrito', (tester) async {
    final exercise = squat();
    await open(tester, exercise);
    await tickSet(tester, weight: '60');

    await tester.tap(find.byTooltip('Desmarcar serie'));
    await tester.pump();

    expect(exercise.sets, isEmpty);
    expect(tableRows(tester).first, '60x10');
  });

  testWidgets('Agregar serie pone otra fila y desde el número se puede quitar', (tester) async {
    final exercise = squat(sets: 1);
    await open(tester, exercise);
    await tickSet(tester, weight: '60');

    await tester.tap(find.text('Agregar serie'));
    await tester.pump();
    expect(find.byTooltip('Opciones de la serie'), findsNWidgets(2));

    await chooseInSetMenu(tester, 0, 'Quitar serie');

    expect(find.byTooltip('Opciones de la serie'), findsOneWidget);
    expect(exercise.sets, isEmpty);
  });

  testWidgets('el calentamiento sale con una C y no gasta número', (tester) async {
    final exercise = squat();
    await open(tester, exercise);

    await chooseInSetMenu(tester, 0, 'Calentamiento');
    await chooseInSetMenu(tester, 2, 'Dropset');

    expect(find.text('C'), findsOneWidget);
    expect(find.text('1'), findsOneWidget);
    expect(find.text('D'), findsOneWidget);
  });

  testWidgets('un ejercicio añadido sobre la marcha empieza con una fila vacía', (tester) async {
    await open(tester, squat(sets: null, reps: null));

    expect(find.byTooltip('Serie hecha'), findsOneWidget);
  });

  // Abre el menú de la serie y pulsa un RPE (o lo quita si ya estaba elegido)
  Future<void> chooseRpe(WidgetTester tester, int row, int rpe) async {
    await tester.tap(find.byTooltip('Opciones de la serie').at(row));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(ValueKey('rpe-$rpe')));
    await tester.pumpAndSettle();
  }

  group('RPE', () {
    testWidgets('con RPE 8 la serie se guarda con RPE 8 y se ve debajo del número', (tester) async {
      final exercise = squat();
      await open(tester, exercise);

      await chooseRpe(tester, 0, 8);
      await tickSet(tester, weight: '60');

      expect(exercise.sets.single.rpe, 8);
      expect(find.text('RPE 8'), findsOneWidget);
    });

    testWidgets('sin elegir RPE la serie se guarda sin RPE', (tester) async {
      final exercise = squat();
      await open(tester, exercise);

      await tickSet(tester, weight: '60');

      expect(exercise.sets.single.rpe, isNull);
      expect(find.textContaining('RPE '), findsNothing);
    });

    testWidgets('en una serie ya hecha se puede cambiar el RPE y quitarlo', (tester) async {
      final exercise = squat();
      await open(tester, exercise);
      await tickSet(tester, weight: '60');
      await chooseRpe(tester, 0, 8);
      expect(exercise.sets.single.rpe, 8);

      await chooseRpe(tester, 0, 9);
      expect(exercise.sets.single.rpe, 9);

      // Pulsar el que ya está elegido lo quita
      await chooseRpe(tester, 0, 9);
      expect(exercise.sets.single.rpe, isNull);
      expect(find.textContaining('RPE '), findsNothing);
      expect(changed, 3);
    });

    testWidgets('cambiar el tipo de la serie no pierde el RPE', (tester) async {
      final exercise = squat();
      await open(tester, exercise);
      await tickSet(tester, weight: '60');
      await chooseRpe(tester, 0, 7);

      await chooseInSetMenu(tester, 0, 'Al fallo');

      expect(exercise.sets.single.type, 'FAILURE');
      expect(exercise.sets.single.rpe, 7);
    });

    testWidgets('al minimizar y volver, cada serie conserva su RPE o sigue sin él', (tester) async {
      final exercise = squat();
      await open(tester, exercise);
      await chooseRpe(tester, 0, 8);
      await tickSet(tester, weight: '60');
      await tickSet(tester, weight: '60');

      // Se quita la tabla (minimizar) y se vuelve a abrir con el mismo ejercicio
      await tester.pumpWidget(const SizedBox());
      await open(tester, exercise);

      expect(find.text('RPE 8'), findsOneWidget);
      expect(exercise.sets.map((s) => s.rpe), [8, null]);
    });
  });
}
