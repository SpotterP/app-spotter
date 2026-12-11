import 'package:app_spotter/providers/auth_provider.dart';
import 'package:app_spotter/screens/progress_screen.dart';
import 'package:app_spotter/services/http_client.dart';
import 'package:app_spotter/widgets/body_measurements_card.dart';
import 'package:app_spotter/widgets/body_weight_card.dart';
import 'package:app_spotter/widgets/exercise_stats_panel.dart';
import 'package:app_spotter/widgets/muscles_card.dart';
import 'package:app_spotter/widgets/soreness_card.dart';
import 'package:app_spotter/widgets/trained_month.dart';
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
      if (path == '/users/me/progress') {
        return {
          'progress': {
            'totalSessions': 2,
            'trainedDays': [],
            'exercises': [
              {
                'exercise': {'_id': 'e1', 'name': 'Sentadilla'},
                'timesDone': 3,
              },
            ],
          }
        };
      }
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
              'workout': 'w1',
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

  testWidgets('muestra las tres cifras de cabecera y las cinco secciones (Resumen)', (tester) async {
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

  testWidgets('pestaña Cuerpo enseña la figura de músculos/recuperación y molestias', (tester) async {
    await open(tester);

    await tester.ensureVisible(find.text('Cuerpo'));
    await tester.tap(find.text('Cuerpo'));
    await tester.pump(const Duration(milliseconds: 200));

    expect(find.byType(MusclesCard), findsOneWidget);
    expect(find.byType(SorenessCard), findsOneWidget);
  });

  testWidgets('pestaña Fuerza enseña estadísticas por ejercicio', (tester) async {
    await open(tester);

    await tester.ensureVisible(find.text('Fuerza'));
    await tester.tap(find.text('Fuerza'));
    await tester.pump(const Duration(milliseconds: 200));

    expect(find.byType(ExerciseStatsPanel), findsOneWidget);
    expect(find.text('Sentadilla'), findsWidgets);
  });

  testWidgets('pestaña Medidas enseña peso corporal, medidas y fotos de progreso', (tester) async {
    await open(tester);

    await tester.ensureVisible(find.text('Medidas'));
    await tester.tap(find.text('Medidas'));
    await tester.pump(const Duration(milliseconds: 200));

    expect(find.byType(BodyWeightCard), findsOneWidget);
    expect(find.byType(BodyMeasurementsCard), findsOneWidget);
    expect(find.text('Fotos de progreso'), findsOneWidget);
  });

  testWidgets('pestaña Historial y Ver historial enseñan todos los entrenos', (tester) async {
    await open(tester);

    // Desde el chip Historial directamente
    await tester.ensureVisible(find.text('Historial'));
    await tester.tap(find.text('Historial'));
    await tester.pump(const Duration(milliseconds: 200));

    expect(find.byType(TrainedMonth), findsOneWidget);
    expect(find.text('Entrenamientos'), findsOneWidget);
    expect(find.text('Espalda y bíceps'), findsOneWidget);

    // Volver a Resumen y entrar desde Ver historial
    await tester.ensureVisible(find.text('Resumen'));
    await tester.tap(find.text('Resumen'));
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.text('Últimos entrenos'), findsOneWidget);

    await tester.tap(find.text('Ver historial'));
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.text('Entrenamientos'), findsOneWidget);
    expect(find.text('Espalda y bíceps'), findsOneWidget);
  });
}
