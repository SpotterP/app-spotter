import '../widgets/line_chart.dart';

// Las medidas que se pueden apuntar, todas en cm
enum Measure {
  chest('chestCm', 'Pecho'),
  waist('waistCm', 'Cintura'),
  hips('hipsCm', 'Cadera'),
  arm('armCm', 'Brazo'),
  thigh('thighCm', 'Muslo');

  const Measure(this.field, this.label);

  // Cómo se llama en la API
  final String field;
  final String label;
}

// Los límites que acepta la API para una medida
const minMeasureCm = 10;
const maxMeasureCm = 300;

// Unas medidas que el usuario ha apuntado un día (GET y POST /users/me/body-measurements).
// No tienen por qué estar todas
class BodyMeasurement {
  final String id;
  // El día (AAAA-MM-DD)
  final String date;
  final Map<Measure, double> values;

  BodyMeasurement({required this.id, required this.date, required this.values});

  factory BodyMeasurement.fromJson(Map<String, dynamic> json) {
    return BodyMeasurement(
      id: json['_id'] ?? '',
      date: json['date'] ?? '',
      values: {
        for (final measure in Measure.values)
          if (json[measure.field] != null) measure: (json[measure.field] as num).toDouble(),
      },
    );
  }

  DateTime get day => DateTime.parse(date);
}

// Los puntos de la gráfica de una medida: del día más viejo al más nuevo, solo los que la tienen
List<ChartPoint> measurePoints(List<BodyMeasurement> measurements, Measure measure) {
  final ordered = measurements.where((m) => m.values.containsKey(measure)).toList()
    ..sort((a, b) => a.date.compareTo(b.date));

  return [for (final m in ordered) ChartPoint(date: m.day, value: m.values[measure]!)];
}
