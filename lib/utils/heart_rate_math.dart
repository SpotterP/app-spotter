import 'dart:math';

// El color medio de un fotograma de la cámara (de 0 a 255) y en qué momento llegó, en segundos
typedef PulseFrame = ({double time, double red, double green, double blue});

// Toda la luz del fotograma. Con cada latido llega más sangre al dedo y la luz cambia un poco
double frameLight(PulseFrame frame) => frame.red + frame.green + frame.blue;

// Con el dedo tapando la cámara y el flash encendido se ve todo rojo
bool isFingerOn(PulseFrame frame) =>
    frame.red > 50 && frame.red > frame.green * 1.5 && frame.red > frame.blue * 1.5;

// Las pulsaciones que se buscan. La API acepta de 30 a 220
const _minBpm = 40;
const _maxBpm = 220;

// La luz se pasa a 30 valores por segundo, porque la cámara no va siempre al mismo ritmo
const _rate = 30;

// Saca las pulsaciones por minuto de los fotogramas, o null si la señal no es fiable.
// También se mira cada mitad por separado: si no dicen casi lo mismo, no vale
int? heartRateFrom(List<PulseFrame> frames) {
  if (frames.length < 2) return null;
  final values = _onlyPulse(_evenly(frames));
  final half = values.length ~/ 2;

  final bpm = _bpm(values);
  final first = _bpm(values.sublist(0, half));
  final last = _bpm(values.sublist(half));
  if (bpm == null || first == null || last == null) return null;
  if ((first - last).abs() > bpm * 0.1 || bpm.round() > _maxBpm) return null;

  return bpm.round();
}

// Rellena entre fotograma y fotograma para tener 30 valores por segundo justos
List<double> _evenly(List<PulseFrame> frames) {
  final values = <double>[];
  var i = 1;
  for (var n = 0;; n++) {
    final time = frames.first.time + n / _rate;
    if (time > frames.last.time) return values;
    while (frames[i].time < time) {
      i++;
    }
    final a = frames[i - 1], b = frames[i];
    final part = b.time == a.time ? 0.0 : (time - a.time) / (b.time - a.time);
    values.add(frameLight(a) + (frameLight(b) - frameLight(a)) * part);
  }
}

// Quita el ruido (media corta) y los cambios lentos de luz (media larga): queda solo el latido
List<double> _onlyPulse(List<double> values) =>
    [for (var i = 0; i < values.length; i++) _average(values, i, 2) - _average(values, i, _rate * 3 ~/ 4)];

// La media de un valor y los que tiene a cada lado
double _average(List<double> values, int index, int side) {
  final near = values.sublist(max(0, index - side), min(values.length, index + side + 1));
  return near.reduce((a, b) => a + b) / near.length;
}

// Busca cada cuánto se repite la señal: se compara con ella misma desplazada, y el desplazamiento
// en el que más se parece es lo que dura un latido
double? _bpm(List<double> values) {
  const shortest = _rate * 60 ~/ _maxBpm;
  const longest = _rate * 60 ~/ _minBpm;
  if (values.length < longest * 3) return null;

  final scores = [for (var shift = 0; shift <= longest + 1; shift++) _likeness(values, shift)];
  final peaks = [
    for (var shift = shortest; shift <= longest; shift++)
      if (scores[shift] > scores[shift - 1] && scores[shift] >= scores[shift + 1]) shift
  ];
  if (peaks.isEmpty) return null;

  // Si se parece poco, no hay un latido claro
  final best = peaks.map((shift) => scores[shift]).reduce(max);
  if (best < 0.6) return null;

  // A los 2 o 3 latidos también se parece: vale el primero que se parezca casi tanto como el mejor
  final beat = peaks.firstWhere((shift) => scores[shift] > best * 0.85);

  // El máximo de verdad puede caer entre dos valores: se afina con los de al lado
  final before = scores[beat - 1], after = scores[beat + 1];
  final exact = beat + (before - after) / (2 * (before - 2 * scores[beat] + after));
  return 60 * _rate / exact;
}

// Cuánto se parece la señal a ella misma desplazada: 1 es igual y 0 es nada
double _likeness(List<double> values, int shift) {
  var product = 0.0, a = 0.0, b = 0.0;
  for (var i = shift; i < values.length; i++) {
    product += values[i] * values[i - shift];
    a += values[i] * values[i];
    b += values[i - shift] * values[i - shift];
  }
  return a == 0 || b == 0 ? 0 : product / sqrt(a * b);
}
