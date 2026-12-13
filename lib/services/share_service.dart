import 'package:share_plus/share_plus.dart';

import '../config/environment.dart';
import '../providers/auth_provider.dart';

// Cómo se entrega el enlace al usuario. Por defecto abre el menú de compartir del móvil;
// los tests ponen el suyo
typedef LinkSharer = Future<void> Function(String link);

// Abre el menú de compartir del móvil con el enlace
Future<void> shareLinkWithPhone(String link) async {
  await SharePlus.instance.share(ShareParams(uri: Uri.parse(link)));
}

// Llamadas a la API para compartir un entrenamiento con un enlace público
class ShareService {
  static String _path(String sessionId) => '/users/me/sessions/$sessionId/share';

  // POST /users/me/sessions/:id/share. Devuelve el enlace completo (la API manda solo la ruta).
  // Compartir dos veces el mismo entrenamiento da el mismo enlace
  static Future<String> share(AuthProvider auth, String sessionId) async {
    final data = await auth.authorizedRequest(_path(sessionId), method: 'POST');

    return '${Environment.apiUrl}${data['url']}';
  }

  // DELETE /users/me/sessions/:id/share. El enlace deja de funcionar
  static Future<void> unshare(AuthProvider auth, String sessionId) async {
    await auth.authorizedRequest(_path(sessionId), method: 'DELETE');
  }

  // Crea el enlace y abre el menú de compartir. Si la API falla, el error sube y el menú no se abre
  static Future<String> shareLink(AuthProvider auth, String sessionId, {LinkSharer sharer = shareLinkWithPhone}) async {
    final link = await share(auth, sessionId);
    await sharer(link);

    return link;
  }
}
