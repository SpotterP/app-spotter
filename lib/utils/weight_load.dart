import 'dart:math' as math;

import '../models/progress.dart';
import 'equipment.dart';

// Los pesos que existen de verdad en el gimnasio
const dumbbellRack = <double>[1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 12, 14, 16, 18, 20, 22, 24, 26, 28, 30, 32, 34, 36, 38, 40, 42, 44, 46, 48, 50];
const plateSizes = <double>[25, 20, 15, 10, 5, 2.5, 1.25];
const barWeights = <double>[20, 15, 10];
const stackStep = 5.0;
const smallWeight = 2.5;
const maxLoad = 500.0;

// Peso desde el que se empieza a sumar cuando nunca se ha hecho el ejercicio. No se apunta solo
double startWeight(Equipment? equipment) => switch (equipment) {
      Equipment.barbell || Equipment.plateMachine => 20,
      Equipment.dumbbell => 5,
      Equipment.stack || Equipment.cable => 10,
      Equipment.bodyweight => 0,
      null => 0,
    };

// El peso como se enseña, con coma: 57,5
String kilos(num weight) => formatWeight(weight).replaceAll('.', ',');

// El siguiente peso que existe: otra mancuerna del perchero o 2,5 kg más o menos.
// Sin peso todavía, se parte del peso de inicio del material
double nextWeight(Equipment? equipment, double? weight, int direction) {
  if (weight == null) return startWeight(equipment);

  if (equipment == Equipment.dumbbell) {
    final next = direction > 0 ? dumbbellRack.where((w) => w > weight).firstOrNull : dumbbellRack.where((w) => w < weight).lastOrNull;
    if (next != null) return next;
    return math.min(maxLoad, math.max(1, weight + direction));
  }
  return (weight + direction * smallWeight).clamp(0, maxLoad).toDouble();
}

double _sum(List<double> values) => values.fold(0, (a, b) => a + b);

bool loadsPlates(Equipment? equipment) =>
    equipment == Equipment.barbell || equipment == Equipment.plateMachine || equipment == Equipment.bodyweight;

double _base(Equipment equipment, double bar) => equipment == Equipment.barbell ? bar : 0;

// En la barra y la máquina los discos van a los dos lados; el lastre cuelga de un sitio
int _sides(Equipment equipment) => equipment == Equipment.bodyweight ? 1 : 2;

// Los discos de cada lado
class PlateLoad {
  final List<double> plates;
  // Lo que pesa sin discos (la barra)
  final double base;
  final int sides;
  // Kilos por lado que no salen con los discos que hay
  final double missing;
  // El peso es menor que la barra sola
  final bool lighter;

  const PlateLoad({required this.plates, required this.base, required this.sides, this.missing = 0, this.lighter = false});
}

// Qué discos van a cada lado. Si la persona los ha puesto a mano y siguen cuadrando, se respetan; si no, primero los grandes
PlateLoad platesFor(Equipment equipment, double weight, {double bar = 20, List<double>? chosen}) {
  final base = _base(equipment, bar);
  final sides = _sides(equipment);
  final target = (weight - base) / sides;
  if (chosen != null && (_sum(chosen) - target).abs() < 0.01) return PlateLoad(plates: chosen, base: base, sides: sides);

  var rest = target;
  final plates = <double>[];
  for (final plate in plateSizes) {
    while (rest >= plate - 1e-6) {
      plates.add(plate);
      rest -= plate;
    }
  }
  return PlateLoad(plates: plates, base: base, sides: sides, missing: math.max(0, (rest * 100).round() / 100), lighter: target < 0);
}

// El peso total que suman unos discos
double weightWithPlates(Equipment equipment, List<double> plates, {double bar = 20}) => _base(equipment, bar) + _sides(equipment) * _sum(plates);

