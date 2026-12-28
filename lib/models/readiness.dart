// La readiness de hoy: si llegas descansado o conviene bajar el ritmo, con los datos que lo explican.
// La calcula la API (GET /users/me/readiness/today); aquí solo se lee y se enseña.

// Una señal que se ha usado: qué dato es, su valor, si suma o resta y el motivo en palabras
class ReadinessSignalUsed {
  final String key;
  final num value;
  final String unit;
  // FAVOR, CONTRA o NEUTRAL
  final String effect;
  final String reason;

  ReadinessSignalUsed({required this.key, required this.value, required this.unit, required this.effect, required this.reason});

  factory ReadinessSignalUsed.fromJson(Map<String, dynamic> json) => ReadinessSignalUsed(
        key: json['key'] as String? ?? '',
        value: json['value'] as num? ?? 0,
        unit: json['unit'] as String? ?? '',
        effect: json['effect'] as String? ?? 'NEUTRAL',
        reason: json['reason'] as String? ?? '',
      );
}

class Readiness {
  final String date;
  // GREEN, YELLOW o RED. Es null si faltan datos: entonces no se enseña ningún color
  final String? level;
  final bool enoughData;
  // INCREASE_MODERATE, MAINTAIN o REDUCE. Es null si faltan datos
  final String? recommendation;
  final String summary;
  final List<ReadinessSignalUsed> signals;
  // Los datos que faltan (sleep, hrv, hrv_baseline, mood)
  final List<String> missing;
  final String note;

  Readiness({
    required this.date,
    required this.level,
    required this.enoughData,
    required this.recommendation,
    required this.summary,
    required this.signals,
    required this.missing,
    required this.note,
  });

  factory Readiness.fromJson(Map<String, dynamic> json) => Readiness(
        date: json['date'] as String? ?? '',
        level: json['level'] as String?,
        enoughData: json['enoughData'] == true,
        recommendation: json['recommendation'] as String?,
        summary: json['summary'] as String? ?? '',
        signals: [for (final s in (json['signals'] as List? ?? [])) ReadinessSignalUsed.fromJson(Map<String, dynamic>.from(s as Map))],
        missing: [for (final m in (json['missing'] as List? ?? [])) m.toString()],
        note: json['note'] as String? ?? '',
      );
}

// Lo que falta, dicho para Marta
const readinessMissingText = {
  'sleep': 'tus horas de sueño',
  'hrv': 'tu HRV de hoy',
  'hrv_baseline': 'varios días de HRV para compararlo con tu nivel habitual',
  'mood': 'tu ánimo',
};

// El ajuste que propone la app, en palabras. Mantener no cambia nada
String readinessAdjustText(String recommendation) => switch (recommendation) {
      'REDUCE' => 'bajar la intensidad: una serie menos en cada ejercicio',
      'INCREASE_MODERATE' => 'subir un poco la intensidad: una serie más en cada ejercicio',
      _ => 'mantener tu plan',
    };

// Las series previstas de un ejercicio después de aplicar el ajuste. Bajar deja al menos 1 serie;
// un ejercicio añadido sobre la marcha (sin series previstas) no se toca
int? adjustedPlannedSets(int? planned, String recommendation) {
  if (planned == null) return null;

  return switch (recommendation) {
    'REDUCE' => planned > 1 ? planned - 1 : planned,
    'INCREASE_MODERATE' => planned + 1,
    _ => planned,
  };
}
