import 'dart:convert';

import 'package:app_spotter/providers/auth_provider.dart';
import 'package:app_spotter/services/http_client.dart';
import 'package:app_spotter/services/import_service.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

// Importar mis datos: lo que se manda a la API y cómo se cuenta lo importado (tarjeta #123)
void main() {
  late List<Map<String, dynamic>> calls;
  // Lo que responde la API. Si es una excepción, la lanza
  late Object response;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({'token': 't', 'refreshToken': 'r'});
    calls = [];
    response = {'routines': 1, 'sessions': 2, 'bodyWeights': 1};
  });

  AuthProvider newAuth() {
    final auth = AuthProvider(
      httpRequest: (path, {method = 'GET', body, token}) async {
        calls.add({'path': path, 'method': method, 'body': body});
        if (response is Exception) throw response as Exception;

        return response;
      },
    );
    auth.token = 't';
    auth.refreshToken = 'r';

    return auth;
  }

  test('manda el archivo tal cual a POST /users/me/import y cuenta lo importado', () async {
    final file = utf8.encode('{"routines":[{"name":"Pierna"}],"sessions":[],"bodyWeights":[]}');

    final result = await ImportService.importData(newAuth(), file);

    expect(calls.single['path'], '/users/me/import');
    expect(calls.single['method'], 'POST');
    expect(calls.single['body'], {'routines': [{'name': 'Pierna'}], 'sessions': [], 'bodyWeights': []});
    expect([result.routines, result.sessions, result.bodyWeights], [1, 2, 1]);
  });

  test('un archivo que no es JSON se rechaza sin llamar a la API', () async {
    await expectLater(
      ImportService.importData(newAuth(), utf8.encode('esto no es json')),
      throwsA(isA<ApiException>().having((e) => e.message, 'mensaje', 'El archivo no es un JSON de Spotter')),
    );
    expect(calls, isEmpty);
  });

  test('un JSON que no es un objeto (una lista) también se rechaza', () async {
    await expectLater(ImportService.importData(newAuth(), utf8.encode('[1,2]')), throwsA(isA<ApiException>()));
    expect(calls, isEmpty);
  });

  test('si la API dice 422, sale su motivo', () async {
    response = ApiException('El ejercicio "Sentadilla fantasma" no existe', 422);

    await expectLater(
      ImportService.importData(newAuth(), utf8.encode('{"routines":[]}')),
      throwsA(isA<ApiException>().having((e) => e.status, 'status', 422).having((e) => e.message, 'mensaje', contains('fantasma'))),
    );
  });

  group('el aviso', () {
    test('cuenta lo importado, en singular y en plural', () {
      expect(ImportResult(routines: 1, sessions: 2, bodyWeights: 1).message, 'Importado: 1 rutina, 2 entrenamientos y 1 peso');
    });

    test('si no hay nada nuevo, lo dice', () {
      expect(ImportResult(routines: 0, sessions: 0, bodyWeights: 0).message, 'No había nada nuevo que importar');
    });

    test('una respuesta sin algún campo cuenta 0', () {
      final result = ImportResult.fromJson({'routines': 3});

      expect([result.routines, result.sessions, result.bodyWeights], [3, 0, 0]);
    });
  });
}
