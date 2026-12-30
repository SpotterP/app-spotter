// ignore_for_file: deprecated_member_use

import 'package:app_spotter/providers/auth_provider.dart';
import 'package:app_spotter/screens/progress_screen.dart';
import 'package:app_spotter/services/http_client.dart';
import 'package:app_spotter/widgets/session_tile.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

// Escenarios de la tarjeta #292: agrupar y compactar el historial de sesiones en Progreso
// y permitir llegar directamente a una sesión por fecha o rutina sin desplazarse por una lista enorme.
void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({'token': 't', 'refreshToken': 'r'});
  });

  final sessions = [
    {'_id': 's1', 'workout': 'w1', 'startedAt': '2026-12-20T12:00:00.000Z', 'exercises': []},
    {'_id': 's2', 'workout': null, 'startedAt': '2026-12-15T12:00:00.000Z', 'exercises': []},
    {'_id': 's3', 'workout': 'w1', 'startedAt': '2026-11-28T12:00:00.000Z', 'exercises': []},
    {'_id': 's4', 'workout': null, 'startedAt': '2026-11-10T12:00:00.000Z', 'exercises': []},
    {'_id': 's5', 'workout': 'w1', 'startedAt': '2026-10-04T12:00:00.000Z', 'exercises': []},
  ];

  Future<void> openHistory(WidgetTester tester) async {
    tester.view.physicalSize = const Size(390, 2000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final auth = AuthProvider(httpRequest: (path, {method = 'GET', body, token}) async {
      if (path == '/users/me/progress') {
        return {'progress': {'totalSessions': sessions.length, 'trainedDays': [], 'exercises': []}};
      }
      if (path == '/users/me/progress/summary') {
        return {'summary': {'weeklyStreak': 2, 'weekSessions': 2, 'weeklyGoal': 4, 'records': [], 'weeks': []}};
      }
      if (path.startsWith('/users/me/sessions?')) {
        return {'sessions': sessions, 'pagination': {'hasNextPage': false}};
      }
      if (path == '/users/me/workouts') {
        return {
          'workouts': [
            {'_id': 'w1', 'name': 'Pecho ~ hombro ~ tríceps', 'days': [], 'exercises': []},
          ],
        };
      }
      throw ApiException('Sin datos', 404);
    });
    auth.token = 't';
    auth.refreshToken = 'r';

    await tester.pumpWidget(
      ChangeNotifierProvider<AuthProvider>.value(
        value: auth,
        child: const MaterialApp(home: ProgressScreen()),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 300));

    await tester.ensureVisible(find.text('Historial'));
    await tester.tap(find.text('Historial'));
    await tester.pump(const Duration(milliseconds: 300));
  }

  testWidgets('agrupa las sesiones por mes con conteo: abre el más reciente y pliega los anteriores', (tester) async {
    await openHistory(tester);

    expect(find.text('Diciembre 2026'), findsOneWidget);
    expect(find.text('Noviembre 2026'), findsOneWidget);
    expect(find.text('Octubre 2026'), findsOneWidget);
    expect(find.text('2 entrenos'), findsNWidgets(2));
    expect(find.text('1 entreno'), findsOneWidget);

    // El mes más reciente (diciembre) aparece abierto y sus sesiones son visibles
    expect(find.text('20/12/2026'), findsOneWidget);
    expect(find.text('15/12/2026'), findsOneWidget);

    // Los meses anteriores arrancan plegados para no apilar una lista interminable
    expect(find.text('4/10/2026'), findsNothing);

    // Tocar un mes plegado despliega sus sesiones
    await tester.tap(find.text('Octubre 2026'));
    await tester.pumpAndSettle();
    expect(find.text('4/10/2026'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('buscar por una fecha concreta filtra y despliega directamente esa sesión', (tester) async {
    await openHistory(tester);

    await tester.enterText(find.byKey(const ValueKey('history-search')), '4/10/2026');
    await tester.pumpAndSettle();

    expect(find.text('Octubre 2026'), findsOneWidget);
    expect(find.descendant(of: find.byType(SessionTile), matching: find.text('4/10/2026')), findsOneWidget);
    expect(find.text('Diciembre 2026'), findsNothing);
    expect(find.text('Noviembre 2026'), findsNothing);

    // Limpiar la búsqueda recupera todos los meses
    await tester.tap(find.byTooltip('Limpiar búsqueda'));
    await tester.pumpAndSettle();
    expect(find.text('Diciembre 2026'), findsOneWidget);
    expect(find.text('Noviembre 2026'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
