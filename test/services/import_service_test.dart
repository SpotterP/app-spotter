import 'dart:convert';

import 'package:app_spotter/models/workout.dart';
import 'package:app_spotter/providers/auth_provider.dart';
import 'package:app_spotter/services/http_client.dart';
import 'package:app_spotter/services/import_service.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

// Importar entrenamientos en formatos ajenos (tarjeta #261, S2): el JSON de Spotter se manda
// tal cual, y el CSV/TSV/JSON de otras apps (Hevy, Strong, genérico) se convierte a un payload
// válido de POST /users/me/import emparejando los ejercicios con el catálogo.
void main() {
  late List<Map<String, dynamic>> calls;
  // Lo que responde la API. Si es una excepción, la lanza
  late Object response;
  // El catálogo que sirve GET /exercises al loader por defecto
  late List<Map<String, dynamic>> catalogJson;

  final catalog = [
    Exercise(id: 'ex-press', name: 'Press banca', nameEn: 'Bench Press'),
    Exercise(id: 'ex-sentadilla', name: 'Sentadilla', nameEn: 'Squat'),
  ];

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({'token': 't', 'refreshToken': 'r'});
    calls = [];
    response = {'routines': 0, 'sessions': 1, 'bodyWeights': 0};
    catalogJson = [
      {'_id': 'ex-press', 'name': 'Press banca', 'nameEn': 'Bench Press'},
      {'_id': 'ex-sentadilla', 'name': 'Sentadilla', 'nameEn': 'Squat'},
    ];
  });

  AuthProvider newAuth() {
    final auth = AuthProvider(
      httpRequest: (path, {method = 'GET', body, token}) async {
        calls.add({'path': path, 'method': method, 'body': body});
        if (response is Exception) throw response as Exception;
        if (path.startsWith('/exercises')) {
          return {'exercises': catalogJson, 'pagination': {'hasNextPage': false}};
        }

        return response;
      },
    );
    auth.token = 't';
    auth.refreshToken = 'r';

    return auth;
  }

  Future<Map<String, dynamic>?> postBody() async {
    final posts = calls.where((c) => c['path'] == '/users/me/import');
    return posts.isEmpty ? null : posts.single['body'] as Map<String, dynamic>?;
  }

  group('JSON de Spotter (compatibilidad total)', () {
    test('se manda tal cual y no toca el catálogo', () async {
      final file = utf8.encode('{"routines":[{"name":"Pierna"}],"sessions":[],"bodyWeights":[]}');
      var catalogTouched = false;

      final result = await ImportService.importData(
        newAuth(),
        file,
        catalogLoader: () async {
          catalogTouched = true;
          return catalog;
        },
      );

      expect(calls.single['path'], '/users/me/import');
      expect(calls.single['body'], {'routines': [{'name': 'Pierna'}], 'sessions': [], 'bodyWeights': []});
      expect(catalogTouched, isFalse);
      expect(result.skipped, 0);
    });

    test('un archivo de Spotter con solo sesiones pasa tal cual añadiendo routines: []', () async {
      final text = '{"sessions":[{"startedAt":"2025-12-30T10:00:00.000Z","finishedAt":"2025-12-30T11:00:00.000Z",'
          '"exercises":[{"exercise":"aaa","sets":[{"reps":8,"weight":80}]}]}]}';

      await ImportService.importData(newAuth(), utf8.encode(text), catalogLoader: () async => catalog);

      expect(calls.single['body'], {
        'routines': [],
        'sessions': [
          {
            'startedAt': '2025-12-30T10:00:00.000Z',
            'finishedAt': '2025-12-30T11:00:00.000Z',
            'exercises': [
              {
                'exercise': 'aaa',
                'sets': [
                  {'reps': 8, 'weight': 80},
                ],
              },
            ],
          },
        ],
      });
    });
  });

  group('CSV de Hevy', () {
    const header =
        'title,start_time,end_time,description,exercise_title,superset_id,exercise_notes,set_index,set_type,weight_kg,weight_lbs,reps,distance_km,duration_seconds,rpe';

    test('convierte lbs a kg, tipa las series y manda un payload válido', () async {
      final csv = '$header\n'
          'Push,"30 Dec 2025, 10:15","30 Dec 2025, 11:00",,"Press banca",,,1,warmup,,45,5,,,7\n';

      final result = await ImportService.importData(
        newAuth(),
        utf8.encode(csv),
        catalogLoader: () async => catalog,
      );

      final body = await postBody();
      expect(body!['routines'], []);
      final sessions = body['sessions'] as List;
      expect(sessions.length, 1);
      expect(sessions.single['startedAt'], DateTime(2025, 12, 30, 10, 15).toUtc().toIso8601String());
      expect(sessions.single['finishedAt'], DateTime(2025, 12, 30, 11, 0).toUtc().toIso8601String());
      final exercises = sessions.single['exercises'] as List;
      expect(exercises.single['exercise'], 'ex-press');
      expect(exercises.single['sets'].single, {'reps': 5, 'weight': 20.41, 'rpe': 7, 'type': 'WARMUP'});
      expect(result.skipped, 0);
      expect(result.message, isNot(contains('Omitidos')));
    });

    test('si falta end_time, finishedAt iguala a startedAt', () async {
      final csv = '$header\n'
          'Push,"30 Dec 2025, 10:15",,,"Press banca",,,1,normal,80,,8,,,\n';

      await ImportService.importData(newAuth(), utf8.encode(csv), catalogLoader: () async => catalog);

      final sessions = (await postBody())!['sessions'] as List;
      expect(sessions.single['finishedAt'], sessions.single['startedAt']);
    });

    test('los ejercicios que no están en el catálogo se omiten y se cuentan', () async {
      final csv = '$header\n'
          'Push,"01/02/2026 10:15","01/02/2026 11:00",,"Press banca",,,1,normal,80,,8,,,\n'
          'Push,"01/02/2026 10:15","01/02/2026 11:00",,"Sentadilla",,,1,normal,100,,5,,,\n'
          'Push,"01/02/2026 10:15","01/02/2026 11:00",,"Curl fantasma",,,1,normal,20,,10,,,\n';

      final result = await ImportService.importData(
        newAuth(),
        utf8.encode(csv),
        catalogLoader: () async => catalog,
      );

      final sessions = (await postBody())!['sessions'] as List;
      expect((sessions.single['exercises'] as List).length, 2);
      expect(result.skipped, 1);
      expect(result.message, contains('omitido'));
    });

    test('si no casa ningún ejercicio, error 422 claro y no se llama a la API', () async {
      final csv = '$header\n'
          'Push,"01/02/2026 10:15","01/02/2026 11:00",,"Ejercicio fantasma",,,1,normal,80,,8,,,\n';

      await expectLater(
        ImportService.importData(newAuth(), utf8.encode(csv), catalogLoader: () async => catalog),
        throwsA(isA<ApiException>().having((e) => e.status, 'status', 422).having((e) => e.message, 'mensaje', contains('catálogo'))),
      );
      expect(calls, isEmpty);
    });
  });

  group('JSON de otras apps', () {
    test('una lista de entrenamientos se resuelve contra el catálogo', () async {
      final text = jsonEncode([
        {
          'title': 'Pierna',
          'start_time': '2025-12-30T09:00:00.000Z',
          'exercises': [
            {
              'title': 'Sentadilla',
              'sets': [
                {'weight_kg': 100, 'reps': 5},
              ],
            },
          ],
        },
      ]);

      await ImportService.importData(newAuth(), utf8.encode(text), catalogLoader: () async => catalog);

      final body = await postBody();
      expect(body!['routines'], []);
      final sessions = body['sessions'] as List;
      expect(sessions.single['startedAt'], '2025-12-30T09:00:00.000Z');
      expect((sessions.single['exercises'] as List).single['exercise'], 'ex-sentadilla');
      expect((sessions.single['exercises'] as List).single['sets'].single, {'reps': 5, 'weight': 100.0});
    });
  });

  group('archivos que no se pueden leer', () {
    test('texto basura se rechaza con el mensaje de siempre', () async {
      await expectLater(
        ImportService.importData(newAuth(), utf8.encode('esto no es json')),
        throwsA(isA<ApiException>().having((e) => e.message, 'mensaje', 'El archivo no es un JSON de Spotter').having((e) => e.status, 'status', 422)),
      );
      expect(calls, isEmpty);
    });

    test('una lista JSON que no son entrenamientos se rechaza', () async {
      await expectLater(ImportService.importData(newAuth(), utf8.encode('[1,2]')), throwsA(isA<ApiException>()));
      expect(calls, isEmpty);
    });
  });

  group('bytes con acentos en Latin-1', () {
    test('se decodifican y el ejercicio empareja sin acentos', () async {
      final bytes = latin1.encode('fecha,ejercicio,repeticiones,peso\n2026-01-05,Ejercicio á,5,10');
      catalogJson = [
        {'_id': 'ex-a', 'name': 'Ejercicio a'},
      ];

      final result = await ImportService.importData(newAuth(), bytes, catalogLoader: () async => [Exercise(id: 'ex-a', name: 'Ejercicio a')]);

      expect(result.skipped, 0);
      final sessions = (await postBody())!['sessions'] as List;
      expect((sessions.single['exercises'] as List).single['exercise'], 'ex-a');
    });
  });

  group('loader de catálogo por defecto', () {
    test('pide GET /exercises paginado cuando no se pasa catalogLoader', () async {
      final csv = 'fecha,ejercicio,repeticiones,peso\n2025-12-30,Press banca,8,80\n';

      final result = await ImportService.importData(newAuth(), utf8.encode(csv));

      final exerciseCalls = calls.where((c) => c['path'].startsWith('/exercises'));
      expect(exerciseCalls.length, 1);
      expect(await postBody(), isNotNull);
      expect(result.skipped, 0);
    });
  });
}