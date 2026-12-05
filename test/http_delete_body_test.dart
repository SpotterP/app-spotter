import 'dart:convert';

import 'package:app_spotter/services/http_client.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

// El DELETE de la app puede llevar cuerpo: hace falta para borrar la cuenta, que pide la contraseña (tarjeta #65)
void main() {
  test('un DELETE con cuerpo lo manda en JSON, con su Content-Type y el token',
      () async {
    http.Request? sent;

    await http.runWithClient(
      () => request('/users/me',
          method: 'DELETE', body: {'password': 'seminari7'}, token: 't'),
      () => MockClient((req) async {
        sent = req;
        return http.Response('', 204);
      }),
    );

    expect(sent!.method, 'DELETE');
    expect(sent!.url.path, '/users/me');
    expect(jsonDecode(sent!.body), {'password': 'seminari7'});
    expect(sent!.headers['Content-Type'], contains('application/json'));
    expect(sent!.headers['Authorization'], 'Bearer t');
  });

  test('un DELETE sin cuerpo sigue yendo sin cuerpo y sin Content-Type',
      () async {
    http.Request? sent;

    await http.runWithClient(
      () => request('/users/me/avatar', method: 'DELETE', token: 't'),
      () => MockClient((req) async {
        sent = req;
        return http.Response('', 204);
      }),
    );

    expect(sent!.body, isEmpty);
    expect(sent!.headers.containsKey('Content-Type'), isFalse);
  });
}
