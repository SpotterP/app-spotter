import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/user.dart';
import '../services/auth_service.dart';
import '../services/http_client.dart';
import '../services/keycloak_sign_in_service.dart';

// Guarda la sesión del usuario (token y datos) y avisa a las pantallas cuando cambia.
// La sesión se guarda también en el móvil para no tener que hacer login cada vez que se abre la app:
// los tokens van en el almacenamiento seguro (Keychain en iOS, Keystore en Android) y los datos
// del usuario, que no son secretos, en SharedPreferences.
class AuthProvider extends ChangeNotifier {
  // Sin argumentos usa la API de verdad; los tests le pasan su propia función
  AuthProvider({
    ApiRequest? httpRequest,
    ApiUpload? httpUpload,
    ApiDownload? httpDownload,
    KeycloakTokenProvider? keycloakToken,
  })  : _httpRequest = httpRequest ?? request,
        _httpUpload = httpUpload ?? uploadFile,
        _httpDownload = httpDownload ?? downloadFile,
        _keycloakToken = keycloakToken ?? requestKeycloakToken;

  final ApiRequest _httpRequest;
  // Cómo se sube un archivo (la foto de perfil)
  final ApiUpload _httpUpload;
  // Cómo se descarga un archivo (los datos del usuario)
  final ApiDownload _httpDownload;
  // Cómo se pide el access token a Keycloak (null = cerró el navegador o canceló)
  final KeycloakTokenProvider _keycloakToken;

  // Almacenamiento seguro para los tokens
  final _storage = const FlutterSecureStorage();

  User? user;
  String? token;
  String? refreshToken;

  // true mientras se lee la sesión guardada al arrancar la app
  bool starting = true;

  // true mientras se espera la respuesta de la API (para desactivar el botón)
  bool loading = false;

  // Mensaje de error de la última acción, para enseñarlo en pantalla
  String? error;

  // Motivo por el que la API ha rechazado la contraseña al registrarse. Va aparte de error porque
  // se enseña junto al campo de la contraseña y no abajo, con los demás errores
  String? passwordError;

  // Aviso (no es un error) que se enseña en el login, por ejemplo al cambiar la contraseña
  String? notice;

  // Estado de la carga del perfil (GET /users/me)
  bool profileLoading = false;
  String? profileError;

  bool get isLoggedIn => user != null && token != null;

  // Lee la sesión guardada. Se llama una vez al crear el provider
  Future<void> loadSession() async {
    final prefs = await SharedPreferences.getInstance();
    final savedToken = await _storage.read(key: 'token');
    final savedUser = prefs.getString('user');

    if (savedToken != null && savedUser != null) {
      try {
        final savedAccount = User.fromJson(jsonDecode(savedUser));

        // Una sesión de administrador guardada antes de que existiera esta regla (o guardada a mano)
        // tampoco puede entrar: se borra aquí, que es donde se decide si la app arranca dentro o no.
        if (savedAccount.canUseApp) {
          token = savedToken;
          refreshToken = await _storage.read(key: 'refreshToken');
          user = savedAccount;
        } else {
          await _clearSession();
        }
      } on FormatException {
        // Lo guardado no tiene lo que la app necesita (una versión anterior, o tocado a mano):
        // se empieza de cero en vez de dejar el arranque colgado mirando la sesión a medias
        await _clearSession();
      }
    }

    starting = false;
    notifyListeners();
  }

  // Inicia sesión. Devuelve true si ha ido bien
  Future<bool> login(String email, String password) async {
    loading = true;
    error = null;
    notice = null;
    notifyListeners();

    try {
      final session = await AuthService.login(email, password, httpRequest: _httpRequest);
      return await _acceptSession(session);
    } on ApiException catch (e) {
      error = e.message;
    } on FormatException catch (e) {
      // La API ha contestado sin algún campo del usuario: se avisa con el campo por su nombre
      error = e.message.toString();
    } catch (_) {
      // dev ya cubrió este caso con su propio mensaje: se queda el suyo
      error = 'No se ha podido iniciar sesión';
    }

    loading = false;
    notifyListeners();
    return false;
  }

