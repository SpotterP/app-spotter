import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';

import '../config/environment.dart';
import '../providers/auth_provider.dart';

// Cómo se entrega el enlace al usuario. Por defecto abre el menú de compartir del móvil;
// los tests ponen el suyo
typedef LinkSharer = Future<void> Function(String link);

// El menú de compartir del sistema no se pudo abrir o no se sabe si se usó (p. ej. en la build
// web, donde no hay menú). Quien llama respalda copiando el enlace (#357)
class ShareMenuUnavailable implements Exception {}

// Abre el menú de compartir del móvil con el enlace. En la web el menú no existe o el resultado
// no se puede determinar: se lanza ShareMenuUnavailable para que se copie el enlace
Future<void> shareLinkWithPhone(String link) async {
  final result = await SharePlus.instance.share(ShareParams(uri: Uri.parse(link)));
  // success o dismissed: el menú se abrió y la persona decidió. unavailable: no hay menú o se ignora
  if (result.status != ShareResultStatus.success && result.status != ShareResultStatus.dismissed) {
    throw ShareMenuUnavailable();
  }
}

// Copia el enlace al portapapeles (el respaldo cuando no hay menú de compartir)
Future<void> copyLink(String link) async {
  await Clipboard.setData(ClipboardData(text: link));
}

// Lo que sale de compartir un enlace: el enlace completo y, si el menú del sistema no estaba
// disponible, que se ha copiado al portapapeles como respaldo
class ShareLinkResult {
  final String link;
  final bool copied;

  const ShareLinkResult({required this.link, this.copied = false});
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

  // Crea el enlace y abre el menú de compartir. Si el menú no se puede abrir o falla (la build
  // web no tiene menú del sistema), el respaldo copia el enlace al portapapeles y el resultado
  // dice copied. Si la API falla, el error sube y no se abre ni se copia nada
  static Future<ShareLinkResult> shareLink(AuthProvider auth, String sessionId, {LinkSharer sharer = shareLinkWithPhone}) async {
    final link = await share(auth, sessionId);
    try {
      await sharer(link);
      return ShareLinkResult(link: link);
    } catch (_) {
      // Se copia el enlace; si también falla el portapapeles, quien llama enseña el enlace en pantalla
      try {
        await copyLink(link);
      } catch (_) {}
      return ShareLinkResult(link: link, copied: true);
    }
  }
}