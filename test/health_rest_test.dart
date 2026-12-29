// Este archivo usa widgets de material.dart, que Flutter 3.50 marca como obsoleto (el mismo aviso que
// tiene el resto de la app). Se silencia aquí para que este test no sume incidencias nuevas.
// ignore_for_file: deprecated_member_use

// Importar el sueño y el HRV de Health Connect (issue #187).
// Nada toca un móvil de verdad: el adaptador es falso y la API también.

import 'package:app_spotter/models/user.dart';
import 'package:app_spotter/providers/auth_provider.dart';
import 'package:app_spotter/services/health_platform_adapter.dart';
import 'package:app_spotter/services/health_sync_service.dart';
import 'package:app_spotter/services/http_client.dart';
import 'package:app_spotter/widgets/readiness_card.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _button = 'Importar sueño y HRV de Health Connect';

// El móvil de mentira, con lo que tiene guardado Health Connect
class FakeRestAdapter implements HealthPlatformAdapter {
  HealthAvailability deviceAvailability = HealthAvailability.available;
  // Si ya hay permiso y lo que contesta la persona cuando se le pide
  bool allowed = false;
  bool answer = true;
  List<SleepPiece> sleep = [];
  List<double> hrv = [];
  Object? readError;
  int reads = 0;
  // Las horas entre las que se ha leído
  DateTime? from;
  DateTime? to;

  @override
  Future<HealthAvailability> availability() async => deviceAvailability;

  @override
  Future<bool> hasRestPermission() async => allowed;

  @override
  Future<bool> requestRestPermission() async => allowed = answer;

  @override
  Future<List<SleepPiece>> readSleep(DateTime from, DateTime to) async {
    reads++;
    if (readError != null) throw readError!;
    this.from = from;
    this.to = to;
    return sleep;
  }

  @override
  Future<List<double>> readHrv(DateTime from, DateTime to) async => hrv;

  @override
  Future<bool> requestWorkoutPermission() async => false;

  @override
  Future<bool> writeStrengthWorkout({required String title, required DateTime start, required DateTime end}) async => false;
}

// Un rato de la noche del 28 al 29 de diciembre
SleepPiece _piece(int day, int hour, int minute, int minutes, {String app = 'reloj', bool awake = false}) {
  final start = DateTime(2026, 12, day, hour, minute);
  return SleepPiece(app: app, start: start, end: start.add(Duration(minutes: minutes)), awake: awake);
}