  // Entra con Keycloak: pide el access token en el navegador y lo manda a POST /auth/keycloak,
  // guardando la sesión igual que el login. Devuelve true si ha ido bien. Si el usuario cancela
  // el acceso devuelve false con su mensaje; si la API falla, deja su mensaje y se puede volver
  // a intentar.
  Future<bool> loginWithKeycloak() async {
    loading = true;
    error = null;
    notice = null;
    notifyListeners();

    try {
      final String? accessToken;
      try {
        accessToken = await _keycloakToken();
      } catch (_) {
        // El navegador o Keycloak han fallado antes de llegar a la API
        error = 'No se ha podido entrar con Keycloak';
        loading = false;
        notifyListeners();
        return false;
      }

      if (accessToken == null) {
        error = 'Has cancelado el acceso con Keycloak';
        loading = false;
        notifyListeners();
        return false;
      }

      final session = await AuthService.keycloakLogin(accessToken, httpRequest: _httpRequest);
      return await _acceptSession(session);
    } on ApiException catch (e) {
      error = e.message;
    } on FormatException catch (e) {
      error = e.message.toString();
    } catch (_) {
      error = 'No se ha podido entrar con Keycloak';
    }

    loading = false;
    notifyListeners();
    return false;
  }

  // Guarda la sesión que ha devuelto la API (login o Keycloak) si la cuenta puede usar la app.
  // Devuelve true si ha entrado.
  Future<bool> _acceptSession(Session session) async {
    // El login sólo se acepta si la cuenta puede usar la app. Un administrador tiene su
    // propio login en el backoffice; si entrara aquí, las cuatro pestañas de datos le
    // responderían 403 y no entendería por qué.
    if (!session.user.canUseApp) {
      // Los tokens que acaba de crear el backend no se guardan en ningún sitio: se quedan en
      // esta variable y se pierden. No pedimos cerrarlos en el servidor porque POST /auth/logout
      // sube la versión de tokens del usuario, y eso echaría al administrador del backoffice en
      // todos sus dispositivos justo cuando va a entrar ahí.
      await _clearSession();

      // Después de limpiar, porque _clearSession() borra el error
      error = session.user.role == 'ADMIN'
          ? 'Esta cuenta es de administrador: la app es para usuarios normales. '
              'Los administradores entran por el backoffice.'
          : 'Esta cuenta no puede usar la app: es para usuarios normales.';

      loading = false;
      notifyListeners();
      return false;
    }

    _sessionNumber++;
    token = session.token;
    refreshToken = session.refreshToken;
    user = session.user;

    final prefs = await SharedPreferences.getInstance();
    await _storage.write(key: 'token', value: session.token);
    if (session.refreshToken != null) {
      await _storage.write(key: 'refreshToken', value: session.refreshToken);
    } else {
      await _storage.delete(key: 'refreshToken');
    }
    await prefs.setString('user', jsonEncode(session.user.toJson()));

    loading = false;
    notifyListeners();
    return true;
  }

  // Crea la cuenta. Devuelve true si ha ido bien (luego el usuario tiene que hacer login)
  Future<bool> register(String name, String email, String password) async {
    loading = true;
    error = null;
    passwordError = null;
    notifyListeners();

    try {
      await AuthService.register(name, email, password, httpRequest: _httpRequest);

      loading = false;
      notifyListeners();
      return true;
    } on ApiException catch (e) {
      // El backend contesta 422 cuando algún dato no cumple las reglas, con el motivo (por ejemplo
      // "password" length must be at least 8 characters long). Si habla de la contraseña, se guarda
      // aparte para enseñarlo junto a su campo; cualquier otro error sale abajo, como siempre
      if (e.status == 422 && RegExp('password|contraseña', caseSensitive: false).hasMatch(e.message)) {
        passwordError = e.message;
      } else {
        error = e.message;
      }
    }

    loading = false;
    notifyListeners();
    return false;
  }

