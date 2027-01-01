import 'package:app_spotter/models/training.dart';
import 'package:app_spotter/models/workout.dart';
import 'package:app_spotter/services/rest_timer.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'set_helpers.dart';

// QA #362 (S16): con el descanso pausado (el botón dice «Seguir el descanso»), pulsar
// «15 segundos menos» o «15 segundos más» debe mantener la pausa: el cronómetro no se reanuda
// y el botón sigue diciendo «Seguir el descanso».

void main() {
  useAvailableRestAlert();

  group('el temporizador', () {
    late DateTime clock;
    late RestTimer timer;

    setUp(() {
      SharedPreferences.setMockInitialValues({});
      clock = DateTime(2026, 1, 1, 10, 0, 0);
      timer = RestTimer(now: () => clock, onFinished: () {}, onStarted: () async => true);
    });

    tearDown(() => timer.dispose());

    test('ajustar el descanso en pausa no lo reanuda', () {
      timer.start(const Duration(seconds: 60));
      clock = clock.add(const Duration(seconds: 30));
      timer.tick();
      timer.pause();
      expect(timer.state, RestTimerState.paused);

      // «15 segundos menos»: sigue en pausa y queda menos
      timer.adjust(-RestTimer.step);
      expect(timer.state, RestTimerState.paused);
      expect(timer.remaining, const Duration(seconds: 15));

      // Y «15 segundos más»: sigue en pausa
      timer.adjust(RestTimer.step);
      expect(timer.state, RestTimerState.paused);
      expect(timer.remaining, const Duration(seconds: 30));

      // Mientras sigue en pausa el tiempo no baja
      clock = clock.add(const Duration(seconds: 60));
      timer.tick();
      expect(timer.remaining, const Duration(seconds: 30));
    });
  });

  group('en el entrenamiento', () {
    testWidgets('ajustar con el descanso en pausa no reanuda la cuenta atrás', (tester) async {
      final exercise = ActiveExercise(exercise: Exercise(id: 'e1', name: 'Sentadilla'), plannedSets: 4, plannedReps: 10);
      await openSession(tester, [exercise], size: const Size(390, 844));

      // Al apuntar una serie arranca el descanso de 3:00
      await tickSet(tester, weight: '60');
      expect(find.text('DESCANSA'), findsOneWidget);
      expect(find.text('3:00'), findsOneWidget);

      // Se pausa: el botón pasa a «Seguir el descanso»
      await tester.tap(find.text('3:00'));
      await tester.pump();
      expect(find.text('EN PAUSA'), findsOneWidget);
      expect(find.byTooltip('Seguir el descanso'), findsOneWidget);

      // «15 segundos menos»: sigue en pausa y el tiempo baja
      await tester.tap(find.text('−15'));
      await tester.pump();
      expect(find.text('EN PAUSA'), findsOneWidget);
      expect(find.text('2:45'), findsOneWidget);
      expect(find.byTooltip('Seguir el descanso'), findsOneWidget);

      // «15 segundos más»: sigue en pausa
      await tester.tap(find.text('+15'));
      await tester.pump();
      expect(find.text('EN PAUSA'), findsOneWidget);
      expect(find.text('3:00'), findsOneWidget);
      expect(find.byTooltip('Seguir el descanso'), findsOneWidget);

      // Se cierra el descanso para no dejar nada en marcha
      await tester.tap(find.text('Saltar'));
      await tester.pump();
    });
  });
}