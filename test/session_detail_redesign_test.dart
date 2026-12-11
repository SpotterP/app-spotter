import 'package:app_spotter/models/progress.dart';
import 'package:app_spotter/screens/session_detail_screen.dart';
import 'package:app_spotter/widgets/session_detail_stats.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

TrainingSession _session({String? note, int? rating, DateTime? end, List<SessionExercise>? exercises}) => TrainingSession(
      id: 's1',
      workoutId: null,
      // Un miércoles
      startedAt: DateTime(2026, 12, 9, 10),
      finishedAt: end,
      note: note,
      rating: rating,
      exercises: exercises ??
          [
            SessionExercise(id: 'e1', name: 'Jalón al pecho', sets: [
              SessionSet(reps: 12, weight: 30, type: 'WARMUP'),
              SessionSet(reps: 10, weight: 45),
              SessionSet(reps: 10, weight: 45),
              SessionSet(reps: 8, weight: 45, type: 'FAILURE'),
            ]),
            SessionExercise(id: 'e2', name: 'Remo con barra', sets: [
              SessionSet(reps: 10, weight: 40),
              SessionSet(reps: 10, weight: 40, isRecord: true),
              SessionSet(reps: 10, weight: 40, type: 'DROPSET'),
            ]),
          ],
    );

Widget _detail(TrainingSession session) => MaterialApp(home: SessionDetailScreen(session: session, routineName: 'Espalda y bíceps'));

void main() {
  test('los miles se escriben con punto y los decimales con coma', () {
    expect(formatThousands(5120), '5.120');
    expect(formatThousands(980), '980');
    expect(formatThousands(1234567), '1.234.567');
    expect(formatThousands(62.5), '62,5');
    expect(formatThousands(0), '0');
  });

  testWidgets('título, fecha con la duración y las tres cifras', (tester) async {
    tester.view.physicalSize = const Size(390, 1800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(_detail(_session(rating: 4, end: DateTime(2026, 12, 9, 10, 48))));

    expect(find.text('ESPALDA Y BÍCEPS'), findsOneWidget);
    expect(find.text('Miércoles 9 de diciembre · 48 min'), findsOneWidget);
    expect(find.text('SERIES'), findsOneWidget);
    expect(find.text('VOLUMEN'), findsOneWidget);
    expect(find.text('VALORACIÓN'), findsOneWidget);
    // 6 series sin contar el calentamiento; 45×10×2 + 45×8 + 40×10×3 = 2.460 kg
    expect(find.text('6'), findsOneWidget);
    expect(find.textContaining('2.460'), findsOneWidget);
    expect(find.textContaining('4 de 5'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('sin duración ni valoración (entreno antiguo) no se rompe', (tester) async {
    await tester.pumpWidget(_detail(_session()));

    expect(find.text('Miércoles 9 de diciembre'), findsOneWidget);
    expect(find.textContaining('de 5'), findsNothing);
    expect(find.text('—'), findsOneWidget);
    expect(find.textContaining('Nota:'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('la nota sale con su "Nota:"', (tester) async {
    await tester.pumpWidget(_detail(_session(note: 'Jalón más fácil que la semana pasada.')));

    expect(find.text('Nota:'), findsOneWidget);
    expect(find.text('Jalón más fácil que la semana pasada.'), findsOneWidget);
  });

  testWidgets('las series llevan su número o la marca C, F y D', (tester) async {
    tester.view.physicalSize = const Size(390, 1800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(_detail(_session()));

    expect(find.text('Jalón al pecho'), findsOneWidget);
    expect(find.text('Remo con barra'), findsOneWidget);
    // Calentamiento, fallo y dropset con su letra
    expect(find.text('C'), findsOneWidget);
    expect(find.text('F'), findsOneWidget);
    expect(find.text('D'), findsOneWidget);
    // Las normales se numeran seguidas y sin contar las especiales
    expect(find.text('1'), findsNWidgets(2));
    expect(find.text('2'), findsNWidgets(2));
    expect(find.text('3'), findsNothing);
    expect(find.textContaining('30 kg × 12'), findsOneWidget);
    expect(find.textContaining('45 kg × 8 al fallo'), findsOneWidget);
    expect(find.textContaining('40 kg × 10 dropset'), findsOneWidget);
    expect(find.text('Récord'), findsOneWidget);
    expect(find.text('Normal'), findsNothing);
  });
}
