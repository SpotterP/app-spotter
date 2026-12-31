import 'package:app_spotter/models/progress.dart';
import 'package:app_spotter/models/training.dart';
import 'package:app_spotter/models/workout.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'set_helpers.dart';

// Tarjeta #272: el ±2,5 del teclado de kg parte del último peso anotado en la tabla,
// no de un campo vacío que suma desde 0. Se maneja la tabla como en los tests de siempre:
// tocar la casilla kg abre el teclado y se leen los textos de las casillas.
Future<void> pumpTable(WidgetTester tester, ActiveExercise ex, {List<SessionSet>? lastSets}) => openSession(tester, [ex], last: lastSets);

// Abre el teclado en una casilla de una serie: en el panel si es la que toca y, si no, desde su hoja
Future<void> openField(WidgetTester tester, String column, int row) async {
  final target = tableRows(tester).length - find.byTooltip('Serie hecha').evaluate().length;
  if (row != target) {
    await openSetSheet(tester, row);
    await tapShown(tester, find.bySemanticsLabel(RegExp(column == 'kg' ? 'Escribir kilos' : 'Escribir repeticiones')));
  } else {
    await tapShown(tester, find.byKey(ValueKey(column)));
  }
}

// Un ejercicio de tres series con la primera ya anotada con 54,4 kg
ActiveExercise jalonConSerieHecha() => ActiveExercise(
      exercise: Exercise(id: 'e1', name: 'Jalón al pecho en polea', category: 'BACK'),
      plannedSets: 3,
      plannedReps: 12,
    )..sets.add(ActiveSet(reps: 10, weight: 54.4));

void main() {
  group('±2,5 parte del último kg anotado en la tabla', () {
    testWidgets('escenario 1: +2,5 en el campo kg vacío de la fila 2 suma desde 54,4 y da 56,9', (tester) async {
      await pumpTable(tester, jalonConSerieHecha());

      // Se toca el kg de la segunda fila: la fila 1 figura con 54,4 kg anotados
      await openField(tester, 'kg', 1);
      expect(find.textContaining('Kg de la serie 2'), findsOneWidget);

      // Marta no teclea ningún dígito: solo +2,5
      await tapShown(tester, key('+2,5'));

      expect(fieldText(tester, 'kg'), '56,9');
    });

    testWidgets('escenario 2: −2,5 en el campo kg vacío de la fila 2 resta desde 54,4 y da 51,9', (tester) async {
      await pumpTable(tester, jalonConSerieHecha());

      await openField(tester, 'kg', 1);

      await tapShown(tester, key('−2,5'));

      expect(fieldText(tester, 'kg'), '51,9');
    });

    testWidgets('escenario 3: el ajuste se mantiene al pasar a reps y volver al kg de la misma serie', (tester) async {
      await pumpTable(tester, jalonConSerieHecha());

      await openField(tester, 'kg', 1);

      // Suma 2,5 y «Siguiente» pasa al campo de reps
      await tapShown(tester, key('+2,5'));
      await tapShown(tester, key('Siguiente'));
      expect(find.textContaining('Reps de la serie 2'), findsOneWidget);

      // Vuelve al kg de esa misma serie: el peso ajustado sigue visible
      await openField(tester, 'kg', 1);
      expect(fieldText(tester, 'kg'), '56,9');

      // Y puede seguir sumando y restando desde ese valor
      await tapShown(tester, key('+2,5'));
      expect(fieldText(tester, 'kg'), '59,4');
      await tapShown(tester, key('−2,5'));
      expect(fieldText(tester, 'kg'), '56,9');
    });

    testWidgets('escenario 4: sin ninguna serie anotada el campo kg se queda vacío tras +2,5', (tester) async {
      await pumpTable(tester, ActiveExercise(
        exercise: Exercise(id: 'e1', name: 'Jalón al pecho en polea', category: 'BACK'),
        plannedSets: 1,
        plannedReps: 12,
      ));

      await openField(tester, 'kg', 0);

      await tapShown(tester, key('+2,5'));
      expect(fieldText(tester, 'kg'), '');

      // Restar tampoco inventa un peso negativo ni un valor desde cero
      await tapShown(tester, key('−2,5'));
      expect(fieldText(tester, 'kg'), '');
    });

    testWidgets('el peso gris de la columna Anterior no se usa como peso inventado', (tester) async {
      await pumpTable(
        tester,
        ActiveExercise(
          exercise: Exercise(id: 'e1', name: 'Jalón al pecho en polea', category: 'BACK'),
          plannedSets: 1,
          plannedReps: 12,
        ),
        lastSets: [SessionSet(reps: 10, weight: 100)],
      );

      await openField(tester, 'kg', 0);

      await tapShown(tester, key('+2,5'));
      expect(fieldText(tester, 'kg'), '');
    });

    testWidgets('preserva: las reps siguen saltando de 1 en 1 desde el comportamiento anterior', (tester) async {
      await pumpTable(tester, ActiveExercise(
        exercise: Exercise(id: 'e1', name: 'Jalón al pecho en polea', category: 'BACK'),
        plannedSets: 1,
        plannedReps: 12,
      ));

      // El campo de reps vacío sigue partiendo de 0: +1 da 1, como antes
      await openField(tester, 'reps', 0);
      expect(find.textContaining('Reps de la serie 1'), findsOneWidget);

      await tapShown(tester, key('+1'));
      expect(fieldText(tester, 'reps'), '1');
      await tapShown(tester, key('+1'));
      expect(fieldText(tester, 'reps'), '2');
      await tapShown(tester, key('−1'));
      expect(fieldText(tester, 'reps'), '1');
    });
  });
}