  // Pide el perfil actualizado a la API (GET /users/me) y lo guarda en la sesión.
  // Mientras tanto la pantalla enseña los datos que ya teníamos del login.
  Future<void> loadProfile() async {
    profileLoading = true;
    profileError = null;
    notifyListeners();

    try {
      final data = await authorizedRequest('/users/me');

      // Si mientras tanto se ha cerrado la sesión, no hacemos nada
      if (user != null) {
        // El perfil viene con su rol desde el servidor (GET /users/me), así que lo que llega
        // es lo que vale: no se re-mezcla el rol que se guardó en el login.
        user = User.fromJson(data['user']);

        final prefs = await SharedPreferences.getInstance();
        await prefs.setString('user', jsonEncode(user!.toJson()));
      }
    } on ApiException catch (e) {
      profileError = e.message;
    } on FormatException catch (e) {
      // El perfil no se puede refrescar, pero la sesión y lo que ya se veían no se tocan
      profileError = e.message.toString();
    }

    profileLoading = false;
    notifyListeners();
  }

  // Guarda el nombre y el email nuevos (PUT /users/me). Devuelve el mensaje de error, o null si ha ido bien.
  // El rol no se manda: el servidor no deja cambiarlo. Si el email ya lo usa otra persona, la API
  // responde 409 y el usuario se queda como estaba.
  // El peso y el objetivo de calorías son opcionales: si no se mandan, la API no los toca (y no deja quitarlos una vez puestos).
  // El objetivo de peso va igual: es opcional y, si no se manda, se queda como estaba
  Future<String?> updateProfile({required String name, required String email, String? username, double? weightKg, double? weightGoalKg, int? calorieGoal, int? weeklyGoal}) async {
    try {
      final body = {
        'name': name,
        'email': email,
        if (username != null) 'username': username,
        if (weightKg != null) 'weightKg': weightKg,
        if (weightGoalKg != null) 'weightGoalKg': weightGoalKg,
        if (calorieGoal != null) 'calorieGoal': calorieGoal,
        if (weeklyGoal != null) 'weeklyGoal': weeklyGoal,
      };
      final data = await authorizedRequest('/users/me', method: 'PUT', body: body);

      // Si mientras tanto se ha cerrado la sesión, no hay nada que guardar
      if (user != null) {
        user = User.fromJson(data['user']);

        final prefs = await SharedPreferences.getInstance();
        await prefs.setString('user', jsonEncode(user!.toJson()));
        notifyListeners();
      }

      return null;
    } on ApiException catch (e) {
      return e.message;
    } on FormatException catch (e) {
      return e.message.toString();
    }
  }

  // Sube la foto de perfil (PUT /users/me/avatar) y guarda en la sesión el perfil que devuelve, con su avatarUrl.
  // Devuelve el mensaje de error, o null si ha ido bien. Si la API la rechaza (422), la foto de antes se queda.
  Future<String?> changeAvatar({required List<int> bytes, required String filename, required String contentType}) async {
    try {
      final data = await authorizedUpload('/users/me/avatar', bytes: bytes, filename: filename, contentType: contentType);

      await _saveUser(User.fromJson(data['user']));
      return null;
    } on ApiException catch (e) {
      return e.message;
    } on FormatException catch (e) {
      return e.message.toString();
    }
  }

  // Quita la foto de perfil (DELETE /users/me/avatar). Devuelve el mensaje de error, o null si ha ido bien.
  Future<String?> removeAvatar() async {
    try {
      await authorizedRequest('/users/me/avatar', method: 'DELETE');

      final current = user;
      if (current != null) {
        // La API responde 204 sin cuerpo: el perfil es el de antes, sin la foto
        await _saveUser(User(
          id: current.id,
          name: current.name,
          email: current.email,
          role: current.role,
          weightKg: current.weightKg,
          weightGoalKg: current.weightGoalKg,
          calorieGoal: current.calorieGoal,
        ));
      }
      return null;
    } on ApiException catch (e) {
      return e.message;
    }
  }

