// Un suplemento del usuario (ej. Creatina, Magnesio) con su dosis, hora diaria de recordatorio y nota opcionales.
class Supplement {
  final String id;
  final String name;
  final String? dose;
  // Hora en formato HH:MM (24 h). Es null si no tiene recordatorio
  final String? reminderTime;
  final String? notes;

  const Supplement({
    required this.id,
    required this.name,
    this.dose,
    this.reminderTime,
    this.notes,
  });

  factory Supplement.fromJson(Map<String, dynamic> json) {
    String? clean(dynamic raw) => raw is String && raw.trim().isNotEmpty ? raw.trim() : null;
    return Supplement(
      id: (json['_id'] ?? json['id'] ?? '').toString(),
      name: (json['name'] ?? '').toString().trim(),
      dose: clean(json['dose']),
      reminderTime: clean(json['reminderTime']),
      notes: clean(json['notes']),
    );
  }
}

// Comprueba el formato estricto HH:MM en 24 horas (00:00 a 23:59), igual que el backend
({int hour, int minute})? parseReminderTime(String? raw) {
  if (raw == null) return null;
  final text = raw.trim();
  final match = RegExp(r'^([01]\d|2[0-3]):([0-5]\d)$').firstMatch(text);
  if (match == null) return null;
  return (hour: int.parse(match.group(1)!), minute: int.parse(match.group(2)!));
}

String formatReminderTime(int hour, int minute) =>
    '${hour.toString().padLeft(2, '0')}:${minute.toString().padLeft(2, '0')}';
