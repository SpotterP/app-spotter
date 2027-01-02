// ignore_for_file: deprecated_member_use

import 'package:app_spotter/models/progress.dart';
import 'package:app_spotter/models/training.dart';
import 'package:app_spotter/models/workout.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'set_helpers.dart';

// Las series del entreno: la lista (lo de hoy, lo de la última vez y el círculo) y el panel de la que toca
void main() {
  useAvailableRestAlert();

  ActiveExercise squat({int? sets = 3, int? reps = 10}) =>
      ActiveExercise(exercise: Exercise(id: 'e1', name: 'Sentadilla'), plannedSets: sets, plannedReps: reps);

  Future<void> open(WidgetTester tester, ActiveExercise exercise, {List<SessionSet>? last, double width = 360}) =>
      openSession(tester, [exercise], last: last, size: Size(width, 900));

  // Escribe el peso de una serie desde su hoja (o en el panel, si es la que toca)
  Future<void> typeWeight(WidgetTester tester, int row, String weight) async {
    await openSetSheet(tester, row);
    await tapShown(tester, find.bySemanticsLabel(RegExp('Escribir kilos')));
    await tester.enterText(find.byKey(const ValueKey('kg')), weight);
    await tester.pump();
  }

  testWidgets('sale una fila por cada serie prevista con lo de la última vez, sin desbordar en un móvil estrecho', (tester) async {
    await open(tester, squat(sets: 4), last: [SessionSet(reps: 12, weight: 12.5)], width: 320);

    expect(find.text('Hoy'), findsOneWidget);
    expect(find.text('La última vez'), findsOneWidget);
    expect(find.byTooltip('Serie hecha'), findsNWidgets(4));
    expect(find.text('12,5 × 12'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('solo cuentan las series con tick', (tester) async {
    final exercise = squat();
    await open(tester, exercise);

    await typeWeight(tester, 1, '50');
    await tester.enterText(find.byKey(const ValueKey('kg')), '50');
    await tester.pump();
    await tapShown(tester, find.byIcon(Icons.keyboard_arrow_down).last);
    await tester.enterText(find.byKey(const ValueKey('kg')), '45');
    await tester.pump();
    expect(exercise.sets, isEmpty);

    await tickSet(tester);

    expect(exercise.sets.single.weight, 45);
    expect(exercise.sets.single.reps, 10);
    expect(find.text('Saltar'), findsOneWidget);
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
    expect(find.text('Saltar'), findsNothing);
    expect(find.textContaining('Escribe las repeticiones'), findsOneWidget);
  });

  testWidgets('se puede corregir una serie ya marcada sin volver a empezar el descanso', (tester) async {
    final exercise = squat();
    await open(tester, exercise);
    await tickSet(tester, weight: '60');
    await tapShown(tester, find.text('Saltar'));

    await typeWeight(tester, 0, '62,5');

    expect(exercise.sets.single.weight, 62.5);
    expect(find.text('Saltar'), findsNothing);
  });

  testWidgets('desmarcar quita la serie y deja lo escrito', (tester) async {
    final exercise = squat();
    await open(tester, exercise);
    await tickSet(tester, weight: '60');

    await tapShown(tester, find.byTooltip('Desmarcar serie'));

    expect(exercise.sets, isEmpty);
    expect(tableRows(tester).first, '60x10');
  });

  testWidgets('«Añadir serie» pone otra fila y desde su hoja se puede borrar', (tester) async {
    final exercise = squat(sets: 1);
    await open(tester, exercise);
    await tickSet(tester, weight: '60');

    await tapShown(tester, find.text('Añadir serie'));
    expect(find.byTooltip('Opciones de la serie'), findsNWidgets(2));

    await chooseInSetMenu(tester, 0, 'Borrar esta serie');

    expect(find.byTooltip('Opciones de la serie'), findsOneWidget);
    expect(exercise.sets, isEmpty);
  });

  testWidgets('«Deshacer» devuelve la serie borrada como estaba y en su sitio', (tester) async {
    final exercise = squat();
    await open(tester, exercise);
    await tickSet(tester, weight: '60');
    await tickSet(tester, weight: '70');
    await chooseInSetMenu(tester, 0, 'Borrar esta serie');
    expect(exercise.sets.map((s) => s.weight), [70]);

    await tapShown(tester, find.text('Deshacer'));

    expect(exercise.sets.map((s) => s.weight), [60, 70]);
    expect(find.byTooltip('Opciones de la serie'), findsNWidgets(3));
  });

  testWidgets('«Deshacer» conserva tipo y esfuerzo y vuelve a su ejercicio aunque se esté viendo otro', (tester) async {
    final exercise = squat();
    final other = ActiveExercise(exercise: Exercise(id: 'e2', name: 'Prensa'), plannedSets: 2, plannedReps: 10);
    await openSession(tester, [exercise, other], size: const Size(360, 900));
    await tickSet(tester, weight: '60');
    await tickSet(tester, weight: '70');
    await openSetSheet(tester, 0);
    await tapShown(tester, inSheet('Calentamiento'));
    await tapShown(tester, inSheet('7'));
    await tapShown(tester, inSheet('Listo'));
    await chooseInSetMenu(tester, 0, 'Borrar esta serie');
    await showExercise(tester, 'Prensa');

    await tapShown(tester, find.text('Deshacer'));

    expect(
      [for (final set in exercise.sets) (set.weight, set.reps, set.type, set.rpe)],
      [(60, 10, 'WARMUP', 7), (70, 10, 'NORMAL', null)],
    );
    // Las previstas cuentan solo las de trabajo: la serie de calentamiento no es una serie más
    expect(exercise.plannedSets, 2);
    expect(other.sets, isEmpty);
    expect(other.plannedSets, 2);
    expect(viewedExercise(tester), 'PRENSA');
  });

  testWidgets('deslizando una serie a la izquierda se borra', (tester) async {
    final exercise = squat();
    await open(tester, exercise);

    await tester.drag(find.byTooltip('Opciones de la serie').at(1), const Offset(-320, 0));
    await tester.pumpAndSettle();

    expect(find.byTooltip('Opciones de la serie'), findsNWidgets(2));
    expect(find.text('Serie 2 borrada'), findsOneWidget);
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

  // Abre la hoja de la serie y pulsa un esfuerzo (o lo quita si ya estaba elegido)
  Future<void> chooseRpe(WidgetTester tester, int row, int rpe) async {
    await openSetSheet(tester, row);
    await tapShown(tester, find.byKey(ValueKey('rpe-$rpe')));
    await tapShown(tester, inSheet('Listo'));
  }

  group('RPE', () {
    testWidgets('con RPE 8 la serie se guarda con RPE 8 y se ve en su fila', (tester) async {
      final exercise = squat();
      await open(tester, exercise);

      await chooseRpe(tester, 0, 8);
      await tickSet(tester, weight: '60');

      expect(exercise.sets.single.rpe, 8);
      expect(find.text('Esfuerzo 8'), findsOneWidget);
    });

    testWidgets('sin elegir RPE la serie se guarda sin RPE', (tester) async {
      final exercise = squat();
      await open(tester, exercise);

      await tickSet(tester, weight: '60');

      expect(exercise.sets.single.rpe, isNull);
      expect(find.textContaining('Esfuerzo '), findsNothing);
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
      expect(find.textContaining('Esfuerzo '), findsNothing);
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

      // Se quita la pantalla (minimizar) y se vuelve a abrir con el mismo ejercicio
      await tester.pumpWidget(const SizedBox());
      await open(tester, exercise);

      expect(find.text('Esfuerzo 8'), findsOneWidget);
      expect(exercise.sets.map((s) => s.rpe), [8, null]);
    });
  });
}
