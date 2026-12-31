import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:app_spotter/models/progress.dart';
import 'package:app_spotter/screens/session_detail_screen.dart';
import 'package:app_spotter/utils/session_stats.dart';

import 'session_detail_rows.dart';

TrainingSession session(String id, DateTime start, {String? workout, List<SessionSet>? sets, DateTime? end}) {
  return TrainingSession(
    id: id,
    workoutId: workout,
    startedAt: start,
    finishedAt: end,
    exercises: [SessionExercise(id: 'e1', name: 'Sentadilla', sets: sets ?? [SessionSet(reps: 10, weight: 50)])],
  );
}

void main() {
  group('volumen y mejor serie', () {
    test('suma repeticiones por peso', () {
      expect(setsVolume([SessionSet(reps: 10, weight: 60), SessionSet(reps: 8, weight: 65)]), 1120);
      expect(setsVolume([]), 0);
    });

    test('la mejor serie es la de más peso y, si empatan, la de más repeticiones', () {
      expect(bestSetIndex([SessionSet(reps: 10, weight: 60), SessionSet(reps: 6, weight: 80), SessionSet(reps: 8, weight: 70)]), 1);
      expect(bestSetIndex([SessionSet(reps: 6, weight: 80), SessionSet(reps: 8, weight: 80)]), 1);
      expect(bestSetIndex([SessionSet(reps: 8, weight: 80), SessionSet(reps: 8, weight: 80)]), 0);
      expect(bestSetIndex([]), -1);
    });
  });

  group('series de calentamiento', () {
    final sets = [
      SessionSet(reps: 10, weight: 100, type: 'WARMUP'),
      SessionSet(reps: 5, weight: 80),
      SessionSet(reps: 8, weight: 60, type: 'FAILURE'),
    ];

    test('el calentamiento no suma al volumen', () {
      expect(setsVolume(sets), 5 * 80 + 8 * 60);
    });

    test('el calentamiento no es la mejor serie aunque pese más', () {
      expect(bestSetIndex(sets), 1);
      expect(bestSetIndex([SessionSet(reps: 10, weight: 40, type: 'WARMUP')]), -1);
    });

    test('una serie sin tipo (entreno antiguo) es normal', () {
      expect(SessionSet(reps: 10, weight: 50).type, 'NORMAL');
      expect(setsVolume([SessionSet(reps: 10, weight: 50)]), 500);
    });
  });

  group('comparación con la última vez', () {
    final lunes = session('1', DateTime(2026, 3, 2, 10), workout: 'pierna', sets: [SessionSet(reps: 10, weight: 60), SessionSet(reps: 8, weight: 70)]);
    final martes = session('2', DateTime(2026, 3, 3, 10), workout: 'pierna', sets: [SessionSet(reps: 10, weight: 50)]);
    final miercoles = session('3', DateTime(2026, 3, 4, 10), workout: 'pierna', sets: [SessionSet(reps: 10, weight: 80)]);
    final otra = session('4', DateTime(2026, 3, 3, 12), workout: 'espalda');
    final todas = [miercoles, otra, lunes, martes];

    test('la anterior es la más reciente de la misma rutina', () {
      expect(previousSession(miercoles, todas)?.id, '2');
      expect(previousSession(martes, todas)?.id, '1');
      expect(previousSession(lunes, todas), isNull);
    });

    test('dice si ha levantado más, menos o es la primera vez', () {
      expect(comparisonText(miercoles, todas), '300 kg más que la última vez');
      expect(comparisonText(martes, todas), '660 kg menos que la última vez');
      expect(comparisonText(lunes, todas), 'Es la primera vez que haces esta rutina');
    });

    test('lo mismo que la última vez', () {
      final igual = session('5', DateTime(2026, 3, 5, 10), workout: 'pierna', sets: [SessionSet(reps: 10, weight: 80)]);
      expect(comparisonText(igual, [...todas, igual]), 'Lo mismo que la última vez');
    });

    test('un entreno libre no se compara', () {
      final libre = session('6', DateTime(2026, 3, 6, 10));
      expect(comparisonText(libre, [libre, lunes]), isNull);
    });
  });

  group('pantalla del detalle', () {
    testWidgets('enseña la fecha con la duración, las cifras y las series', (tester) async {
      final anterior = session('1', DateTime(2026, 12, 1, 10), workout: 'pierna', sets: [SessionSet(reps: 10, weight: 50)]);
      final actual = session(
        '2',
        DateTime(2026, 12, 3, 10),
        end: DateTime(2026, 12, 3, 11, 5),
        workout: 'pierna',
        sets: [SessionSet(reps: 10, weight: 60), SessionSet(reps: 6, weight: 80)],
      );

      await tester.pumpWidget(MaterialApp(home: SessionDetailScreen(session: actual, routineName: 'Pierna', allSessions: [anterior, actual])));

      expect(find.textContaining('3 de diciembre, 65 minutos'), findsOneWidget);
      // Sin valoración ni nota (entreno antiguo) no hay "Cómo te fue"
      expect(find.text('Cómo te fue'), findsNothing);
      expect(find.text('480 kg más que la última vez'), findsNothing);
      expect(find.text('580 kg más que la última vez'), findsOneWidget);
      // El volumen no cuenta el calentamiento: 60×10 + 80×6 = 1.080
      expect(find.textContaining('1.080 kg en 2 series'), findsOneWidget);
      await openExerciseRows(tester);
      expect(find.text('60 kg × 10'), findsOneWidget);
      expect(find.text('80 kg × 6'), findsOneWidget);
    });

    testWidgets('cada serie lleva su letra (C, F) y la normal solo su número', (tester) async {
      final entreno = session('3', DateTime(2026, 12, 3, 10), sets: [
        SessionSet(reps: 10, weight: 40, type: 'WARMUP'),
        SessionSet(reps: 5, weight: 80),
        SessionSet(reps: 8, weight: 85, type: 'FAILURE'),
      ]);

      await tester.pumpWidget(MaterialApp(home: SessionDetailScreen(session: entreno, routineName: 'Pecho', allSessions: [entreno])));

      await openExerciseRows(tester);
      expect(find.text('C'), findsOneWidget);
      expect(find.text('F'), findsOneWidget);
      expect(find.text('40 kg × 10'), findsOneWidget);
      expect(find.text('80 kg × 5'), findsOneWidget);
      expect(find.text('85 kg × 8 al fallo'), findsOneWidget);
      expect(find.text('Normal'), findsNothing);
      // El calentamiento no entra en el total: 5 × 80 + 8 × 85 = 1.080
      expect(find.textContaining('1.080 kg en 2 series'), findsOneWidget);
    });

    testWidgets('un entreno sin rutina se ve sin comparación', (tester) async {
      final libre = session('1', DateTime(2026, 12, 3, 10));

      await tester.pumpWidget(MaterialApp(home: SessionDetailScreen(session: libre, routineName: 'Entrenamiento libre', allSessions: [libre])));

      expect(find.text('ENTRENAMIENTO LIBRE'), findsOneWidget);
      expect(find.textContaining('última vez'), findsNothing);
      expect(find.textContaining('primera vez'), findsNothing);
    });
  });
}
