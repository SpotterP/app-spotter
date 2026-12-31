// ignore_for_file: deprecated_member_use

import 'package:app_spotter/models/training.dart';
import 'package:app_spotter/models/workout.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../set_helpers.dart';

// Las hojas del entreno: acabar, la serie y las opciones del ejercicio
ActiveExercise _squat() => ActiveExercise(exercise: Exercise(id: 'e1', name: 'Sentadilla'), plannedSets: 3, plannedReps: 10);

void main() {
  useAvailableRestAlert();

  testWidgets('sin nada apuntado, «Acabar» no deja guardar y se puede seguir', (tester) async {
    await openSession(tester, [_squat()]);
    await tapShown(tester, find.text('Acabar'));

    expect(inSheet('Apunta al menos una serie antes de acabar.'), findsOneWidget);
    expect(inSheet('Sí, acabar'), findsNothing);

    await tapShown(tester, inSheet('Seguir entrenando'));
    expect(find.byType(BottomSheet), findsNothing);
  });

  testWidgets('a medias, «Acabar» dice lo que queda y lo que se guarda', (tester) async {
    await openSession(tester, [_squat()]);
    await tickSet(tester, weight: '60');
    await tapShown(tester, find.text('Acabar'));

    expect(inSheet('Te quedan 2 series. Se guarda la que has hecho.'), findsOneWidget);
    expect(inSheet('Sí, acabar'), findsOneWidget);
  });

  testWidgets('desde la hoja de una serie se apunta el esfuerzo y se puede decir que no se ha hecho', (tester) async {
    final squat = _squat();
    await openSession(tester, [squat]);
    await tickSet(tester, weight: '60');

    await openSetSheet(tester, 0);
    await tapShown(tester, find.byKey(const ValueKey('rpe-8')));
    expect(squat.sets.single.rpe, 8);
    expect(find.textContaining('8 de 10'), findsOneWidget);

    await tapShown(tester, inSheet('No la he hecho'));
    expect(squat.sets, isEmpty);
    expect(tableRows(tester).first, '60x10');
  });

  testWidgets('la altura de la máquina se puede apuntar desde las opciones de cualquier ejercicio', (tester) async {
    final squat = _squat();
    await openSession(tester, [squat]);
    await tapShown(tester, find.byTooltip('Opciones del ejercicio'));
    await tapShown(tester, inSheet('Altura de la máquina'));

    await tester.enterText(find.byKey(const ValueKey('machine-height-input')), '3,5');
    await tapShown(tester, find.text('Guardar'));

    expect(squat.height, 3.5);
    expect(tester.takeException(), isNull);
  });
}
