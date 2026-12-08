import 'package:app_spotter/providers/auth_provider.dart';
import 'package:app_spotter/services/auth_service.dart';
import 'package:app_spotter/services/progress_service.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

// La petición del resumen del Progreso (racha, récords y volumen por semana) y lo que se lee de la respuesta.
// La petición se sustituye por una falsa para no salir a la red.
void main() {
  AuthProvider loggedIn(ApiRequest httpRequest) {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({'token': 'token-ana', 'refreshToken': 'refresh-ana'});

    final auth = AuthProvider(httpRequest: httpRequest);
    auth.token = 'token-ana';
    auth.refreshToken = 'refresh-ana';
    return auth;
  }

  test('pide /users/me/progress/summary y lee la racha, los récords y las semanas', () async {
    final called = <String>[];

    final auth = loggedIn((path, {method = 'GET', body, token}) async {
      called.add(path);
      return {
        'summary': {
          'streak': 3,
          'weeklyStreak': 4,
          'weekSessions': 2,
          'weeklyGoal': 3,
          'records': [
            {'exercise': {'_id': 'e1', 'name': 'Sentadilla'}, 'weight': 85, 'date': '2026-12-02T17:30:00.000Z'},
          ],
          'weeks': [
            {'weekStart': '2026-11-23', 'volume': 1800},
            {'weekStart': '2026-11-30', 'volume': 2400.5},
          ],
        },
      };
    });

    final summary = await ProgressService.summary(auth);

    expect(called, ['/users/me/progress/summary']);
    expect(summary.streak, 3);
    expect(summary.weeklyStreak, 4);
    expect(summary.weekSessions, 2);
    expect(summary.weeklyGoal, 3);
    expect(summary.records.single.name, 'Sentadilla');
    expect(summary.records.single.weight, 85);
    expect(summary.weeks.map((w) => w.volume), [1800, 2400.5]);
    // El lunes se lee como día local, sin saltar de día
    expect(summary.weeks.first.weekStart, DateTime(2026, 11, 23));
    expect(summary.isEmpty, isFalse);
  });

  test('sin entrenamientos el resumen viene vacío', () async {
    final auth = loggedIn((path, {method = 'GET', body, token}) async => {
          'summary': {'streak': 0, 'weeklyStreak': 0, 'weekSessions': 0, 'weeklyGoal': 3, 'records': [], 'weeks': []},
        });

    final summary = await ProgressService.summary(auth);

    expect(summary.isEmpty, isTrue);
  });
}
