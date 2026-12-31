import '../models/music.dart';
import '../providers/auth_provider.dart';

// Llamadas a la API de la cuenta de música del usuario (/users/me/music).
// Son rutas protegidas: usan auth.authorizedRequest, que manda el token de la sesión.
// Los tokens de Spotify viven solo en el servidor; la app nunca los guarda.
class MusicService {
  static const _base = '/users/me/music';

  // GET /users/me/music. Si hay cuenta conectada trae la cuenta y su playlist del entreno
  static Future<MusicStatus> status(AuthProvider auth) async {
    final data = await auth.authorizedRequest(_base);

    return MusicStatus.fromJson(Map<String, dynamic>.from(data as Map));
  }

  // POST /users/me/music/spotify con el código que devolvió Spotify. Devuelve el estado conectado.
  // 422 si Spotify rechaza el código; 503 si Spotify no responde
  static Future<MusicStatus> connect(AuthProvider auth, String code, String redirectUri) async {
    final data = await auth.authorizedRequest(
      '$_base/spotify',
      method: 'POST',
      body: {'code': code, 'redirectUri': redirectUri},
    );

    return MusicStatus.fromJson(Map<String, dynamic>.from(data as Map));
  }

  // DELETE /users/me/music. Borra la conexión del servidor (allí se revoca en Spotify, mejor esfuerzo)
  static Future<void> disconnect(AuthProvider auth) async {
    await auth.authorizedRequest(_base, method: 'DELETE');
  }

  // GET /users/me/music/playlists. Las playlists del usuario en Spotify. 409 si no hay conexión
  static Future<List<MusicPlaylist>> playlists(AuthProvider auth) async {
    final data = await auth.authorizedRequest('$_base/playlists');
    final list = data is Map ? data['playlists'] : null;

    return [for (final p in (list as List? ?? [])) MusicPlaylist.fromJson(Map<String, dynamic>.from(p as Map))];
  }

  // PUT /users/me/music/playlist con la playlist elegida para el entreno.
  // 409 sin conexión; 404 si la playlist no existe en Spotify
  static Future<MusicStatus> selectPlaylist(AuthProvider auth, String playlistId) async {
    final data = await auth.authorizedRequest(
      '$_base/playlist',
      method: 'PUT',
      body: {'playlistId': playlistId},
    );

    return MusicStatus.fromJson(Map<String, dynamic>.from(data as Map));
  }

  // POST /users/me/sessions/:id/music. Pide al servidor que guarde las canciones que sonaron en el
  // entrenamiento y devuelve las guardadas. 409 sin conexión; 503 si Spotify no responde
  static Future<List<MusicTrack>> attachSessionTracks(AuthProvider auth, String sessionId) async {
    final data = await auth.authorizedRequest('/users/me/sessions/$sessionId/music', method: 'POST');
    final session = data is Map ? data['session'] : null;

    return MusicTrack.listFromJson(session is Map ? session['tracks'] : null);
  }
}
