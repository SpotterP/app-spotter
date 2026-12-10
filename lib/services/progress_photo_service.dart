import '../models/progress_photo.dart';
import '../providers/auth_provider.dart';
import 'http_client.dart';

// Llamadas a la API de las fotos de progreso
class ProgressPhotoService {
  static const _route = '/users/me/progress-photos';

  // El mensaje de por qué no vale esta foto, o null si vale. Se mira en el móvil antes de subirla
  static String? validate(String filename, int length) {
    if (progressPhotoType(filename) == null) return 'Solo valen fotos (JPG o PNG)';
    if (length > maxProgressPhotoBytes) return 'La foto pesa más de 10 MB';
    return null;
  }

  // Mis fotos, la más reciente primero
  static Future<List<ProgressPhoto>> list(AuthProvider auth) async {
    final data = await auth.authorizedRequest(_route);
    final items = data is Map ? data['photos'] : null;
    final photos = [for (final p in (items as List? ?? [])) ProgressPhoto.fromJson(p as Map<String, dynamic>)];

    // La API ya las manda así; se ordena igual por si acaso (el sort de Dart no es estable, por eso se desempata)
    photos.sort((a, b) {
      final byDate = b.date.compareTo(a.date);
      return byDate != 0 ? byDate : b.createdAt.compareTo(a.createdAt);
    });

    return photos;
  }

  // Sube la foto. Si no es JPG/PNG o pesa más de 10 MB lanza un ApiException sin hacer ninguna petición
  static Future<ProgressPhoto> add(AuthProvider auth, {required List<int> bytes, required String filename}) async {
    final error = validate(filename, bytes.length);
    if (error != null) throw ApiException(error, 0);

    final data = await auth.authorizedUpload(_route,
        method: 'POST', bytes: bytes, filename: filename, contentType: progressPhotoType(filename)!);

    return ProgressPhoto.fromJson(data['photo'] as Map<String, dynamic>);
  }

  // Los bytes de la imagen, pedidos con la sesión (no hay dirección pública)
  static Future<List<int>> image(AuthProvider auth, String photoId) => auth.authorizedDownload('$_route/$photoId');

  static Future<void> delete(AuthProvider auth, String photoId) async {
    await auth.authorizedRequest('$_route/$photoId', method: 'DELETE');
  }
}