  // Guarda el perfil en la sesión y en el móvil, y avisa a las pantallas. Si se ha cerrado la sesión, no hace nada
  Future<void> _saveUser(User updated) async {
    if (user == null) return;

    user = updated;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('user', jsonEncode(updated.toJson()));
    notifyListeners();
  }

  // Cambia la contraseña (PUT /users/me/password). Hay que dar la actual.
  // - Si la actual no es correcta, la API responde 400 y la sesión sigue abierta (wrongCurrent: true).
  //   No es un 401, así que no se intenta renovar el token ni se cierra la sesión.
  // - Si va bien, el servidor cierra todas las sesiones del usuario, también esta: aquí se borra la
  //   sesión del móvil y la app vuelve al login con un aviso. No se llama a /auth/logout, porque los
  //   tokens ya no valen.
  Future<({String? error, bool wrongCurrent})> changePassword(String currentPassword, String newPassword) async {
    try {
      await authorizedRequest(
        '/users/me/password',
        method: 'PUT',
        body: {'currentPassword': currentPassword, 'newPassword': newPassword},
      );
    } on ApiException catch (e) {
      return (error: e.message, wrongCurrent: e.status == 400);
    }

    // El aviso va antes, para que el login lo enseñe en cuanto aparece
    notice = 'Contraseña cambiada. Inicia sesión con la nueva.';
    await _clearSession();

    return (error: null, wrongCurrent: false);
  }

  // Borra la cuenta (DELETE /users/me). Hay que dar la contraseña.
  // - Si no es correcta, la API responde 400 y no se borra nada: la sesión sigue abierta (wrongPassword: true).
  // - Si va bien, el servidor borra la cuenta y cierra todas las sesiones: aquí se borra la sesión del móvil y la
  //   app vuelve al login con un aviso. No se llama a /auth/logout, porque los tokens ya no valen.
  Future<({String? error, bool wrongPassword})> deleteAccount(String password) async {
    try {
      await authorizedRequest('/users/me', method: 'DELETE', body: {'password': password});
    } on ApiException catch (e) {
      return (error: e.message, wrongPassword: e.status == 400);
    }

    // El aviso va antes, para que el login lo enseñe en cuanto aparece
    notice = 'Tu cuenta se ha borrado.';
    await _clearSession();

    return (error: null, wrongPassword: false);
  }

  // Pide el correo para recuperar la contraseña. Devuelve el mensaje de error, o null si ha ido bien.
  // La API responde 204 exista el email o no: la pantalla dice lo mismo en los dos casos
  Future<String?> forgotPassword(String email) async {
    try {
      await AuthService.forgotPassword(email, httpRequest: _httpRequest);
      return null;
    } on ApiException catch (e) {
      return e.message;
    }
  }

  // Elige la contraseña nueva con el código del correo. Si va bien, deja el aviso para el login.
  // Si el código no vale, ya se usó o ha caducado, la API responde 400 (invalidToken: true): no es un
  // 401, así que no tiene nada que ver con la sesión. Aquí no hay sesión: es para quien no puede entrar
  Future<({String? error, bool invalidToken})> resetPassword(String token, String newPassword) async {
    try {
      await AuthService.resetPassword(token, newPassword, httpRequest: _httpRequest);
    } on ApiException catch (e) {
      return (error: e.message, invalidToken: e.status == 400);
    }

    notice = 'Contraseña cambiada. Inicia sesión con la nueva.';
    notifyListeners();

    return (error: null, invalidToken: false);
  }

  // La renovación en curso, si la hay. La app puede tener varias peticiones en el aire cuando
  // caduca el token: todas esperan esta misma renovación en vez de pedir cada una la suya.
  Future<String>? _renewal;

  // Cambia cada vez que se abre o se cierra una sesión (renovar el token no la cambia)
  int _sessionNumber = 0;

  ApiException _expired() => ApiException('La sesión ha caducado, inicia sesión otra vez', 401);

