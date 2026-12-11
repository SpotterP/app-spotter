import 'package:app_spotter/providers/auth_provider.dart';
import 'package:app_spotter/screens/progress_screen.dart';
import 'package:app_spotter/services/http_client.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({'token': 't', 'refreshToken': 'r'});
  });

  Future<void> open(WidgetTester tester) async {
    tester.view.physicalSize = const Size(420, 2000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final auth = AuthProvider(httpRequest: (path, {method = 'GET', body, token}) async {
      if (path == '/users/me/progress') return {'progress': {'totalSessions': 2, 'trainedDays': [], 'exercises': []}};
      if (path == '/users/me/progress/summary') {
        return {
          'summary': {
            'weeklyStreak': 3,
            'weekSessions': 2,
            'weeklyGoal': 4,
            'records': [],
            'weeks': [
              {'weekStart': '2026-12-07', 'volume': 8450},
            ],
          }
        };
      }
      if (path.startsWith('/users/me/sessions?')) {
        return {
          'sessions': [
            {
              '_id': 's1',
              'workoutId': 'w1',
              'startedAt': '2026-12-09T10:00:00.000Z',
              'exercises': [],
            }
          ],
          'pagination': {'hasNextPage': false},
        };
      }
      if (path == '/users/me/workouts') {
        return {
          'workouts': [
            {'_id': 'w1', 'name': 'Espalda y bíceps', 'days': [], 'exercises': []}
          ]
        };
      }
      throw ApiException('Sin datos', 500);
    });
    auth.token = 't';
    auth.refreshToken = 'r';

    await tester.pumpWidget(ChangeNotifierProvider<AuthProvider>.value(value: auth, child: const MaterialApp(home: ProgressScreen())));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 300));
  }

  testWidgets('muestra las tres cifras de cabecera y las cinco secciones', (tester) async {
    await open(tester);

    expect(find.text('RACHA'), findsOneWidget);
    expect(find.text('3 sem'), findsOneWidget);
    expect(find.text('SEMANA'), findsOneWidget);
    expect(find.text('2 de 4'), findsOneWidget);
    expect(find.text('VOLUMEN'), findsOneWidget);
    expect(find.text('8.450 kg'), findsOneWidget);

    for (final tab in ['Resumen', 'Cuerpo', 'Fuerza', 'Medidas', 'Historial']) {
      expect(find.text(tab), findsOneWidget);
    }
    expect(find.text('Últimos entrenos'), findsOneWidget);
    expect(find.text('Ver historial'), findsOneWidget);
    expect(find.text('Logros'), findsOneWidget);
  });

  testWidgets('Ver historial y las pestañas cambian de sección', (tester) async {
    await open(tester);

    await tester.tap(find.text('Ver historial'));
    await tester.pumpAndSettle();
    expect(find.text('Entrenamientos'), findsOneWidget);

    await tester.ensureVisible(find.text('Medidas'));
    await tester.tap(find.text('Medidas'));
    await tester.pumpAndSettle();
    expect(find.text('Fotos de progreso'), findsOneWidget);

    await tester.ensureVisible(find.text('Resumen'));
    await tester.tap(find.text('Resumen'));
    await tester.pumpAndSettle();
    expect(find.text('Últimos entrenos'), findsOneWidget);
  });
}
