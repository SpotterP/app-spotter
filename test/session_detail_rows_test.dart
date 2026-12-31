import 'package:app_spotter/models/progress.dart';
import 'package:app_spotter/screens/session_detail_screen.dart';
import 'package:app_spotter/models/body_muscles.dart';
import 'package:app_spotter/widgets/finish/muscle_thumb.dart';
import 'package:app_spotter/widgets/session_detail_exercise.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('el resumen de la fila junta las repeticiones si pesan lo mismo', () {
    expect(setsSummary([SessionSet(reps: 10, weight: 62.5), SessionSet(reps: 8, weight: 62.5)]), '62,5 kg × 10, 8');
    expect(setsSummary([SessionSet(reps: 10, weight: 60), SessionSet(reps: 6, weight: 82.5)]), '60 × 10, 82,5 × 6');
    expect(setsSummary([SessionSet(reps: 12, weight: 0)]), '12 repeticiones');
    expect(setsSummary([SessionSet(reps: 1, weight: 0)]), '1 repetición');
    expect(setsSummary([]), 'Sin series');
  });

  test('el calentamiento solo sale en el resumen si no hay otra cosa', () {
    final warmup = SessionSet(reps: 15, weight: 20, type: 'WARMUP');

    expect(setsSummary([warmup, SessionSet(reps: 10, weight: 60)]), '60 kg × 10');
    expect(setsSummary([warmup]), '20 kg × 15');
  });

  test('la miniatura reconoce los nombres del catálogo y los de la figura', () {
    expect(figureMuscles('pectorals'), ['UPPER_CHEST', 'LOWER_CHEST']);
    expect(figureMuscles(' Dorsal ancho '), ['LATS']);
    expect(figureMuscles('cardio'), isEmpty);
    expect(figureMuscles(null), isEmpty);
    // Y su nombre en español
    expect(muscleName('quads'), 'Cuádriceps');
    expect(muscleName('Dorsal ancho'), 'Dorsal ancho');
    expect(muscleName('  '), isNull);
  });

  testWidgets('cada fila se abre y se cierra por su cuenta, aunque el ejercicio se repita', (tester) async {
    final squat = SessionExercise(id: 'e1', name: 'Sentadilla', category: 'LEGS', height: 3, sets: [SessionSet(reps: 10, weight: 60)]);
    await tester.pumpWidget(MaterialApp(
      home: SessionDetailScreen(
        session: TrainingSession(id: 's1', workoutId: null, startedAt: DateTime(2026, 12, 9), exercises: [squat, squat]),
        routineName: 'Pierna',
      ),
    ));
    await tester.pumpAndSettle();

    expect(find.byType(MuscleThumb), findsNWidgets(2));
    expect(find.textContaining('Altura de la máquina'), findsNothing);

    await tester.tap(find.text('Sentadilla').first);
    await tester.pumpAndSettle();
    expect(find.text('Altura de la máquina: 3'), findsOneWidget);

    await tester.tap(find.text('Sentadilla').first);
    await tester.pumpAndSettle();
    expect(find.textContaining('Altura de la máquina'), findsNothing);
  });
}
