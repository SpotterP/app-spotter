import 'package:app_spotter/models/workout.dart';
import 'package:app_spotter/services/workout_import_parser.dart';
import 'package:flutter_test/flutter_test.dart';

// El parser de importación de entrenamientos en formatos ajenos (tarjeta #261, S2):
// CSV de Hevy, CSV de Strong, CSV de Spotter, CSV/TSV genérico con ; o \t y JSON de
// entrenamientos, con fechas en formatos Hevy ('30 Dec 2025, 10:15') o ISO.
void main() {
  final catalog = [
    Exercise(id: 'ex-sentadilla', name: 'Sentadilla', nameEn: 'Squat', nameCa: 'Sentadilla ca'),
    Exercise(id: 'ex-press', name: 'Press banca', nameEn: 'Bench Press', nameCa: 'Prem de pit'),
    Exercise(id: 'ex-peso', name: 'Peso muerto', nameEn: 'Deadlift', nameCa: 'Esguatarrada'),
  ];

  group('CSV de Spotter (fecha,ejercicio,repeticiones,peso)', () {
    test('una fila por serie, agrupadas por día y ejercicio', () {
      final parsed = WorkoutImportParser.parse(
        'fecha,ejercicio,repeticiones,peso\n'
        '2025-12-30,Sentadilla,8,80\n'
        '2025-12-30,Sentadilla,8,80\n'
        '2025-12-30,Peso muerto,5,100\n',
      );

      expect(parsed.sessions.length, 1);
      final session = parsed.sessions.single;
      expect(session.startedAt, '2025-12-30');
      expect(session.finishedAt, '2025-12-30');
      expect(session.exercises.length, 2);
      expect(session.exercises[0].name, 'Sentadilla');
      expect(session.exercises[0].sets.length, 2);
      expect(session.exercises[0].sets.first.reps, 8);
      expect(session.exercises[0].sets.first.weight, 80.0);
      expect(session.exercises[1].name, 'Peso muerto');
      expect(session.exercises[1].sets.length, 1);
    });
  });

  group('CSV de Hevy', () {
    const header =
        'title,start_time,end_time,description,exercise_title,superset_id,exercise_notes,set_index,set_type,weight_kg,weight_lbs,reps,distance_km,duration_seconds,rpe';

    test('agrupa las series de un entrenamiento, con fecha "30 Dec 2025, 10:15"', () {
      final parsed = WorkoutImportParser.parse(
        '$header\n'
        'Push A,"30 Dec 2025, 10:15","30 Dec 2025, 11:30",,"Press banca",,,1,normal,80,,8,,,8\n'
        'Push A,"30 Dec 2025, 10:15","30 Dec 2025, 11:30",,"Press banca",,,2,normal,80,,8,,,8\n'
        'Push A,"30 Dec 2025, 10:15","30 Dec 2025, 11:30",,"Press inclinado",1,,1,normal,60,,10,,,\n',
      );

      expect(parsed.sessions.length, 1);
      final session = parsed.sessions.single;
      expect(session.startedAt, DateTime(2025, 12, 30, 10, 15).toUtc().toIso8601String());
      expect(session.finishedAt, DateTime(2025, 12, 30, 11, 30).toUtc().toIso8601String());
      expect(session.exercises.length, 2);
      expect(session.exercises[0].name, 'Press banca');
      expect(session.exercises[0].sets.length, 2);
      expect(session.exercises[0].sets.first.reps, 8);
      expect(session.exercises[0].sets.first.weight, 80.0);
      expect(session.exercises[0].sets.first.rpe, 8);
      expect(session.exercises[0].supersetGroup, isNull);
      expect(session.exercises[1].name, 'Press inclinado');
      expect(session.exercises[1].sets.single.reps, 10);
      expect(session.exercises[1].supersetGroup, 1);
    });

    test('convierte weight_lbs a kg y mapea set_type', () {
      final parsed = WorkoutImportParser.parse(
        '$header\n'
        'Push A,"01/02/2026 10:15","01/02/2026 11:00",,"Press banca",,,1,warmup,,45,5,,,7\n'
        'Push A,"01/02/2026 10:15","01/02/2026 11:00",,"Press banca",,,2,drop,,45,5,,,7\n',
      );

      final set = parsed.sessions.single.exercises.single.sets;
      expect(set[0].weight, 20.41); // 45 lbs -> 20.41 kg
      expect(set[0].type, 'WARMUP');
      expect(set[1].type, 'DROPSET');
    });

    test('varios entrenamientos en el mismo archivo son sesiones distintas', () {
      final parsed = WorkoutImportParser.parse(
        '$header\n'
        'Push A,"01/02/2026 10:15","01/02/2026 11:00",,"Press banca",,,1,normal,80,,8,,,\n'
        'Pull A,"02/02/2026 10:15","02/02/2026 11:00",,"Peso muerto",,,1,normal,100,,5,,,\n',
      );

      expect(parsed.sessions.length, 2);
      expect(parsed.sessions[0].exercises.single.name, 'Press banca');
      expect(parsed.sessions[1].exercises.single.name, 'Peso muerto');
    });

    test('las series cronometradas sin repeticiones (duration_seconds) se descartan', () {
      expect(
        () => WorkoutImportParser.parse(
          '$header\n'
          'Push A,"01/02/2026 10:15","01/02/2026 11:00",,Plancha,,,1,normal,,,,60,\n',
        ),
        throwsA(isA<ImportParseException>()),
      );
    });
  });

  group('CSV de Strong', () {
    test('peso en lbs, orden de serie y notas del entrenamiento', () {
      final parsed = WorkoutImportParser.parse(
        'Date,Workout Name,Duration,Exercise Name,Set Order,Weight (lbs),Reps,Notes,Workout Notes,RPE\n'
        '12/30/2025,Push Day,,Bench Press,1,185,5,,Nota del entreno,8\n'
        '12/30/2025,Push Day,,Bench Press,2,185,5,,,8\n'
        '12/30/2025,Push Day,,Incline DB Press,1,60,10,,,8\n',
      );

      final session = parsed.sessions.single;
      expect(session.startedAt, '2025-12-30');
      expect(session.exercises.length, 2);
      expect(session.exercises[0].sets.first.weight, 83.91); // 185 lbs -> 83.91 kg
      expect(session.exercises[0].sets.length, 2);
      expect(session.exercises[1].name, 'Incline DB Press');
      expect(session.note, 'Nota del entreno');
    });

    test('las notas de la fila van a la serie', () {
      final parsed = WorkoutImportParser.parse(
        'Date,Workout Name,Duration,Exercise Name,Set Order,Weight (lbs),Reps,Notes,Workout Notes,RPE\n'
        '12/30/2025,Push Day,,Bench Press,1,60,5,Última serie,,,8\n',
      );

      expect(parsed.sessions.single.exercises.single.sets.single.note, 'Última serie');
    });
  });

  group('CSV genérico con ; o tabulador', () {
    test('separador ; con coma decimal', () {
      final parsed = WorkoutImportParser.parse(
        'fecha;ejercicio;repeticiones;peso\n'
        '2025-12-30;Press banca;8;60,5\n',
      );

      expect(parsed.sessions.single.exercises.single.sets.single.weight, 60.5);
    });

    test('separador tabulador', () {
      final parsed = WorkoutImportParser.parse(
        'fecha\tejercicio\trepeticiones\tpeso\n'
        '2025-12-30\tPress banca\t8\t80\n',
      );

      expect(parsed.sessions.single.exercises.single.sets.single.weight, 80.0);
      expect(parsed.sessions.single.exercises.single.sets.single.reps, 8);
    });
  });

  group('decodificación', () {
    test('ignora la BOM UTF-8', () {
      final parsed = WorkoutImportParser.parse('\uFEFFfecha,ejercicio,repeticiones,peso\n2025-12-30,Sentadilla,8,80\n');

      expect(parsed.sessions.single.exercises.single.name, 'Sentadilla');
    });
  });

  group('JSON de entrenamientos', () {
    test('una lista de entrenamientos con sus ejercicios por nombre', () {
      final text =
          '[{"title":"Pierna","start_time":"2025-12-30T10:00:00.000Z","exercises":[{"title":"Sentadilla","sets":[{"weight_kg":100,"reps":5,"rpe":8,"type":"normal"}]}]}]';

      final parsed = WorkoutImportParser.parse(text);

      expect(parsed.sessions.length, 1);
      expect(parsed.sessions.single.startedAt, '2025-12-30T10:00:00.000Z');
      expect(parsed.sessions.single.exercises.single.name, 'Sentadilla');
      expect(parsed.sessions.single.exercises.single.sets.single.weight, 100.0);
      expect(parsed.sessions.single.exercises.single.sets.single.rpe, 8);
      expect(parsed.sessions.single.exercises.single.sets.single.type, 'NORMAL');
    });

    test('un objeto con la clave workouts', () {
      final text =
          '{"workouts":[{"name":"Torso","start_time":"2026-01-05T09:00:00.000Z","exercises":[{"name":"Press banca","sets":[{"weight":80,"reps":8}]}]}]}';

      final parsed = WorkoutImportParser.parse(text);

      expect(parsed.sessions.single.exercises.single.name, 'Press banca');
      expect(parsed.sessions.single.exercises.single.sets.single.weight, 80.0);
    });

    test('JSON que no es un JSON de entrenamientos se rechaza', () {
      expect(() => WorkoutImportParser.parse('[1,2]'), throwsA(isA<ImportParseException>()));
      expect(() => WorkoutImportParser.parse('{roto'), throwsA(isA<ImportParseException>()));
    });
  });

  group('emparejado con el catálogo', () {
    test('nombre exacto en español, inglés o catalán', () {
      expect(WorkoutImportParser.matchExerciseId('Press banca', catalog), 'ex-press');
      expect(WorkoutImportParser.matchExerciseId('Bench Press', catalog), 'ex-press');
      expect(WorkoutImportParser.matchExerciseId('PREM DE PIT', catalog), 'ex-press');
    });

    test('sin acentos, sin paréntesis y sin mayúsculas', () {
      expect(WorkoutImportParser.matchExerciseId('bench press (barbell)', catalog), 'ex-press');
      expect(WorkoutImportParser.matchExerciseId('press  banca', catalog), 'ex-press');
    });

    test('similitud de tokens para nombres largos', () {
      expect(WorkoutImportParser.matchExerciseId('Press de banca con barra', catalog), 'ex-press');
      expect(WorkoutImportParser.matchExerciseId('Sentadilla trasera', catalog), 'ex-sentadilla');
    });

    test('si no casa nada, devuelve null', () {
      expect(WorkoutImportParser.matchExerciseId('Ejercicio fantasma', catalog), null);
      expect(WorkoutImportParser.matchExerciseId('', catalog), null);
    });

    test('no empareja ejercicios demasiado distintos', () {
      expect(WorkoutImportParser.matchExerciseId('Press inclinado', catalog), null);
    });

    test('un nombre del archivo con acentos casa con uno del catálogo sin acentos', () {
      expect(WorkoutImportParser.matchExerciseId('Ejercicio á', catalog + [Exercise(id: 'ex-a', name: 'Ejercicio a')]), 'ex-a');
    });
  });

  group('archivos que no se pueden leer', () {
    test('texto basura', () {
      expect(() => WorkoutImportParser.parse('esto no es json'), throwsA(isA<ImportParseException>()));
    });

    test('archivo vacío', () {
      expect(() => WorkoutImportParser.parse(''), throwsA(isA<ImportParseException>()));
    });

    test('CSV sin columnas reconocidas', () {
      expect(() => WorkoutImportParser.parse('fecha,peso\n2025-01-01,80'), throwsA(isA<ImportParseException>()));
    });
  });
}