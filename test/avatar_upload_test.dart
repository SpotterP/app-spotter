import 'dart:convert';

import 'package:app_spotter/models/user.dart';
import 'package:app_spotter/providers/auth_provider.dart';
import 'package:app_spotter/services/http_client.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

// Subir y quitar la foto de perfil: lo que manda la app a la API y lo que guarda de vuelta, con una API falsa
void main() {
  late List<String> calls;
  late List<String?> tokens;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({'token': 't', 'refreshToken': 'r'});
    calls = [];
    tokens = [];
  });

  Map<String, dynamic> userJson({String? avatarUrl}) => {'_id': 'u1', 'name': 'Marta', 'email': 'marta@example.com', 'role': 'USER', 'avatarUrl': avatarUrl};

  // Una sesión abierta. `upload` es lo que hace la API falsa al recibir la foto; `request` lo demás (renovar, borrar)
  AuthProvider session({
    Future<dynamic> Function(String? token)? upload,
    Future<dynamic> Function(String path, String method)? request,
    String? avatarUrl,
  }) {
    final auth = AuthProvider(
      httpRequest: (path, {method = 'GET', body, token}) async {
        calls.add('$method $path');
        return request == null ? null : request(path, method);
      },
      httpUpload: (path, {method = 'PUT', required bytes, required filename, required contentType, field = 'file', token}) async {
        calls.add('$method $path $filename $contentType ${bytes.length}');
        tokens.add(token);
        return upload == null ? {'user': userJson()} : upload(token);
      },
    );
    auth.user = User(id: 'u1', name: 'Marta', email: 'marta@example.com', role: 'USER', avatarUrl: avatarUrl);
    auth.token = 't';
    auth.refreshToken = 'r';
    return auth;
  }

  group('subir la foto', () {
    test('se manda el archivo y la sesión guarda la dirección que devuelve la API', () async {
      final auth = session(upload: (_) async => {'user': userJson(avatarUrl: 'http://x/avatar-u1-1.jpg')});

      final error = await auth.changeAvatar(bytes: [1, 2, 3], filename: 'foto.jpg', contentType: 'image/jpeg');

      expect(error, isNull);
      expect(calls, ['PUT /users/me/avatar foto.jpg image/jpeg 3']);
      expect(tokens, ['t']);
      expect(auth.user!.avatarUrl, 'http://x/avatar-u1-1.jpg');

      // Y queda guardada en el móvil
      final prefs = await SharedPreferences.getInstance();
      expect(jsonDecode(prefs.getString('user')!)['avatarUrl'], 'http://x/avatar-u1-1.jpg');
    });

    test('si la API la rechaza (422), sale su mensaje y la foto de antes se queda', () async {
      final auth = session(avatarUrl: 'http://x/vieja.jpg', upload: (_) async => throw ApiException('Solo se aceptan imágenes JPEG, PNG o WebP de hasta 2 MB', 422));

      final error = await auth.changeAvatar(bytes: [1], filename: 'cv.pdf', contentType: 'application/pdf');

      expect(error, 'Solo se aceptan imágenes JPEG, PNG o WebP de hasta 2 MB');
      expect(auth.user!.avatarUrl, 'http://x/vieja.jpg');
    });

    test('sin red sale el aviso y no cambia nada', () async {
      final auth = session(upload: (_) async => throw ApiException('No se puede conectar con la API', 0));

      final error = await auth.changeAvatar(bytes: [1], filename: 'foto.jpg', contentType: 'image/jpeg');

      expect(error, contains('No se puede conectar'));
      expect(auth.user!.avatarUrl, isNull);
    });

    test('con el token caducado se renueva y se vuelve a subir con el nuevo', () async {
      final auth = session(
        upload: (token) async {
          if (token == 't') throw ApiException('El token ha caducado', 401);
          return {'user': userJson(avatarUrl: 'http://x/nueva.jpg')};
        },
        request: (path, method) async => path == '/auth/refresh' ? {'token': 'nuevo'} : null,
      );

      final error = await auth.changeAvatar(bytes: [1], filename: 'foto.jpg', contentType: 'image/jpeg');

      expect(error, isNull);
      expect(tokens, ['t', 'nuevo']);
      expect(calls.where((c) => c.startsWith('POST /auth/refresh')).length, 1);
      expect(auth.user!.avatarUrl, 'http://x/nueva.jpg');
    });
  });

  group('quitar la foto', () {
    test('DELETE y el usuario se queda sin avatarUrl, con el resto igual', () async {
      final auth = session(avatarUrl: 'http://x/avatar.jpg');
      auth.user = User(id: 'u1', name: 'Marta', email: 'marta@example.com', role: 'USER', weightKg: 62, calorieGoal: 2500, avatarUrl: 'http://x/avatar.jpg');

      final error = await auth.removeAvatar();

      expect(error, isNull);
      expect(calls, ['DELETE /users/me/avatar']);
      expect(auth.user!.avatarUrl, isNull);
      expect(auth.user!.weightKg, 62);
      expect(auth.user!.calorieGoal, 2500);

      final prefs = await SharedPreferences.getInstance();
      expect(jsonDecode(prefs.getString('user')!).containsKey('avatarUrl'), isFalse);
    });

    test('si la API falla, sale el mensaje y la foto sigue', () async {
      final auth = session(avatarUrl: 'http://x/avatar.jpg', request: (path, method) async => throw ApiException('No se puede conectar', 0));

      final error = await auth.removeAvatar();

      expect(error, contains('No se puede conectar'));
      expect(auth.user!.avatarUrl, 'http://x/avatar.jpg');
    });
  });
}
