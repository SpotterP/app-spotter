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

  // El que viene después del que toca, tal como lo elegiría current al apuntar la serie siguiente
  group('el siguiente ejercicio', () {
    ActiveExercise exercise(String name, int target, {int? group}) =>
        ActiveExercise(exercise: Exercise(id: name, name: name), plannedSets: target, plannedReps: 10, supersetGroup: group);

    void addSets(ActiveExercise exercise, int n) {
      for (var i = 0; i < n; i++) {
        exercise.sets.add(ActiveSet(reps: 10, weight: 60));
      }
    }

    String? name(ActiveExercise? exercise) => exercise?.exercise.name;

    test('un ejercicio suelto: el siguiente pendiente en orden, saltando los hechos', () {
      final squat = exercise('Sentadilla', 4);
      final deadlift = exercise('Peso muerto', 3);
      final lunges = exercise('Zancadas', 3);
      addSets(deadlift, 3);

      final progress = TrainingProgress([squat, deadlift, lunges]);
      expect(name(progress.current), 'Sentadilla');
      expect(name(progress.next), 'Zancadas');
    });

    test('el último pendiente no tiene siguiente, y con todo hecho tampoco', () {
      final squat = exercise('Sentadilla', 4);
      final lunges = exercise('Zancadas', 3);
      addSets(squat, 4);

      final progress = TrainingProgress([squat, lunges]);
      expect(name(progress.current), 'Zancadas');
      expect(progress.next, isNull);

      addSets(lunges, 3);
      final done = TrainingProgress([squat, lunges]);
      expect(done.current, isNull);
      expect(done.next, isNull);
    });

    test('en una superserie de dos se alterna y el siguiente nunca es el que ya toca', () {
      final squat = exercise('Sentadilla', 3, group: 1);
      final deadlift = exercise('Peso muerto', 3, group: 1);
      final progress = TrainingProgress([squat, deadlift]);

      expect(name(progress.current), 'Sentadilla');
      expect(name(progress.next), 'Peso muerto');

      addSets(squat, 1);
      expect(name(progress.current), 'Peso muerto');
      expect(name(progress.next), 'Sentadilla');
    });

    test('en una superserie de tres se alterna en orden', () {
      final press = exercise('Press banca', 3, group: 1);
      final row = exercise('Remo', 3, group: 1);
      final overhead = exercise('Press militar', 3, group: 1);
      final progress = TrainingProgress([press, row, overhead]);

      expect(name(progress.current), 'Press banca');
      expect(name(progress.next), 'Remo');

      addSets(press, 1);
      expect(name(progress.current), 'Remo');
      expect(name(progress.next), 'Press militar');

      addSets(row, 1);
      expect(name(progress.current), 'Press militar');
      expect(name(progress.next), 'Press banca');

      addSets(overhead, 1);
      expect(name(progress.current), 'Press banca');
      expect(name(progress.next), 'Remo');
    });

    test('con series desiguales dentro del grupo manda el que va por detrás', () {
      final squat = exercise('Sentadilla', 4, group: 1);
      final deadlift = exercise('Peso muerto', 3, group: 1);
      final progress = TrainingProgress([squat, deadlift]);

      // Dos series de sentadilla y una de peso muerto: toca el peso muerto y detrás vuelve la sentadilla
      addSets(squat, 2);
      addSets(deadlift, 1);
      expect(name(progress.current), 'Peso muerto');
      expect(name(progress.next), 'Sentadilla');
    });

    test('si en la superserie solo queda pendiente el actual, el siguiente está fuera del grupo', () {
      final squat = exercise('Sentadilla', 3, group: 1);
      final deadlift = exercise('Peso muerto', 2, group: 1);
      final lunges = exercise('Zancadas', 3);

      // El peso muerto ya está hecho y a la sentadilla le queda una serie
      addSets(squat, 2);
      addSets(deadlift, 2);
      final progress = TrainingProgress([squat, deadlift, lunges]);

      expect(name(progress.current), 'Sentadilla');
      expect(name(progress.next), 'Zancadas');
    });

    test('si la superserie es lo último que queda, no hay siguiente', () {
      final squat = exercise('Sentadilla', 3, group: 1);
      final deadlift = exercise('Peso muerto', 2, group: 1);

      addSets(squat, 3);
      addSets(deadlift, 1);
      final progress = TrainingProgress([squat, deadlift]);

      expect(name(progress.current), 'Peso muerto');
      expect(progress.next, isNull);
    });

    test('con el actual por detrás en el grupo, el siguiente es otro del grupo y no de fuera', () {
      final squat = exercise('Sentadilla', 3, group: 1);
      final deadlift = exercise('Peso muerto', 3, group: 1);
      final lunges = exercise('Zancadas', 3);

      // Desde la rutina completa se pueden adelantar series: sentadilla 0 de 3 y peso muerto 2 de 3
      addSets(deadlift, 2);
      final progress = TrainingProgress([squat, deadlift, lunges]);

      expect(name(progress.current), 'Sentadilla');
      expect(name(progress.next), 'Peso muerto');
    });

    test('aunque no quede nada fuera del grupo, el siguiente es el otro de la superserie', () {
      final squat = exercise('Sentadilla', 3, group: 1);
      final deadlift = exercise('Peso muerto', 3, group: 1);
      addSets(deadlift, 2);
      final progress = TrainingProgress([squat, deadlift]);

      expect(name(progress.current), 'Sentadilla');
      expect(name(progress.next), 'Peso muerto');
    });

    test('desde un ejercicio suelto la superserie empieza por el que menos series lleva', () {
      final lunges = exercise('Zancadas', 3);
      final press = exercise('Press banca', 3, group: 1);
      final row = exercise('Remo', 3, group: 1);
      addSets(press, 1);
      final progress = TrainingProgress([lunges, press, row]);

      expect(name(progress.current), 'Zancadas');
      expect(name(progress.next), 'Remo');
    });

    test('compara por identidad: una rutina puede repetir el mismo ejercicio', () {
      final first = exercise('Sentadilla', 3);
      final second = exercise('Sentadilla', 3);
      final progress = TrainingProgress([first, second]);

      expect(progress.next, same(second));
    });

    test('mirar el siguiente no apunta ninguna serie', () {
      final squat = exercise('Sentadilla', 3, group: 1);
      final deadlift = exercise('Peso muerto', 3, group: 1);
      addSets(squat, 1);
      final progress = TrainingProgress([squat, deadlift]);

      expect(progress.next, same(squat));
      expect(squat.sets.length, 1);
      expect(deadlift.sets.length, 0);
    });
  });
}
