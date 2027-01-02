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

  // Retrocede desde el mes de hoy hasta diciembre de 2026, sea cual sea la fecha en que se lance
  Future<void> goToDecember(WidgetTester tester) async {
    final now = DateTime.now();
    for (var i = 0; i < (now.year - 2026) * 12 + now.month - 12; i++) {
      await tester.tap(find.byTooltip('Mes anterior'));
      await tester.pumpAndSettle();
    }
  }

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

  testWidgets('solo sale un mes y una semana abierta, nunca la lista entera', (tester) async {
    await openHistory(tester);

    // Se abre el mes de hoy; se retrocede hasta diciembre de 2026
    await goToDecember(tester);
    expect(find.text('2 entrenos'), findsOneWidget);
    // La última semana con entrenos está abierta (la del 14 al 20)
    expect(find.byType(SessionTile), findsNWidgets(2));

    // Octubre no se ve hasta cambiar de mes
    expect(find.text('Entrenamiento libre'), findsOneWidget);
    await tester.tap(find.byTooltip('Mes anterior'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Noviembre'), findsOneWidget);
    expect(find.byType(SessionTile), findsOneWidget);

    await tester.tap(find.byKey(const Key('week-2026-11-09')));
    await tester.pumpAndSettle();
    expect(find.text('10'), findsWidgets);
    expect(find.text('Del 9 al 15 de noviembre'), findsOneWidget);
  });

  testWidgets('la lupa busca por una fecha concreta y vuelve al calendario', (tester) async {
    await openHistory(tester);

    await tester.tap(find.byTooltip('Buscar en el historial'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey('history-search')), '4/10/2026');
    await tester.pumpAndSettle();

    expect(find.byType(SessionTile), findsOneWidget);
    expect(find.text('1 entreno'), findsOneWidget);

    await tester.tap(find.byTooltip('Volver al calendario'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Buscar en el historial'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
