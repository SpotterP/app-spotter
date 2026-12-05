import 'dart:convert';

import 'package:app_spotter/providers/auth_provider.dart';
import 'package:app_spotter/services/http_client.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

// Descargar un archivo de la API: los bytes tal cual (un CSV no es JSON), con el token y renovándolo si caduca (tarjeta #64)
void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues(
        {'token': 't', 'refreshToken': 'r'});
  });

  const csv =
      'fecha,ejercicio,repeticiones,peso\n2026-11-21,Sentadilla,10,60\n';

  test(
      'downloadFile devuelve los bytes tal cual, con el token, aunque no sean JSON',
      () async {
    http.Request? sent;

    final bytes = await http.runWithClient(
      () => downloadFile('/users/me/export?format=csv', token: 't'),
      () => MockClient((req) async {
        sent = req;
        return http.Response(csv, 200, headers: {'content-type': 'text/csv'});
      }),
    );

    expect(utf8.decode(bytes), csv);
    expect(sent!.url.path, '/users/me/export');
    expect(sent!.url.queryParameters['format'], 'csv');
    expect(sent!.headers['Authorization'], 'Bearer t');
  });

  test('si la API responde un error, lanza su mensaje', () async {
    final call = http.runWithClient(
      () => downloadFile('/users/me/export?format=xml', token: 't'),
      () => MockClient((req) async => http.Response(
          jsonEncode({'message': 'format debe ser json o csv'}), 422)),
    );

    await expectLater(
        call,
        throwsA(isA<ApiException>()
            .having((e) => e.message, 'message', 'format debe ser json o csv')
            .having((e) => e.status, 'status', 422)));
  });

  test('sin conexión, lo dice con status 0', () async {
    final call = http.runWithClient(
      () => downloadFile('/users/me/export', token: 't'),
      () => MockClient((req) async => throw http.ClientException('sin red')),
    );

    await expectLater(call,
        throwsA(isA<ApiException>().having((e) => e.status, 'status', 0)));
  });

  test(
      'authorizedDownload manda el token de la sesión; si caduca (401), renueva y repite',
      () async {
    final tokens = <String?>[];
    final auth = AuthProvider(
      httpDownload: (path, {token}) async {
        tokens.add(token);
        if (token == 'viejo') throw ApiException('Token caducado', 401);
        return utf8.encode(csv);
      },
      httpRequest: (path, {method = 'GET', body, token}) async =>
          {'token': 'nuevo', 'refreshToken': 'r2'},
    );
    auth.token = 'viejo';
    auth.refreshToken = 'r';

    final bytes = await auth.authorizedDownload('/users/me/export?format=csv');

    expect(utf8.decode(bytes), csv);
    expect(tokens, ['viejo', 'nuevo']);
  });
}
