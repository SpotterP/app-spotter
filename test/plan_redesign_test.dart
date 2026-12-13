import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:app_spotter/models/body_muscles.dart';
import 'package:app_spotter/models/workout.dart';
import 'package:app_spotter/widgets/plan_routine_card.dart';
import 'package:app_spotter/widgets/trained_month.dart';

Widget host(Widget child) => MaterialApp(home: Scaffold(body: SingleChildScrollView(child: child)));

void main() {
  group('TrainedMonth tres cifras', () {
    test('restDaysInMonth cuenta los días pasados sin entreno', () {
      final month = DateTime(2026, 12);
      final today = DateTime(2026, 12, 10);
      final trained = {'2026-12-01', '2026-12-03', '2026-12-05', '2026-12-08'};
      expect(restDaysInMonth(month, trained, today), 6);
      // Mes futuro -> 0 días de descanso
      expect(restDaysInMonth(DateTime(2027, 1), trained, today), 0);
      // Mes pasado -> todos los días del mes sin entreno (noviembre tiene 30)
      expect(restDaysInMonth(DateTime(2026, 11), {'2026-11-02'}, today), 29);
    });

    testWidgets('muestra ENTRENOS, RACHA y DESCANSO', (tester) async {
      await tester.pumpWidget(host(TrainedMonth(
        month: DateTime(2026, 12),
        trainedDays: const {'2026-12-01', '2026-12-03', '2026-12-05'},
        today: DateTime(2026, 12, 10),
        weeklyStreak: 3,
        onPrevious: () {},
        onNext: () {},
      )));

      expect(find.text('ENTRENOS'), findsOneWidget);
      expect(find.text('RACHA'), findsOneWidget);
      expect(find.text('DESCANSO'), findsOneWidget);
      expect(find.text('3 sem', findRichText: true), findsOneWidget);
      expect(find.text('7 días', findRichText: true), findsOneWidget);
    });
  });

  group('PlanRoutineCard duración y músculos', () {
    test('estimatedRoutineMinutes redondea 3 min/serie a múltiplos de 5', () {
      final w = Workout(
        id: 'w1',
        name: 'Pierna',
        days: ['THURSDAY'],
        exercises: [
          WorkoutExercise(exercise: Exercise(id: 'e1', name: 'Sentadilla', category: 'LEGS', muscle: 'Cuádriceps'), sets: 10, reps: 10),
          WorkoutExercise(exercise: Exercise(id: 'e2', name: 'Peso muerto', category: 'LEGS', muscle: 'Glúteos'), sets: 10, reps: 10),
        ],
      );
      expect(estimatedRoutineMinutes(w), 60);
    });

    testWidgets('muestra duración aproximada y chips de músculo con caída a grupo', (tester) async {
      final w = Workout(
        id: 'w1',
        name: 'Pierna',
        days: ['THURSDAY'],
        exercises: [
          WorkoutExercise(exercise: Exercise(id: 'e1', name: 'Sentadilla', category: 'LEGS', muscle: 'Cuádriceps'), sets: 10, reps: 10),
          WorkoutExercise(exercise: Exercise(id: 'e2', name: 'Prensa', category: 'LEGS', muscle: 'Glúteos'), sets: 8, reps: 12),
          WorkoutExercise(exercise: Exercise(id: 'e3', name: 'Remo', category: 'BACK'), sets: 2, reps: 10),
        ],
      );

      await tester.pumpWidget(host(PlanRoutineCard(
        workout: w,
        onStart: () {},
        onEdit: () {},
        onDelete: () {},
        onToggleDay: (_) {},
      )));

      expect(find.text('3 ejercicios · 20 series · ~60 min'), findsOneWidget);
      expect(find.text('Cuádriceps'), findsOneWidget);
      expect(find.text('Glúteos'), findsOneWidget);
      expect(find.text('Espalda'), findsOneWidget);
    });

    test('muscleLevels y routineMuscles normalizan categorías en minúsculas', () {
      expect(muscleLevels({'legs': 3})['QUADS'], 3);
      final w = Workout(
        id: 'w2',
        name: 'Cardio',
        days: [],
        exercises: [WorkoutExercise(exercise: Exercise(id: 'e1', name: 'Bici', category: 'cardio'), sets: 3, reps: 10)],
      );
      expect(routineMuscles(w), ['Cardio']);
    });
  });
}
