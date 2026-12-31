import 'dart:math' as math;

import '../models/progress.dart';
import '../models/training.dart';

// Cómo se reparte en la mancuerna lo levantado en un entreno: un disco por ejercicio y por lado,
// más grande cuantos más kilos. El calentamiento no cuenta, igual que en el volumen

// Lo hecho en un ejercicio. Los kilos son 0 si fue solo tiempo o peso del cuerpo
class LiftedExercise {
  final String name;
  final int sets;
  final double kg;
  final double topWeight;

  const LiftedExercise({required this.name, required this.sets, required this.kg, required this.topWeight});
}

class DumbbellLoad {
  // Los ejercicios con alguna serie, en el orden en que se hicieron
  final List<LiftedExercise> exercises;
  // Los que llevan disco, de más a menos kilos: así se carga una barra
  final List<LiftedExercise> plates;

  DumbbellLoad(this.exercises)
      : plates = [...exercises.where((e) => e.kg > 0)]..sort((a, b) => b.kg.compareTo(a.kg));

  factory DumbbellLoad.fromActive(List<ActiveExercise> exercises) => DumbbellLoad([
        for (final e in exercises)
          if (e.sets.isNotEmpty)
            _lifted(e.exercise.displayName(), [for (final s in e.sets) (reps: s.reps, weight: s.weight, type: s.type)]),
      ]);

  factory DumbbellLoad.fromSession(TrainingSession session) => DumbbellLoad([
        for (final e in session.exercises)
          if (e.sets.isNotEmpty)
            _lifted(e.displayName(), [for (final s in e.sets) (reps: s.reps, weight: s.weight.toDouble(), type: s.type)]),
      ]);

  static LiftedExercise _lifted(String name, List<({int reps, double weight, String type})> all) {
    final sets = all.where((s) => s.type != 'WARMUP').toList();
    return LiftedExercise(
      name: name,
      sets: sets.length,
      kg: sets.fold(0, (sum, s) => sum + s.reps * s.weight),
      topWeight: sets.fold(0, (top, s) => math.max(top, s.weight)),
    );
  }

  double get totalKg => plates.fold(0, (sum, e) => sum + e.kg);

  int get totalSets => exercises.fold(0, (sum, e) => sum + e.sets);

  // La altura de un disco respecto al mayor: de 0,36 a 1 según la raíz de sus kilos
  double plateHeight(double kg) {
    final top = plates.isEmpty ? 0.0 : plates.first.kg;
    return top > 0 ? .36 + .64 * math.sqrt(kg / top) : .36;
  }
}

// Los tiempos de la animación, en segundos. Primero una pausa, luego un disco cada "step" y al final la subida
const plateDelay = .35;

double plateStep(int plates) => plates == 0 ? 0 : math.min(.5, 2.2 / plates);

double loadingSeconds(int plates) => plateDelay + plates * plateStep(plates) + .75;

// Por dónde va el disco i en el segundo t: 0 aún fuera, 1 ya puesto
double plateProgress(int i, double t, int plates) {
  final p = (t - plateDelay - i * plateStep(plates)) / (plateStep(plates) * .72);
  if (p <= 0) return 0;
  return p >= 1 ? 1 : p * p;
}

// El disco que está entrando en el segundo t, o -1 si aún no ha empezado
int currentPlate(double t, int plates) {
  if (plates == 0 || t < plateDelay) return -1;
  return math.min(plates - 1, ((t - plateDelay) / plateStep(plates)).floor());
}

// Los kilos que enseña el contador en el segundo t
double countedKg(DumbbellLoad load, double t) {
  final n = load.plates.length;
  if (t >= plateDelay + n * plateStep(n)) return load.totalKg;
  final i = currentPlate(t, n);
  if (i < 0) return 0;
  final part = ((t - plateDelay - i * plateStep(n)) / (plateStep(n) * .8)).clamp(0.0, 1.0);
  return load.plates.take(i).fold<double>(0, (sum, e) => sum + e.kg) + load.plates[i].kg * part;
}

// Con qué animal se compara lo levantado (pesos medios redondeados). null si no llega ni a un canguro
enum WeightAnimal {
  kangaroo('canguro', 'canguros', 85),
  tiger('tigre', 'tigres', 200),
  hippo('hipopótamo', 'hipopótamos', 1500),
  elephant('elefante', 'elefantes', 6000);

  final String one;
  final String many;
  final int kg;

  const WeightAnimal(this.one, this.many, this.kg);
}

({WeightAnimal animal, String text})? compareWeight(num kg) {
  WeightAnimal? animal;
  for (final a in WeightAnimal.values) {
    if (kg >= a.kg * .9) animal = a;
  }
  if (animal == null) return null;

  final times = kg / animal.kg;
  final whole = (times + .12).floor();
  final half = times - whole > .36 && times - whole < .88;
  const words = ['', '', 'dos', 'tres', 'cuatro', 'cinco', 'seis', 'siete', 'ocho', 'nueve', 'diez'];
  final text = whole < 1
      ? 'casi un ${animal.one}'
      : whole == 1
          ? 'un ${animal.one}${half ? ' y medio' : ''}'
          : '${whole < 11 ? words[whole] : whole} ${animal.many}${half && whole < 5 ? ' y medio' : ''}';
  return (animal: animal, text: text);
}
