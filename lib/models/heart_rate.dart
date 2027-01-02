// Una medición de pulsaciones guardada (GET y POST /users/me/heart-rate)
class HeartRate {
  final String id;
  final int bpm;
  // El día de la medición (AAAA-MM-DD)
  final String date;
  // Cuándo se guardó, en la hora del móvil. Sirve para distinguir las del mismo día
  final DateTime? createdAt;

  HeartRate({required this.id, required this.bpm, required this.date, this.createdAt});

  factory HeartRate.fromJson(Map<String, dynamic> json) {
    return HeartRate(
        id: json['_id'] ?? '',
        bpm: (json['bpm'] as num? ?? 0).round(),
        date: json['date'] ?? '',
        createdAt: DateTime.tryParse(json['createdAt'] ?? '')?.toLocal());
  }
}
