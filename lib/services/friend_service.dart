import '../models/friend.dart';
import '../models/muscle_comparison.dart';
import '../providers/auth_provider.dart';

// Llamadas a la API de los amigos del usuario.
// Son rutas protegidas, así que usan auth.authorizedRequest (manda el token y lo renueva si caduca).
class FriendService {
  // GET /users/me/friends. Mis amigos y mis solicitudes pendientes
  static Future<FriendsData> list(AuthProvider auth) async {
    final data = await auth.authorizedRequest('/users/me/friends');

    return FriendsData.fromJson(data as Map<String, dynamic>);
  }

  // POST /users/me/friends. Envía una solicitud por nombre de usuario. 404 si no existe, 409 si ya la envió, 422 si es el suyo
  static Future<void> sendRequest(AuthProvider auth, String username) async {
    await auth.authorizedRequest('/users/me/friends', method: 'POST', body: {'username': username});
  }

  // POST /users/me/friends/:requestId/accept. Acepta una solicitud que me han enviado
  static Future<void> accept(AuthProvider auth, String requestId) async {
    await auth.authorizedRequest('/users/me/friends/$requestId/accept', method: 'POST');
  }

  // DELETE /users/me/friends/requests/:requestId. Cancela una solicitud que envié o rechaza una que recibí.
  // 404 si ya no existe o ya fue aceptada
  static Future<void> deleteRequest(AuthProvider auth, String requestId) async {
    await auth.authorizedRequest('/users/me/friends/requests/$requestId', method: 'DELETE');
  }

  // GET /users/me/friends/:friendId/compare?days=. El volumen de cada músculo, el mío y el de mi amiga, en los últimos días.
  // 404 si no son amigas, 422 si los días no valen
  static Future<MuscleComparison> compare(AuthProvider auth, String friendId, int days) async {
    final data = await auth.authorizedRequest('/users/me/friends/$friendId/compare?days=$days');

    return MuscleComparison.fromJson(data['comparison'] as Map<String, dynamic>);
  }

  // DELETE /users/me/friends/:friendId. Quita a una amiga (el id es el del usuario amigo)
  static Future<void> remove(AuthProvider auth, String friendId) async {
    await auth.authorizedRequest('/users/me/friends/$friendId', method: 'DELETE');
  }
}
