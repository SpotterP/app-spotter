import 'dart:math' as math;

// Las cuentas de la gráfica de líneas, aparte del dibujo para poder probarlas.

// Marcas "redondas" de un eje: el primer y el último valor del eje (que cubren de min a max) y todas las marcas
typedef NiceTicks = ({List<double> ticks, double min, double max});

// Marcas redondas (de 1, 2 o 5 por una potencia de 10) para un eje entre min y max.
// Si min y max son iguales, abre un poco el rango para que haya eje que dibujar.
NiceTicks niceTicks(num min, num max, {int count = 4}) {
  var low = min.toDouble();
  var high = max.toDouble();

  if (low == high) {
    // Un solo valor (o todos iguales): se abre un rango alrededor
    final gap = low == 0 ? 1.0 : low.abs() * 0.1;
    low -= gap;
    high += gap;
  }

  final rough = (high - low) / count;
  final magnitude = math.pow(10, (math.log(rough) / math.ln10).floor()).toDouble();
  final normalized = rough / magnitude;
  final step = (normalized <= 1 ? 1 : normalized <= 2 ? 2 : normalized <= 5 ? 5 : 10) * magnitude;

  final start = (low / step).floor() * step;
  final end = (high / step).ceil() * step;

  // Cada marca es un número entero de pasos, limpiando el ruido de la coma flotante (3 × 0.1 da 0.30000000000000004)
  final steps = ((end - start) / step).round();
  final ticks = [for (var i = 0; i <= steps; i++) double.parse((start + i * step).toStringAsFixed(10))];

  return (ticks: ticks, min: start, max: end);
}

// El índice del valor de xs más cercano a x. -1 si no hay valores.
int nearestIndex(List<double> xs, double x) {
  var best = -1;
  var bestDistance = double.infinity;

  for (var i = 0; i < xs.length; i++) {
    final distance = (xs[i] - x).abs();
    if (distance < bestDistance) {
      best = i;
      bestDistance = distance;
    }
  }

  return best;
}

// Qué puntos llevan fecha en el eje horizontal, para que las fechas no se pisen: se recorren de izquierda a derecha y
// se pone la fecha de un punto solo si queda al menos minGap píxeles de la anterior.
// El primero siempre lleva fecha, y el último también si no se pisa con la anterior (si se pisaba, se quita la
// anterior, que es menos importante que el extremo). xs son las posiciones de los puntos, de menor a mayor.
List<int> spreadLabels(List<double> xs, double minGap) {
  if (xs.isEmpty) return [];

  final chosen = [0];
  for (var i = 1; i < xs.length - 1; i++) {
    if (xs[i] - xs[chosen.last] >= minGap) chosen.add(i);
  }

  final last = xs.length - 1;
  if (last > 0) {
    // Si el último se pisa con la anterior, se quita la anterior (menos el primero, que siempre sale)
    while (chosen.length > 1 && xs[last] - xs[chosen.last] < minGap) {
      chosen.removeLast();
    }
    if (xs[last] - xs[chosen.last] >= minGap) chosen.add(last);
  }

  return chosen;
}
