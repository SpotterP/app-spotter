import 'package:flutter_test/flutter_test.dart';
import 'package:app_spotter/models/training.dart';
import 'package:app_spotter/models/workout.dart';

// Tests sencillos de los datos del entrenamiento en curso
void main() {
  test('weekDays va de lunes a domingo con las claves de la API', () {
    expect(weekDays.length, 7);
    expect(weekDays.first, ('MONDAY', 'Lunes'));
    expect(weekDays.last, ('SUNDAY', 'Domingo'));
  });

  test('un ejercicio en curso empieza sin series y guarda lo previsto', () {
    final exercise = ActiveExercise(exercise: Exercise(id: 'e1', name: 'Sentadilla'), plannedSets: 4, plannedReps: 10);

    expect(exercise.sets, isEmpty);
    expect(exercise.plannedSets, 4);

    exercise.sets.add(ActiveSet(reps: 10, weight: 60));
    expect(exercise.sets.length, 1);
  });

  group('cómo va el entrenamiento', () {
    // La rutina Pierna: sentadilla 4×10, peso muerto 3×8 y zancadas 3×12
    List<ActiveExercise> pierna() => [
          ActiveExercise(exercise: Exercise(id: 'e1', name: 'Sentadilla', category: 'LEGS'), plannedSets: 4, plannedReps: 10),
          ActiveExercise(exercise: Exercise(id: 'e2', name: 'Peso muerto', category: 'BACK'), plannedSets: 3, plannedReps: 8),
          ActiveExercise(exercise: Exercise(id: 'e3', name: 'Zancadas', category: 'LEGS'), plannedSets: 3, plannedReps: 12),
        ];

    void addSets(ActiveExercise exercise, int n) {
      for (var i = 0; i < n; i++) {
        exercise.sets.add(ActiveSet(reps: 10, weight: 60));
      }
    }

    test('al empezar toca el primero y no hay nada hecho', () {
      final progress = TrainingProgress(pierna());

      expect(progress.current!.exercise.name, 'Sentadilla');
      expect(progress.doneSets, 0);
      expect(progress.plannedSets, 10);
      expect(progress.pending.length, 3);
      expect(progress.setsByCategory, isEmpty);
    });

    test('dos series de la sentadilla: 2 de 4 en ella y 2 de 10 en total, y sigue tocando', () {
      final exercises = pierna();
      addSets(exercises[0], 2);
      final progress = TrainingProgress(exercises);

      expect(exercises[0].sets.length, 2);
      expect(exercises[0].isDone, isFalse);
      expect(progress.doneSets, 2);
      expect(progress.plannedSets, 10);
      expect(progress.current, same(exercises[0]));
    });

    test('con las 4 series la sentadilla queda hecha y toca el peso muerto', () {
      final exercises = pierna();
      addSets(exercises[0], 4);
      final progress = TrainingProgress(exercises);

      expect(exercises[0].isDone, isTrue);
      expect(progress.current, same(exercises[1]));
      expect(progress.doneExercises, 1);
    });

    test('con la sentadilla y el peso muerto hechos solo quedan las zancadas', () {
      final exercises = pierna();
      addSets(exercises[0], 4);
      addSets(exercises[1], 3);
      final progress = TrainingProgress(exercises);

      expect(progress.pending.map((e) => e.exercise.name), ['Zancadas']);
      expect(progress.current, same(exercises[2]));
    });

    test('con todo hecho no toca ninguno y las series de más también cuentan', () {
      final exercises = pierna();
      addSets(exercises[0], 5);
      addSets(exercises[1], 3);
      addSets(exercises[2], 3);
      final progress = TrainingProgress(exercises);

      expect(progress.current, isNull);
      expect(progress.pending, isEmpty);
      expect(progress.doneSets, 11);
    });

    test('un ejercicio añadido sobre la marcha está hecho con una serie y cuenta lo que lleva como previsto', () {
      final free = ActiveExercise(exercise: Exercise(id: 'e9', name: 'Plancha', category: 'CORE'));
      expect(free.isDone, isFalse);
      expect(free.targetSets, 0);

      addSets(free, 2);
      expect(free.isDone, isTrue);
      expect(free.targetSets, 2);
    });

    test('series por grupo: la sentadilla y las zancadas suman en pierna', () {
      final exercises = pierna();
      addSets(exercises[0], 4);
      addSets(exercises[1], 1);
      addSets(exercises[2], 2);

      expect(TrainingProgress(exercises).setsByCategory, {'LEGS': 6, 'BACK': 1});
    });

    test('un ejercicio sin categoría no colorea nada', () {
      final exercise = ActiveExercise(exercise: Exercise(id: 'e1', name: 'Sin grupo'));
      addSets(exercise, 3);

      expect(TrainingProgress([exercise]).setsByCategory, isEmpty);
    });

    test('tono por grupo en el entrenamiento: 1, 3, 6 y 9 series', () {
      expect(sessionIntensityLevel(0), 0);
      expect(sessionIntensityLevel(1), 1);
      expect(sessionIntensityLevel(2), 1);
      expect(sessionIntensityLevel(3), 2);
      expect(sessionIntensityLevel(5), 2);
      expect(sessionIntensityLevel(6), 3);
      expect(sessionIntensityLevel(8), 3);
      expect(sessionIntensityLevel(9), 4);
      expect(sessionIntensityLevel(20), 4);
    });

    test('el tono de cada grupo sale de sus series', () {
      final exercises = pierna();
      addSets(exercises[0], 4);
      addSets(exercises[1], 1);

      expect(TrainingProgress(exercises).levelByCategory, {'LEGS': 2, 'BACK': 1});
    });
  });
}
