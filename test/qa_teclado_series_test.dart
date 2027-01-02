import 'package:app_spotter/models/training.dart';
import 'package:app_spotter/models/workout.dart';
import 'package:app_spotter/widgets/numeric_keypad.dart';
import 'package:app_spotter/widgets/session/session_body.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'set_helpers.dart';

// QA #363 (S17): con el teclado numérico abierto, la lista de series debe dejar ver la serie que
// se está editando por encima del teclado, y «Ocultar teclado» debe seguir disponible. Al abrir
// el teclado la lista se recoloca hasta la serie que se edita (aunque antes estuviera desplazada).

void main() {
  useAvailableRestAlert();

  testWidgets('con el teclado abierto se ve la serie que se edita por encima del teclado', (tester) async {
    // Con 8 series previstas y 5 hechas, la que toca es la 6: más abajo de lo que cabe en el
    // hueco que queda cuando el teclado está abierto
    final exercise = ActiveExercise(exercise: Exercise(id: 'e1', name: 'Sentadilla'), plannedSets: 8, plannedReps: 10);
    exercise.sets.addAll([for (var i = 0; i < 5; i++) ActiveSet(reps: 10, weight: 60)]);

    await openSession(tester, [exercise], size: const Size(390, 844));

    // Se abre el teclado de kg desde la casilla del panel (la serie que toca)
    await tapShown(tester, find.byKey(const ValueKey('kg')));
    expect(find.byType(NumericKeypad), findsOneWidget);

    // Al abrirse el teclado, la lista se recoloca: la serie que se edita se ve entera
    final rows = find.byKey(const ValueKey('set-row'));
    final bodyRect = tester.getRect(find.byType(SessionBody));
    final rowRect = tester.getRect(rows.at(5));
    expect(rowRect.top, greaterThanOrEqualTo(bodyRect.top), reason: 'la serie editada queda fuera de la lista');
    expect(rowRect.bottom, lessThanOrEqualTo(bodyRect.bottom), reason: 'la serie editada queda tapada por el teclado');

    // «Ocultar teclado» sigue disponible y cierra el teclado
    expect(find.byTooltip('Ocultar teclado'), findsOneWidget);
    await tester.tap(find.byTooltip('Ocultar teclado'));
    await tester.pumpAndSettle();
    expect(find.byType(NumericKeypad), findsNothing);
  });
}