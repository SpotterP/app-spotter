import 'package:app_spotter/models/period_muscles.dart';
import 'package:app_spotter/providers/auth_provider.dart';
import 'package:app_spotter/services/auth_service.dart';
import 'package:app_spotter/services/progress_service.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

// La petición de los músculos del periodo: la ruta con from y to en ISO UTC, y lo que se lee de la respuesta.
// La petición se sustituye por una falsa para no salir a la red.
void main() {
  // Una sesión abierta, igual que en progress_paging_test
  AuthProvider loggedIn(ApiRequest httpRequest) {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({'token': 'token-ana', 'refreshToken': 'refresh-ana'});

    final auth = AuthProvider(httpRequest: httpRequest);
    auth.token = 'token-ana';
    auth.refreshToken = 'refresh-ana';
    return auth;
  }

  test('pide /users/me/progress/muscles con from y to en ISO UTC', () async {
    final called = <String>[];
    final range = PeriodRange(DateTime.utc(2026, 11, 30, 23), DateTime.utc(2026, 12, 7, 23));

    final auth = loggedIn((path, {method = 'GET', body, token}) async {
      called.add(path);
      return {
        'muscles': {
          'from': '2026-11-30T23:00:00.000Z',
          'to': '2026-12-07T23:00:00.000Z',
          'totalSessions': 1,
          'groups': [
            {'category': 'CHEST', 'sets': 3, 'volume': 1000, 'lastDate': '2026-12-02T17:30:00.000Z', 'exercises': []},
          ],
        },
      };
    });

    final muscles = await ProgressService.muscles(auth, range);

    expect(called, ['/users/me/progress/muscles?from=2026-11-30T23%3A00%3A00.000Z&to=2026-12-07T23%3A00%3A00.000Z']);
    expect(muscles.totalSessions, 1);
    expect(muscles.setsOf('CHEST'), 3);
  });
}
