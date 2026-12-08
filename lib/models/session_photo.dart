// Una foto de un entrenamiento. La imagen se pide aparte, con la sesión: no tiene dirección pública
class SessionPhoto {
  final String id;
  // true si la ven también las amigas; false, solo yo
  final bool forFriends;

  SessionPhoto({required this.id, required this.forFriends});

  factory SessionPhoto.fromJson(Map<String, dynamic> json) =>
      SessionPhoto(id: json['_id'] ?? '', forFriends: json['visibility'] == 'FRIENDS');

  String get visibilityLabel => forFriends ? 'Mis amigas' : 'Solo yo';
}

// Los límites que pone la API
const maxSessionPhotos = 5;
const maxSessionPhotoBytes = 10 * 1024 * 1024;

// El tipo de la foto según su nombre. Es null si no es JPG ni PNG
String? sessionPhotoType(String filename) {
  final name = filename.toLowerCase();
  if (name.endsWith('.jpg') || name.endsWith('.jpeg')) return 'image/jpeg';
  if (name.endsWith('.png')) return 'image/png';
  return null;
}