void main() {
  late FakeRestAdapter adapter;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    adapter = FakeRestAdapter();
  });

  group('la última noche', () {
    final now = DateTime(2026, 12, 29, 18, 30);

    test('se lee solo desde ayer a las 18:00 hasta hoy a las 12:00', () async {
      await HealthSyncService(adapter: adapter).lastNight(now);

      expect(adapter.from, DateTime(2026, 12, 28, 18));
      expect(adapter.to, DateTime(2026, 12, 29, 12));
    });

    test('si aún es por la mañana, se lee hasta ahora', () async {
      await HealthSyncService(adapter: adapter).lastNight(DateTime(2026, 12, 29, 7, 15));

      expect(adapter.to, DateTime(2026, 12, 29, 7, 15));
    });

    test('las horas dormidas no cuentan los ratos despierto y el HRV es la media', () async {
      adapter.sleep = [_piece(28, 23, 0, 480), _piece(29, 3, 0, 30, awake: true)];
      adapter.hrv = [60, 65];

      final night = await HealthSyncService(adapter: adapter).lastNight(now);

      expect(night.sleepHours, 7.5);
      expect(night.hrvMs, 63);
    });

    test('si duerme en dos ratos, se suman', () async {
      adapter.sleep = [_piece(28, 23, 0, 180), _piece(29, 3, 0, 240)];

      expect((await HealthSyncService(adapter: adapter).lastNight(now)).sleepHours, 7);
    });

    test('si el reloj y el móvil guardan la misma noche, no se cuenta dos veces', () async {
      adapter.sleep = [_piece(28, 23, 0, 420), _piece(28, 23, 10, 400, app: 'movil')];

      expect((await HealthSyncService(adapter: adapter).lastNight(now)).sleepHours, 7);
    });

    test('sin datos no se inventa ningún valor', () async {
      final night = await HealthSyncService(adapter: adapter).lastNight(now);

      expect(night.sleepHours, isNull);
      expect(night.hrvMs, isNull);
    });
  });

  group('la tarjeta de readiness', () {
    // Las señales que tiene guardadas la API y lo que se le ha mandado
    late Map<String, dynamic> saved;
    late List<Map<String, dynamic>> posted;
    var saveWorks = true;

    setUp(() {
      saved = {};
      posted = [];
      saveWorks = true;
    });

    Future<void> open(WidgetTester tester) async {
      final auth = AuthProvider(
        httpRequest: (path, {method = 'GET', body, token}) async {
          if (path == '/users/me/readiness/signals') {
            if (!saveWorks) throw ApiException('No se puede conectar', 0);
            posted.add(body!);
            saved.addAll(body);
            return {'signal': {}};
          }
          // Como la API: dice qué falta según lo que tenga guardado
          return {
            'readiness': {
              'date': '2026-12-29',
              'level': null,
              'enoughData': false,
              'recommendation': null,
              'summary': 'Resumen de hoy.',
              'signals': <dynamic>[],
              'missing': [
                if (saved['sleepHours'] == null) 'sleep',
                if (saved['hrvMs'] == null) 'hrv' else 'hrv_baseline',
                if (saved['mood'] == null) 'mood',
              ],
              'note': '',
            }
          };
        },
      );
      auth.user = User(id: 'u1', name: 'Marta', email: 'marta@example.com', role: 'USER');
      auth.token = 't';
      auth.refreshToken = 'r';

      await tester.pumpWidget(
        ChangeNotifierProvider<AuthProvider>.value(
          value: auth,
          child: MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: ReadinessCard(canAdjust: false, onApply: (_) {}, healthService: HealthSyncService(adapter: adapter)),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('al dar permiso se importa la última noche y se manda a mi cuenta', (tester) async {
      adapter.sleep = [_piece(28, 23, 0, 450)];
      adapter.hrv = [62];
      await open(tester);
      // Antes de dar permiso no se lee nada
      expect(adapter.reads, 0);

      await tester.tap(find.text(_button));
      await tester.pumpAndSettle();

      expect(posted.single['sleepHours'], 7.5);
      expect(posted.single['hrvMs'], 62);
      expect(posted.single['source'], 'HEALTH_CONNECT');
      expect(posted.single['date'], matches(r'^\d{4}-\d{2}-\d{2}$'));
      expect(find.text('Importado de Health Connect: 7,5 h de sueño y HRV de 62 ms.'), findsOneWidget);
      expect(find.text(_button), findsNothing);
    });

    testWidgets('con el permiso ya dado se importa solo al abrir', (tester) async {
      adapter.allowed = true;
      adapter.sleep = [_piece(28, 23, 0, 480)];
      adapter.hrv = [62];
      await open(tester);

      expect(posted.single['sleepHours'], 8);
      expect(find.text(_button), findsNothing);
    });

    testWidgets('si no hay HRV se guarda el sueño y se dice que falta', (tester) async {
      adapter.allowed = true;
      adapter.sleep = [_piece(28, 23, 0, 450)];
      await open(tester);

      expect(posted.single['sleepHours'], 7.5);
      expect(posted.single.containsKey('hrvMs'), isFalse);
      expect(find.text('Importado de Health Connect: 7,5 h de sueño. Health Connect no tiene HRV de anoche.'), findsOneWidget);
    });

    testWidgets('si no hay nada de anoche no se manda nada y se dice qué falta', (tester) async {
      adapter.allowed = true;
      await open(tester);

      expect(posted, isEmpty);
      expect(find.text('Health Connect no tiene sueño ni HRV de anoche.'), findsOneWidget);
      expect(find.textContaining('Te falta: tus horas de sueño, tu HRV de hoy'), findsOneWidget);
    });

    testWidgets('si deniego el permiso no se lee nada y puedo apuntarlo a mano', (tester) async {
      adapter.answer = false;
      await open(tester);

      await tester.tap(find.text(_button));
      await tester.pumpAndSettle();

      expect(adapter.reads, 0);
      expect(find.text('No has dado permiso para leer tu descanso. Puedes apuntar tus horas a mano.'), findsOneWidget);

      await tester.enterText(find.byKey(const ValueKey('sleep-field')), '6');
      await tester.tap(find.text('Guardar'));
      await tester.pumpAndSettle();
      expect(posted.single['sleepHours'], 6);
      expect(posted.single['source'], 'MANUAL');
    });

    testWidgets('lo que ya he apuntado a mano no se cambia', (tester) async {
      saved['sleepHours'] = 6;
      adapter.allowed = true;
      adapter.sleep = [_piece(28, 23, 0, 480)];
      adapter.hrv = [62];
      await open(tester);

      expect(posted.single['hrvMs'], 62);
      expect(posted.single.containsKey('sleepHours'), isFalse);
    });

    testWidgets('si falla la lectura o la API, se avisa y la tarjeta sigue funcionando', (tester) async {
      adapter.allowed = true;
      adapter.readError = StateError('plugin roto');
      await open(tester);
      expect(find.textContaining('No se ha podido importar tu descanso'), findsOneWidget);
      expect(find.text('Resumen de hoy.'), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
      adapter.readError = null;
      adapter.sleep = [_piece(28, 23, 0, 480)];
      saveWorks = false;
      await open(tester);
      expect(find.textContaining('No se ha podido importar tu descanso'), findsOneWidget);
    });

    testWidgets('sin Health Connect o en iPhone no se ofrece importar', (tester) async {
      adapter.deviceAvailability = HealthAvailability.healthConnectMissing;
      await open(tester);
      expect(find.text(_button), findsNothing);

      await tester.pumpWidget(const SizedBox());
      adapter.deviceAvailability = HealthAvailability.available;
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      await open(tester);
      expect(find.text(_button), findsNothing);
      debugDefaultTargetPlatformOverride = null;
    });
  });
}
