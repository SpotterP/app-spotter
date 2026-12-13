import '../widgets/line_chart.dart';

// Un peso corporal que el usuario ha apuntado (GET y POST /users/me/body-weights)
class BodyWeight {
  final String id;
  final double weightKg;
  // El día del pesaje (AAAA-MM-DD)
  final String date;

  BodyWeight({required this.id, required this.weightKg, required this.date});

  factory BodyWeight.fromJson(Map<String, dynamic> json) {
    return BodyWeight(
        id: json['_id'] ?? '',
        weightKg: (json['weightKg'] as num? ?? 0).toDouble(),
        date: json['date'] ?? '');
  }

  // El día como fecha. Se lee como día local (sin hora ni zona), para que 2026-12-02 sea siempre el 2 de diciembre
  DateTime get day => DateTime.parse(date);
}

// Los puntos de la gráfica: del peso más viejo al más nuevo (la API los manda al revés).
// Si hay dos pesos el mismo día, salen los dos
List<ChartPoint> bodyWeightPoints(List<BodyWeight> weights) {
  final ordered = [...weights]..sort((a, b) => a.date.compareTo(b.date));

  return [for (final w in ordered) ChartPoint(date: w.day, value: w.weightKg)];
}