  // Hace una petición a una ruta protegida con el token de la sesión.
  // El access token del backend dura 15 minutos: si la API responde 401, pedimos uno nuevo
  // con el refresh token y repetimos la petición una vez. Si tampoco se puede renovar,
  // la sesión ha caducado y se cierra (la app vuelve al login).
  Future<dynamic> authorizedRequest(String path, {String method = 'GET', Map<String, dynamic>? body}) {
    return _authorized((withToken) => _httpRequest(path, method: method, body: body, token: withToken));
  }

  // Lo mismo, para subir un archivo (la foto de perfil o el audio de una comida): con el token de
  // la sesión y, si caduca, renovándolo. field: el nombre del campo del formulario
  Future<dynamic> authorizedUpload(String path, {String method = 'PUT', required List<int> bytes, required String filename, required String contentType, String field = 'file'}) {
    return _authorized((withToken) => _httpUpload(path, method: method, bytes: bytes, filename: filename, contentType: contentType, field: field, token: withToken));
  }

  // Lo mismo, para descargar un archivo (GET /users/me/export): con el token de la sesión y, si caduca, renovándolo
  Future<List<int>> authorizedDownload(String path) async {
    return await _authorized((withToken) => _httpDownload(path, token: withToken)) as List<int>;
  }

  // Lo que tienen en común las tres: `send` hace la petición con el token que se le da
  Future<dynamic> _authorized(Future<dynamic> Function(String? token) send) async {
    // El token y la sesión con los que sale esta petición, para saber luego si siguen siendo los mismos
    final sentToken = token;
    final sentSession = _sessionNumber;

    try {
      return await send(sentToken);
    } on ApiException catch (e) {
      if (e.status != 401) rethrow;

      // La petición era de una sesión que ya no está (logout, o logout y login con otra cuenta):
      // ni se cierra la de ahora ni se repite la petición con su token
      if (sentSession != _sessionNumber) {
        if (user == null) throw _expired();
        rethrow;
      }

      // Sin refresh token (o con uno vacío) no hay nada que canjear: este 401 no se arregla
      // reintentando, así que se cierra la sesión aquí y la app vuelve al login, en vez de
      // dejar las pestañas con «Token no válido» (app-spotter#347)
      final currentRefresh = refreshToken;
      if (currentRefresh == null || currentRefresh.isEmpty) {
        if (user != null) await _clearSession();
        throw _expired();
      }

      // Si el token ya ha cambiado, otra petición lo ha renovado mientras ésta iba de camino:
      // su 401 habla del token viejo, así que basta con reintentar con el que hay ahora.
      // Pedir aquí otra renovación sería el segundo /auth/refresh que este arreglo evita, y
      // el día que el backend rote el refresh token la primera renovación dejaría sin valer
      // el que mandaría esta, y se cerraría la sesión sin motivo.
      if (token != sentToken) {
        return send(token);
      }
    }

    final fresh = await _renewToken();

    return send(fresh);
  }

  // Renueva el token una sola vez aunque la pidan varias peticiones a la vez: la primera
  // arranca la llamada y las demás se enganchan a la misma.
  Future<String> _renewToken() {
    final inFlight = _renewal;
    if (inFlight != null) return inFlight;

    // Se guarda antes de esperar nada, para que la siguiente petición que llegue lo encuentre
    final renewal = _renew();
    _renewal = renewal;

    // Se suelta al terminar, salga bien o mal: si se quedara guardado, la próxima caducidad
    // reutilizaría el resultado de la anterior en vez de volver a renovar.
    renewal.then<void>((_) {}, onError: (Object _) {}).whenComplete(() {
      if (identical(_renewal, renewal)) _renewal = null;
    });

    return renewal;
  }

