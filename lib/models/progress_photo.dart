// Una foto de progreso. La imagen se pide aparte, con la sesión: no tiene dirección pública
class ProgressPhoto {
  final String id;
  // El día de la foto
  final DateTime date;
  final String contentType;
  final DateTime createdAt;

  ProgressPhoto({required this.id, required this.date, required this.contentType, required this.createdAt});

  factory ProgressPhoto.fromJson(Map<String, dynamic> json) {
    final created = DateTime.tryParse('${json['createdAt'] ?? ''}');
    final date = DateTime.tryParse('${json['date'] ?? ''}');

    return ProgressPhoto(
      id: json['_id'] ?? '',
      // Si falta una de las dos fechas, se usa la otra
      date: date ?? created ?? DateTime.fromMillisecondsSinceEpoch(0),
      contentType: json['contentType'] ?? '',
      createdAt: created ?? date ?? DateTime.fromMillisecondsSinceEpoch(0),
    );
  }
}

// Lo máximo que acepta la API: 10 MB
const maxProgressPhotoBytes = 10 * 1024 * 1024;

// El tipo de la foto según su nombre. Es null si no es JPG ni PNG (aquí el WebP no vale, como en la API)
String? progressPhotoType(String filename) {
  final name = filename.toLowerCase();
  if (name.endsWith('.jpg') || name.endsWith('.jpeg')) return 'image/jpeg';
  if (name.endsWith('.png')) return 'image/png';
  return null;
}
