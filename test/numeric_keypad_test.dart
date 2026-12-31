import 'package:app_spotter/models/progress.dart';
import 'package:app_spotter/models/training.dart';
import 'package:app_spotter/models/workout.dart';
import 'package:app_spotter/services/rest_timer.dart';
import 'package:app_spotter/widgets/numeric_keypad.dart';
import 'package:app_spotter/widgets/rest_timer_panel.dart';
import 'package:app_spotter/widgets/set_table.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'set_helpers.dart';

void main() {
  // En los tests no hay plugin de avisos: se simula uno disponible
  useAvailableRestAlert();

  group('NumericKeypad y SetTable', () {
    testWidgets('teclado: números, coma, ±2,5, Borrar, Siguiente (kg -> reps -> siguiente serie) y Ocultar', (tester) async {
      final ex = ActiveExercise(
        exercise: Exercise(id: 'e1', name: 'Prensa', category: 'LEGS'),
        plannedSets: 2,
        plannedReps: 12,
      );

      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: SetTable(
              exercise: ex,
              lastSets: [SessionSet(reps: 12, weight: 100)],
              onSetDone: () {},
              onChanged: () {},
            ),
          ),
        ),
      ));

      // Tocar kg de la primera serie abre el teclado
      await tester.tap(find.byKey(const ValueKey('kg')).first);
      await tester.pumpAndSettle();
      expect(find.byType(NumericKeypad), findsOneWidget);
      expect(find.textContaining('Kg de la serie 1'), findsOneWidget);

      Finder key(String label) => find.descendant(of: find.byType(NumericKeypad), matching: find.text(label));

      // Escribir 60,5 con dígitos y coma
      await tester.tap(key('6'));
      await tester.tap(key('0'));
      await tester.tap(key(','));
      await tester.tap(key('5'));
      await tester.pump();
      expect(tester.widget<TextField>(find.byKey(const ValueKey('kg')).first).controller!.text, '60,5');

      // +2,5 -> 63 y −2,5 -> 60,5
      await tester.tap(key('+2,5'));
      await tester.pump();
      expect(tester.widget<TextField>(find.byKey(const ValueKey('kg')).first).controller!.text, '63');

      await tester.tap(key('−2,5'));
      await tester.pump();
      expect(tester.widget<TextField>(find.byKey(const ValueKey('kg')).first).controller!.text, '60,5');

      // Siguiente pasa a reps de la serie 1
      await tester.tap(key('Siguiente'));
      await tester.pump();
      expect(find.textContaining('Reps de la serie 1'), findsOneWidget);

      await tester.tap(key('1'));
      await tester.tap(key('2'));
      await tester.pump();
      expect(tester.widget<TextField>(find.byKey(const ValueKey('reps')).first).controller!.text, '12');

      // Siguiente pasa a kg de la serie 2
      await tester.tap(key('Siguiente'));
      await tester.pump();
      expect(find.textContaining('Kg de la serie 2'), findsOneWidget);

      // El botón de ocultar es una flecha hacia abajo y cierra el teclado
      final hideButton = find.descendant(of: find.byType(NumericKeypad), matching: find.byIcon(Icons.keyboard_arrow_down));
      expect(hideButton, findsOneWidget);
      expect(find.descendant(of: find.byType(NumericKeypad), matching: find.text('Ocultar')), findsNothing);
      await tester.tap(hideButton);
      await tester.pump();
      expect(find.byType(NumericKeypad), findsNothing);
    });

    testWidgets('serie en un toque copia el peso y reps de la vez anterior', (tester) async {
      final ex = ActiveExercise(
        exercise: Exercise(id: 'e1', name: 'Prensa', category: 'LEGS'),
        plannedSets: 2,
        plannedReps: 12,
      );
      var doneCount = 0;

      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: SetTable(
              exercise: ex,
              lastSets: [SessionSet(reps: 12, weight: 100)],
              onSetDone: () => doneCount++,
              onChanged: () {},
            ),
          ),
        ),
      ));

      await tester.tap(find.byTooltip('Serie hecha').first);
      await tester.pump();

      expect(doneCount, 1);
      expect(ex.sets.single.weight, 100);
      expect(ex.sets.single.reps, 12);
    });
  });

  group('RestTimerPanel ±15 s', () {
    testWidgets('los botones -15 s y +15 s ajustan el descanso en marcha', (tester) async {
      final timer = RestTimer()..select(const Duration(seconds: 90));
      timer.start();

      await tester.pumpWidget(MaterialApp(home: Scaffold(body: RestTimerPanel(timer: timer))));

      await tester.tap(find.text('-15 s'));
      await tester.pump();
      expect(timer.remaining.inSeconds, inInclusiveRange(74, 75));

      await tester.tap(find.text('+15 s'));
      await tester.pump();
      expect(timer.remaining.inSeconds, inInclusiveRange(89, 90));

      // Se libera aquí y no en addTearDown, que corre cuando ya se han comprobado los timers
      await tester.pumpWidget(const SizedBox());
      timer.dispose();
    });
  });
}
