import 'package:app_spotter/models/body_weight.dart';
import 'package:app_spotter/providers/auth_provider.dart';
import 'package:app_spotter/services/body_weight_service.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

// El peso corporal: el modelo, los puntos de la gráfica y las llamadas a la API (tarjeta #63)
void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues(
        {'token': 't', 'refreshToken': 'r'});
  });

  Map<String, dynamic> json(String id, double kg, String date) =>
      {'_id': id, 'weightKg': kg, 'date': date};

  test('lee un peso de la API', () {
    final w = BodyWeight.fromJson(json('b1', 78.5, '2026-12-02'));

    expect(w.id, 'b1');
    expect(w.weightKg, 78.5);
    expect(w.date, '2026-12-02');
    expect(w.day, DateTime(2026, 12, 2));
  });

  test('un peso entero (80) se lee como número con decimales', () {
    expect(
        BodyWeight.fromJson({'_id': 'b', 'weightKg': 80, 'date': '2026-12-01'})
            .weightKg,
        80.0);
  });

  test(
      'la gráfica va del peso más viejo al más nuevo, aunque la API los mande al revés',
      () {
    final points = bodyWeightPoints([
      BodyWeight.fromJson(json('b3', 77.0, '2026-12-03')),
      BodyWeight.fromJson(json('b1', 79.0, '2026-12-01')),
      BodyWeight.fromJson(json('b2', 78.0, '2026-12-02')),
    ]);

    expect(points.map((p) => p.value).toList(), [79.0, 78.0, 77.0]);
    expect(points.first.date, DateTime(2026, 12, 1));
  });

  test('sin pesos no hay puntos', () {
    expect(bodyWeightPoints([]), isEmpty);
  });

  group('llamadas a la API', () {
    late List<String> calls;
    late List<Map<String, dynamic>?> bodies;

    AuthProvider session(
        Future<dynamic> Function(String path, String method) answer) {
      final auth = AuthProvider(
        httpRequest: (path, {method = 'GET', body, token}) async {
          calls.add('$method $path');
          bodies.add(body);
          return answer(path, method);
        },
      );
      auth.token = 't';
      auth.refreshToken = 'r';
      return auth;
    }

    setUp(() {
      calls = [];
      bodies = [];
    });

    test(
        'list pide GET /users/me/body-weights y lee la lista; vacía si no hay pesos',
        () async {
      final auth = session((_, __) async => {
            'bodyWeights': [
              json('b2', 78.0, '2026-12-02'),
              json('b1', 79.0, '2026-12-01')
            ],
          });

      final weights = await BodyWeightService.list(auth);

      expect(calls, ['GET /users/me/body-weights']);
      expect(weights.map((w) => w.weightKg).toList(), [78.0, 79.0]);
      expect(
          await BodyWeightService.list(
              session((_, __) async => {'bodyWeights': []})),
          isEmpty);
    });

    test('add manda el peso y el día con POST y devuelve el peso guardado',
        () async {
      final auth = session(
          (_, __) async => {'bodyWeight': json('b9', 78.5, '2026-12-05')});

      final saved =
          await BodyWeightService.add(auth, weightKg: 78.5, date: '2026-12-05');

      expect(calls, ['POST /users/me/body-weights']);
      expect(bodies.single, {'weightKg': 78.5, 'date': '2026-12-05'});
      expect(saved.id, 'b9');
    });

    test('delete pide DELETE con el id', () async {
      final auth = session((_, __) async => null);

      await BodyWeightService.delete(auth, 'b9');

      expect(calls, ['DELETE /users/me/body-weights/b9']);
    });
  });
}