// Una serie en pocas palabras: "57,5 kg × 10", "+5 kg × 8" con lastre, "12 reps" o "45 s"
String setSummary(Equipment? equipment, TimeUnit? time, double? weight, int? reps) {
  final count = reps == null ? '–' : '$reps';
  if (time != null) return '$count ${time == TimeUnit.seconds ? 's' : 'min'}';
  if (equipment == Equipment.bodyweight) {
    return weight == null || weight == 0 ? '$count ${reps == 1 ? 'rep' : 'reps'}' : '+${kilos(weight)} kg × $count';
  }
  return '${weight == null ? '–' : kilos(weight)} kg × $count';
}

// "15 + 2,5 + 1,25" (con tres o más iguales, "3 × 20")
String platesLabel(List<double> plates) => [
      for (final size in plates.toSet())
        () {
          final count = plates.where((p) => p == size).length;
          return count > 2 ? '$count × ${kilos(size)}' : List.filled(count, kilos(size)).join(' + ');
        }(),
    ].join(' + ');

// Las placas enteras de una máquina y lo que se añade con la pesa pequeña
({double pin, double extra}) stackLoad(double weight) {
  final pin = (weight / stackStep).floor() * stackStep;
  return (pin: pin, extra: weight - pin);
}

// Lo que hay que preparar para una serie: la frase y un detalle
({String title, String detail}) loadSummary(
  Equipment equipment,
  double weight, {
  double bar = 20,
  List<double>? chosen,
  double? height,
  double? lastHeight,
}) {
  // La altura del asiento o la polea: la de hoy o, si no se ha apuntado, la de la última vez
  String? setting(String name) {
    if (height != null) return '$name en el ${kilos(height)}';
    return lastHeight == null ? null : '$name en el ${kilos(lastHeight)} la última vez';
  }

  switch (equipment) {
    case Equipment.barbell:
    case Equipment.plateMachine:
      final load = platesFor(equipment, weight, bar: bar, chosen: chosen);
      final barbell = equipment == Equipment.barbell;
      final title = load.lighter
          ? 'Pesa menos que la barra'
          : load.plates.isNotEmpty
              ? '${platesLabel(load.plates)} por lado'
              : (barbell ? 'Solo la barra' : 'Sin discos');
      final detail = load.missing > 0
          ? 'No sale justo: sobran ${kilos(load.missing * load.sides)} kg'
          : barbell
              ? 'Barra de ${kilos(bar)} kg'
              : setting('Asiento') ?? 'Sin contar el carro';
      return (title: title, detail: detail);
    case Equipment.dumbbell:
      return (title: 'Una en cada mano', detail: '${kilos(weight * 2)} kg entre las dos');
    case Equipment.bodyweight:
      return weight > 0
          ? (title: '${kilos(weight)} kg colgados', detail: 'Además de tu peso')
          : (title: 'Con tu propio peso', detail: 'Toca si te cuelgas lastre');
    case Equipment.stack:
    case Equipment.cable:
      final load = stackLoad(weight);
      final stack = equipment == Equipment.stack;
      final title = load.pin > 0
          ? 'Pasador en ${kilos(load.pin)}${load.extra > 0 ? ' y ${kilos(load.extra)} más' : ''}'
          : (load.extra > 0 ? 'Solo ${kilos(load.extra)} kg sueltos' : 'Sin placas');
      final detail = setting(stack ? 'Asiento' : 'Polea') ?? 'Toca para apuntar ${stack ? 'el asiento' : 'la altura'}';
      return (title: title, detail: detail);
  }
}

// En el descanso: qué hay que cambiar respecto a la serie que se acaba de hacer
String loadChange(Equipment equipment, double previous, double weight) {
  final diff = weight - previous;
  if (diff == 0) return equipment == Equipment.bodyweight && weight == 0 ? '' : 'Con lo mismo';

  return switch (equipment) {
    Equipment.barbell || Equipment.plateMachine => '${diff > 0 ? 'Añade' : 'Quita'} ${kilos(diff.abs() / 2)} por lado',
    Equipment.dumbbell => 'Coge las de ${kilos(weight)}',
    Equipment.bodyweight => '${kilos(weight)} kg de lastre',
    Equipment.stack || Equipment.cable => 'Mueve el pasador a ${kilos(weight)}',
  };
}
