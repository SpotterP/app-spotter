import '../models/friend.dart';
import '../models/friend_session.dart';
import '../models/muscle_comparison.dart';
import '../models/workout.dart';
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

  // GET /users/me/friends/:friendId/sessions. Los entrenamientos de una amiga, del más reciente al más antiguo.
  // 404 si ya no son amigas
  static Future<FriendSessionsPage> sessions(AuthProvider auth, String friendId, int page) async {
    final data = await auth.authorizedRequest('/users/me/friends/$friendId/sessions?page=$page&limit=20');

    return FriendSessionsPage.fromJson(data as Map<String, dynamic>);
  }

  // GET /users/me/friends/:friendId/sessions/:sessionId. Un entrenamiento suyo
  static Future<FriendSession> session(AuthProvider auth, String friendId, String sessionId) async {
    final data = await auth.authorizedRequest('/users/me/friends/$friendId/sessions/$sessionId');

    return FriendSession.fromJson(data['session'] as Map<String, dynamic>);
  }

  // GET /users/me/friends/:friendId/workouts. Las rutinas de una amiga con sus ejercicios, series y repeticiones.
  // 404 si no son amigas
  static Future<List<Workout>> workouts(AuthProvider auth, String friendId) async {
    final data = await auth.authorizedRequest('/users/me/friends/$friendId/workouts');

    return (data['workouts'] as List).map((w) => Workout.fromJson(w)).toList();
  }

  // POST /users/me/friends/:friendId/workouts/:workoutId/copy. Copia una rutina de una amiga a las mías.
  // La copia es mía y no lleva días; si ya tenía una con ese nombre la API la llama "nombre (2)".
  // 404 si no son amigas o la rutina no es suya
  static Future<Workout> copyWorkout(AuthProvider auth, String friendId, String workoutId) async {
    final data = await auth.authorizedRequest('/users/me/friends/$friendId/workouts/$workoutId/copy', method: 'POST');

    return Workout.fromJson(data['workout']);
  }

  // La imagen de una foto que ha compartido con sus amigas
  static Future<List<int>> photo(AuthProvider auth, String friendId, String sessionId, String photoId) =>
      auth.authorizedDownload('/users/me/friends/$friendId/sessions/$sessionId/photos/$photoId');

  // DELETE /users/me/friends/:friendId. Quita a una amiga (el id es el del usuario amigo)
  static Future<void> remove(AuthProvider auth, String friendId) async {
    await auth.authorizedRequest('/users/me/friends/$friendId', method: 'DELETE');
  }
}
