import '../models/session_photo.dart';
import '../providers/auth_provider.dart';

// Llamadas a la API de las fotos de un entrenamiento
class SessionPhotoService {
  static String _route(String sessionId) => '/users/me/sessions/$sessionId/photos';

  // Las fotos vienen dentro del entrenamiento
  static Future<List<SessionPhoto>> list(AuthProvider auth, String sessionId) async {
    final data = await auth.authorizedRequest('/users/me/sessions/$sessionId');
    final session = data is Map ? data['session'] : null;
    final photos = session is Map ? session['photos'] : null;

    return [for (final p in (photos as List? ?? [])) SessionPhoto.fromJson(p as Map<String, dynamic>)];
  }

  // Sube la foto. La API la guarda como "solo yo"
  static Future<SessionPhoto> add(AuthProvider auth, String sessionId,
      {required List<int> bytes, required String filename, required String contentType}) async {
    final data = await auth.authorizedUpload(_route(sessionId),
        method: 'POST', bytes: bytes, filename: filename, contentType: contentType);

    return SessionPhoto.fromJson(data['photo'] as Map<String, dynamic>);
  }

  static Future<void> setVisibility(AuthProvider auth, String sessionId, String photoId,
      {required bool forFriends}) async {
    await auth.authorizedRequest('${_route(sessionId)}/$photoId',
        method: 'PATCH', body: {'visibility': forFriends ? 'FRIENDS' : 'ONLY_ME'});
  }

  static Future<void> delete(AuthProvider auth, String sessionId, String photoId) async {
    await auth.authorizedRequest('${_route(sessionId)}/$photoId', method: 'DELETE');
  }

  static Future<List<int>> image(AuthProvider auth, String sessionId, String photoId) =>
      auth.authorizedDownload('${_route(sessionId)}/$photoId');
}
