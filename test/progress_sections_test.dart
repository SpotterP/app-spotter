import 'package:app_spotter/providers/auth_provider.dart';
import 'package:app_spotter/screens/progress_photos_screen.dart';
import 'package:app_spotter/screens/progress_screen.dart';
import 'package:app_spotter/services/http_client.dart';
import 'package:app_spotter/theme/app_theme.dart';
import 'package:app_spotter/widgets/body_measurements_card.dart';
import 'package:app_spotter/widgets/body_weight_card.dart';
import 'package:app_spotter/widgets/muscle_ranks_card.dart';
import 'package:app_spotter/widgets/period_muscles_card.dart';
import 'package:app_spotter/widgets/progress/soreness_view.dart';
import 'package:app_spotter/widgets/weekly_bars_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  // La letra real de la app: la de prueba es mucho más ancha y daría desbordes que no existen
  setUpAll(() async {
    final font = FontLoader('Hanken Grotesk')..addFont(rootBundle.load('assets/fonts/HankenGrotesk-Regular.ttf'));
    await font.load();
  });

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({'token': 't', 'refreshToken': 'r'});
  });

  Future<void> open(WidgetTester tester, {Size size = const Size(420, 2000), double textScale = 1, ThemeData? theme}) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = textScale;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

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

    await tester.pumpWidget(ChangeNotifierProvider<AuthProvider>.value(value: auth, child: MaterialApp(theme: theme, home: const ProgressScreen())));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 300));
  }

  Future<void> go(WidgetTester tester, String tab) async {
    await tester.tap(find.text(tab));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(milliseconds: 400));
  }

  testWidgets('cabecera y cuatro pestañas, con Fuerza de entrada', (tester) async {
    await open(tester);

    expect(find.text('Tu progreso'), findsOneWidget);
    for (final tab in ['Fuerza', 'Cuerpo', 'Medidas', 'Historial']) {
      expect(find.text(tab), findsOneWidget);
    }
    expect(find.text('Resumen'), findsNothing);
    expect(find.text('Tus ejercicios'), findsOneWidget);
    expect(find.text('Sentadilla'), findsOneWidget);
    expect(find.text('Logros'), findsOneWidget);
  });

  testWidgets('Cuerpo tiene los músculos, el nivel y las molestias', (tester) async {
    await open(tester);
    await go(tester, 'Cuerpo');
    expect(find.byType(PeriodMusclesCard), findsOneWidget);

    await go(tester, 'Nivel');
    expect(find.byType(MuscleRanksCard), findsOneWidget);

    await go(tester, 'Molestias');
    expect(find.byType(SorenessView), findsOneWidget);
  });

  testWidgets('Medidas enseña peso corporal, medidas, pulsaciones y fotos', (tester) async {
    await open(tester);
    await go(tester, 'Medidas');

    expect(find.byType(BodyWeightCard), findsOneWidget);
    expect(find.byType(BodyMeasurementsCard), findsOneWidget);
    expect(find.text('Pulsaciones'), findsOneWidget);
    expect(find.text('Fotos de progreso'), findsOneWidget);
  });

  testWidgets('el acceso Fotos de progreso abre las fotos', (tester) async {
    await open(tester);
    await go(tester, 'Medidas');

    await tester.tap(find.text('Fotos de progreso'));
    await tester.pumpAndSettle();

    expect(find.byType(ProgressPhotosScreen), findsOneWidget);
  });

  testWidgets('las horas y repeticiones por semana se abren desde Fuerza', (tester) async {
    await open(tester);
    expect(find.byType(WeeklyBarsCard), findsNothing);

    await tester.tap(find.text('Ver horas, repeticiones y más semanas'));
    await tester.pumpAndSettle();

    expect(find.byType(WeeklyBarsCard), findsOneWidget);
    expect(find.text('Tus semanas'), findsOneWidget);
  });

  testWidgets('a 320 px y con letra a 1,3x ninguna sección se desborda', (tester) async {
    await open(tester, size: const Size(320, 6000), textScale: 1.3, theme: AppTheme.light());
    expect(tester.takeException(), isNull);

    for (final tab in ['Cuerpo', 'Medidas', 'Historial']) {
      await go(tester, tab);
      expect(tester.takeException(), isNull, reason: tab);
    }
  });
}