  // POST /auth/refresh. Va con la petición de siempre y no con authorizedRequest(), así que
  // la renovación no puede acabar esperándose a sí misma.
  Future<String> _renew() async {
    final currentRefreshToken = refreshToken;

    // La sesión se ha cerrado mientras esta petición llegaba (un logout, por ejemplo): no hay
    // nada que renovar y lo que ya está cerrado no se vuelve a cerrar.
    if (currentRefreshToken == null) {
      throw ApiException('La sesión ha caducado, inicia sesión otra vez', 401);
    }

    try {
      final fresh = await AuthService.refresh(currentRefreshToken, httpRequest: _httpRequest);

      // La sesión cambió mientras se renovaba (un logout, o un logout y un login nuevo). El token
      // nuevo no pertenece a la sesión que hay ahora: se descarta y no se escribe en el móvil, para
      // que un logout no deje un token guardado como si la sesión siguiera abierta.
      if (refreshToken != currentRefreshToken) {
        throw ApiException('La sesión ha caducado, inicia sesión otra vez', 401);
      }

      token = fresh;
      await _storage.write(key: 'token', value: fresh);
      return fresh;
    } on ApiException catch (e) {
      // Sin conexión (estado 0), con el límite de peticiones (429) o con el servidor caído (5xx) el
      // refresh token puede seguir valiendo: la sesión se queda abierta y se avisa del error
      if (refreshToken == currentRefreshToken && !const [401, 403, 404, 422].contains(e.status)) rethrow;

      // El backend no acepta el refresh token (caducado o revocado): damos la sesión por
      // perdida y la borramos del móvil una sola vez, aquí, para que no la cierren a la vez
      // todas las peticiones que estaban esperando. No se avisa al servidor porque no tenemos
      // ningún token que vaya a aceptar.
      // Si la sesión ya cambió, no la cerramos: la que hay ahora no es la que falló al renovarse.
      if (refreshToken == currentRefreshToken) await _clearSession();
      throw ApiException('La sesión ha caducado, inicia sesión otra vez', 401);
    }
  }

  // Cuánto esperamos al servidor para cerrar la sesión. Pasado ese tiempo cerramos igual:
  // nadie se queda dentro de la app esperando a una red que no responde.
  static const _logoutTimeout = Duration(seconds: 2);

  // Cierra la sesión en el móvil y avisa al servidor para que los tokens dejen de servir.
  // El aviso es lo segundo: primero la sesión se cierra aquí, así que un fallo de red (o un
  // backend que todavía no tiene el endpoint) no puede dejar a nadie atrapado dentro de la app.
  Future<void> logout() async {
    final currentToken = token;
    final currentRefreshToken = refreshToken;

    // Primero en el móvil: la app vuelve al login al instante, sin esperar a la red
    await _clearSession();

    if (currentToken == null) return;

    try {
      // Después, con los tokens que teníamos guardados, pedimos al servidor que los invalide:
      // sube la versión de tokens del usuario, así que mueren al instante y la sesión se cierra
      // también en sus otros dispositivos.
      // Da igual cómo falle (sin red, sin endpoint, tokens caducados, o una respuesta que no
      // es JSON): la sesión ya está cerrada aquí, así que no hay nada que hacer.
      await _logoutOnServer(currentToken, currentRefreshToken).timeout(_logoutTimeout);
    } catch (_) {
      // Sin aviso al servidor, pero el usuario está fuera
    }
  }

  // POST /auth/logout. Si el access token había caducado lo renovamos antes, porque el servidor
  // sólo cierra la sesión de quien le demuestra que el token es suyo.
  Future<void> _logoutOnServer(String accessToken, String? refreshToken) async {
    try {
      await AuthService.logout(accessToken, httpRequest: _httpRequest);
    } on ApiException catch (e) {
      if (e.status != 401 || refreshToken == null) rethrow;

      final fresh = await AuthService.refresh(refreshToken, httpRequest: _httpRequest);
      await AuthService.logout(fresh, httpRequest: _httpRequest);
    }
  }

  // Borra la sesión del móvil y avisa a las pantallas (la app vuelve al login)
  Future<void> _clearSession() async {
    _sessionNumber++;
    user = null;
    token = null;
    refreshToken = null;
    error = null;

    final prefs = await SharedPreferences.getInstance();
    await _storage.delete(key: 'token');
    await _storage.delete(key: 'refreshToken');
    await prefs.remove('user');

    notifyListeners();
  }

  // Quita el mensaje de error (al cambiar de pantalla)
  void clearError() {
    error = null;
    notice = null;
    passwordError = null;
    notifyListeners();
  }
}
