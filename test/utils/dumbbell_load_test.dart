import 'package:app_spotter/models/training.dart';
import 'package:app_spotter/models/workout.dart';
import 'package:app_spotter/utils/dumbbell_load.dart';
import 'package:flutter_test/flutter_test.dart';

ActiveExercise _exercise(String name, List<ActiveSet> sets) =>
    ActiveExercise(exercise: Exercise(id: name, name: name))..sets.addAll(sets);

void main() {
  // Los nombres de los ejercicios se eligen según el idioma del móvil
  TestWidgetsFlutterBinding.ensureInitialized();

  test('un disco por ejercicio, de más a menos kilos y sin contar el calentamiento', () {
    final load = DumbbellLoad.fromActive([
      _exercise('Curl', [ActiveSet(reps: 10, weight: 10)]),
      _exercise('Prensa', [ActiveSet(reps: 10, weight: 40, type: 'WARMUP'), ActiveSet(reps: 10, weight: 100)]),
      _exercise('Sin hacer', []),
    ]);

    expect(load.exercises.map((e) => e.name), ['Curl', 'Prensa']);
    expect(load.plates.map((e) => e.name), ['Prensa', 'Curl']);
    expect(load.totalKg, 1100);
    expect(load.totalSets, 2);
    expect(load.plates.first.topWeight, 100);
    expect(load.plateHeight(1000), 1);
    expect(load.plateHeight(100), closeTo(.36 + .64 * .3162, .001));
  });

  test('sin kilos (solo tiempo o peso del cuerpo) no hay discos pero sí series', () {
    final load = DumbbellLoad.fromActive([_exercise('Plancha', [ActiveSet(reps: 30, weight: 0)])]);

    expect(load.plates, isEmpty);
    expect(load.totalKg, 0);
    expect(load.totalSets, 1);
    expect(countedKg(load, 5), 0);
    expect(currentPlate(5, 0), -1);
    expect(loadingSeconds(0), closeTo(1.1, .001));
  });

  test('el contador sube de 0 al total y los discos entran uno tras otro', () {
    final load = DumbbellLoad.fromActive([
      _exercise('A', [ActiveSet(reps: 10, weight: 100)]),
      _exercise('B', [ActiveSet(reps: 10, weight: 50)]),
    ]);

    expect(countedKg(load, 0), 0);
    expect(countedKg(load, loadingSeconds(2)), 1500);
    expect(plateProgress(0, .1, 2), 0);
    expect(plateProgress(0, 1, 2), 1);
    expect(plateProgress(1, .5, 2), 0);
    expect(currentPlate(.9, 2), 1);
    // Con muchos ejercicios la carga no se alarga
    expect(loadingSeconds(20), closeTo(loadingSeconds(10), .001));
  });

  test('compara con un animal', () {
    expect(compareWeight(0), isNull);
    expect(compareWeight(50), isNull);
    expect(compareWeight(80)?.text, 'un canguro');
    expect(compareWeight(1500)?.text, 'un hipopótamo');
    expect(compareWeight(9593)?.text, 'un elefante y medio');
    expect(compareWeight(12000)?.text, 'dos elefantes');
  });
}
