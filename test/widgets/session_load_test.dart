// ignore_for_file: deprecated_member_use

import 'package:app_spotter/models/progress.dart';
import 'package:app_spotter/models/training.dart';
import 'package:app_spotter/models/workout.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../set_helpers.dart';

// Lo que hay que cargar: la fila del panel y su hoja según el material del ejercicio
ActiveExercise _exercise(String name) => ActiveExercise(exercise: Exercise(id: name, name: name), plannedSets: 3, plannedReps: 10);

Future<void> _openLoad(WidgetTester tester) => tapShown(tester, find.byIcon(Icons.chevron_right));

void main() {
  useAvailableRestAlert();

  testWidgets('con los discos puestos a mano, al cambiar de barra se quedan y cambia el total', (tester) async {
    await openSession(tester, [_exercise('Sentadilla')], last: [SessionSet(reps: 10, weight: 60)]);
    expect(find.text('20 por lado'), findsOneWidget);
    await _openLoad(tester);

    // Sin tocar los discos manda el total: se recalculan para la barra de 15
    await tapShown(tester, inSheet('15 kg'));
    expect(inSheet('20 + 2,5 por lado'), findsOneWidget);
    expect(inSheet('60 KG'), findsOneWidget);

    await tapShown(tester, find.bySemanticsLabel('Poner uno de 5 a cada lado'));
    expect(inSheet('70 KG'), findsOneWidget);

    await tapShown(tester, inSheet('20 kg'));
    expect(inSheet('20 + 5 + 2,5 por lado'), findsOneWidget);
    expect(inSheet('75 KG'), findsOneWidget);

    await tapShown(tester, inSheet('Listo'));
    expect(fieldText(tester, 'kg'), '75');
    expect(find.text('Barra de 20 kg'), findsOneWidget);
  });

  testWidgets('con mancuernas se apunta lo que pesa una', (tester) async {
    final press = _exercise('Press con mancuernas');
    await openSession(tester, [press]);
    await _openLoad(tester);

    await tapShown(tester, find.bySemanticsLabel('20 kilos'));
    await tapShown(tester, inSheet('Listo'));
    expect(find.text('40 kg entre las dos'), findsOneWidget);

    await tickSet(tester);
    expect(press.sets.single.weight, 20);
  });

  testWidgets('en una máquina de placas la pesa pequeña suma 2,5', (tester) async {
    await openSession(tester, [_exercise('Extensión de cuádriceps')], last: [SessionSet(reps: 12, weight: 40)]);
    expect(find.text('Pasador en 40'), findsOneWidget);
    await _openLoad(tester);

    await tapShown(tester, inSheet('Pesa pequeña'));
    await tapShown(tester, inSheet('Listo'));

    expect(fieldText(tester, 'kg'), '42,5');
    expect(find.text('Pasador en 40 y 2,5 más'), findsOneWidget);
  });

  testWidgets('con el propio peso no se baja de cero y el lastre se cuelga desde la hoja', (tester) async {
    final dips = _exercise('Dominadas');
    await openSession(tester, [dips]);
    final minus = find.bySemanticsLabel(RegExp(r'^Bajar a .* kilos$'));
    expect(find.text('Con tu propio peso'), findsOneWidget);
    await tester.tap(minus);
    await tester.pumpAndSettle();
    expect(fieldText(tester, 'kg'), '');

    await _openLoad(tester);
    await tapShown(tester, find.bySemanticsLabel('Poner uno de 10 en el cinturón'));
    await tapShown(tester, inSheet('Listo'));

    expect(find.text('10 kg colgados'), findsOneWidget);
    await tickSet(tester);
    expect(dips.sets.single.weight, 10);
  });

  testWidgets('con la barra llena de discos en un móvil estrecho no se desborda', (tester) async {
    await openSession(tester, [_exercise('Sentadilla')], size: const Size(320, 800));
    await _openLoad(tester);

    for (var i = 0; i < 10; i++) {
      await tapShown(tester, find.bySemanticsLabel('Poner uno de 20 a cada lado'));
    }

    expect(inSheet('420 KG'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
