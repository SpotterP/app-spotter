// Este archivo usa widgets de material.dart, que Flutter 3.50 marca como obsoleto (el mismo aviso que
// tiene el resto de la app). Se silencia aquí para que este test no sume incidencias nuevas.
// ignore_for_file: deprecated_member_use

import 'package:app_spotter/models/workout.dart' show weekDays;
import 'package:app_spotter/providers/auth_provider.dart';
import 'package:app_spotter/screens/plan_screen.dart';
import 'package:app_spotter/services/http_client.dart';
import 'package:app_spotter/theme/app_theme.dart';
import 'package:app_spotter/widgets/plan_week_strip.dart' show dayKey;
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

// Los días entrenados de la semana en Plan (tarjeta #136). El calendario del mes está en Progreso
void main() {
  final now = DateTime.now();
  final monday = DateTime(now.year, now.month, now.day - (now.weekday - 1));

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
  });

  // trained: los días de la semana entrenados (0 = lunes). failing: la API de los días falla
  Future<void> open(WidgetTester tester, {List<int> trained = const [], bool failing = false}) async {
    tester.view.physicalSize = const Size(390, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final auth = AuthProvider(
      httpRequest: (path, {method = 'GET', body, token}) async {
        if (path.startsWith('/users/me/sessions/days')) {
          if (failing) throw ApiException('No se pudo cargar', 500);
          final month = path.split('month=').last;
          return {
            'days': [
              for (final i in trained)
                if (dayKey(monday.add(Duration(days: i))).startsWith(month)) dayKey(monday.add(Duration(days: i))),
            ],
          };
        }
        return {'workouts': <dynamic>[], 'sessions': <dynamic>[]};
      },
    );
    auth.token = 't';
    auth.refreshToken = 'r';

    await tester.pumpWidget(
      ChangeNotifierProvider<AuthProvider>.value(
        value: auth,
        child: MaterialApp(theme: AppTheme.dark(), home: const Scaffold(body: PlanScreen())),
      ),
    );
    await tester.pumpAndSettle();
  }

  Finder done(int i) => find.descendant(of: find.byKey(Key('day-${weekDays[i].$1}')), matching: find.text('Hecho'));

  testWidgets('los días entrenados salen marcados y los demás no', (tester) async {
    await open(tester, trained: [0, 2]);

    expect(done(0), findsOneWidget);
    expect(done(2), findsOneWidget);
    expect(find.byIcon(Icons.check_rounded), findsNWidgets(2));
  });

  testWidgets('una semana sin entrenamientos no marca ningún día', (tester) async {
    await open(tester);

    expect(find.byIcon(Icons.check_rounded), findsNothing);
  });

  testWidgets('si no se pueden cargar los días, la semana se ve igual y sin marcas', (tester) async {
    await open(tester, trained: [0], failing: true);

    expect(find.byIcon(Icons.check_rounded), findsNothing);
    expect(find.byKey(const Key('day-SUNDAY')), findsOneWidget);
  });
}
