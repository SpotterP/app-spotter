import 'package:app_spotter/models/progress.dart';
import 'package:app_spotter/models/training.dart';
import 'package:app_spotter/models/workout.dart';
import 'package:app_spotter/widgets/kit/kit.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'set_helpers.dart';

// QA #359 (S13): al completar todas las series, el panel inferior muestra «Acabar entreno» y
// «Añadir otro ejercicio». A 390x844 los dos tienen que caber enteros, con su borde inferior
// dentro de la pantalla.

void main() {
  useAvailableRestAlert();

  List<ActiveExercise> allDone() {
    final exercise = ActiveExercise(exercise: Exercise(id: 'e1', name: 'Pierna QA'), plannedSets: 4, plannedReps: 10);
    exercise.sets.addAll([for (var i = 0; i < 4; i++) ActiveSet(reps: 10, weight: 60)]);
    return [exercise];
  }

  void checkPanel(WidgetTester tester) {
    expect(find.text('RUTINA COMPLETA'), findsOneWidget);

    final finish = find.ancestor(of: find.text('Acabar entreno'), matching: find.byType(MetalButton)).first;
    final add = find.ancestor(of: find.text('Añadir otro ejercicio'), matching: find.byType(TextButton)).first;
    final finishRect = tester.getRect(finish);
    final addRect = tester.getRect(add);

    // Los dos botones, enteros y con su borde inferior dentro de la pantalla
    expect(finishRect.top, greaterThanOrEqualTo(0));
    expect(finishRect.bottom, lessThanOrEqualTo(844));
    expect(addRect.top, greaterThanOrEqualTo(finishRect.bottom));
    expect(addRect.bottom, lessThanOrEqualTo(844));
  }

  testWidgets('a 390x844 «Acabar entreno» y «Añadir otro ejercicio» caben enteros', (tester) async {
    await openSession(tester, allDone(), size: const Size(390, 844));
    checkPanel(tester);
  });

  testWidgets('también con el aviso de récord arriba, a 390x844', (tester) async {
    // Con un récord (hoy 60 kg, la última vez 50) el panel lleva además el aviso de arriba
    await openSession(
      tester,
      allDone(),
      last: [SessionSet(reps: 10, weight: 50)],
      size: const Size(390, 844),
    );
    checkPanel(tester);
  });
}