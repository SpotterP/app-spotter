import 'dart:convert';

import 'package:app_spotter/services/auth_service.dart';
import 'package:app_spotter/services/http_client.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

// Cuando la web pase a cookies HttpOnly, el backend distingue a la app nativa por una cabecera de cliente
// móvil: así le devuelve el refreshToken en el cuerpo y lo lee del cuerpo al renovar (issue #131).
// Aquí se comprueba, con un cliente HTTP falso, que la app la manda en login, Keycloak y refresh.
void main() {
  const loginBody = {
    'token': 'access',
    'refreshToken': 'refresh',
    'user': {'_id': 'u1', 'name': 'Marta', 'email': 'marta@example.com', 'role': 'USER'},
  };

  // Ejecuta [call] con un cliente falso que responde [responseBody] y devuelve la petición que llegó
  Future<http.Request> sentBy(Future<void> Function() call, Object responseBody) async {
    late http.Request sent;

    await http.runWithClient(
      call,
      () => MockClient((req) async {
        sent = req;
        return http.Response(jsonEncode(responseBody), 200, headers: {'content-type': 'application/json'});
      }),
    );

    return sent;
  }

  test('el login con contraseña manda la cabecera de cliente móvil', () async {
    final sent = await sentBy(() => AuthService.login('marta@example.com', 'secreta'), loginBody);

    expect(sent.url.path, '/auth/login');
    expect(sent.headers['X-Client'], 'mobile');
  });

  test('el login con Keycloak manda la cabecera de cliente móvil', () async {
    final sent = await sentBy(() => AuthService.keycloakLogin('access-token'), loginBody);

    expect(sent.url.path, '/auth/keycloak');
    expect(sent.headers['X-Client'], 'mobile');
  });

  test('renovar el token manda la cabecera de cliente móvil y el refreshToken en el cuerpo', () async {
    final sent = await sentBy(() => AuthService.refresh('refresh'), {'token': 'nuevo'});

    expect(sent.url.path, '/auth/refresh');
    expect(sent.headers['X-Client'], 'mobile');
    expect(jsonDecode(sent.body), {'refreshToken': 'refresh'});
  });

  test('el resto de cabeceras de siempre siguen yendo', () async {
    final sent = await sentBy(() => request('/users/me', token: 't'), {});

    expect(sent.headers['Authorization'], 'Bearer t');
    expect(sent.headers['Accept'], 'application/json');
  });

  test('subir y descargar archivos no mandan la cabecera de cliente móvil (no la necesitan)', () async {
    late http.BaseRequest up, down;
    await http.runWithClient(
      () => uploadFile('/u', bytes: [1], filename: 'a.png', contentType: 'image/png', token: 't'),
      () => MockClient((req) async {
        up = req;
        return http.Response('{}', 200);
      }),
    );
    await http.runWithClient(
      () => downloadFile('/d', token: 't'),
      () => MockClient((req) async {
        down = req;
        return http.Response('csv', 200);
      }),
    );

    expect(up.headers.containsKey('X-Client'), isFalse);
    expect(down.headers.containsKey('X-Client'), isFalse);
  });

  test('cerrar sesión también manda la cabecera de cliente móvil', () async {
    final sent = await sentBy(() => AuthService.logout('t'), {});

    expect(sent.url.path, '/auth/logout');
    expect(sent.headers['X-Client'], 'mobile');
  });
}
