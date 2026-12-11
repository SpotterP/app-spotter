// Este archivo usa widgets de material.dart, que Flutter 3.50 marca como obsoleto (el mismo aviso que
// tiene el resto de la app). Se silencia aquí para que este test no sume incidencias nuevas.
// ignore_for_file: deprecated_member_use

import 'package:app_spotter/providers/auth_provider.dart';
import 'package:app_spotter/screens/plan_screen.dart';
import 'package:app_spotter/services/http_client.dart';
import 'package:app_spotter/theme/app_theme.dart';
import 'package:app_spotter/widgets/trained_month.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

// Los días entrenados en Plan > Mes (tarjeta #136, ahora dentro de Plan)
void main() {
  final now = DateTime.now();
  final thisMonth = DateTime(now.year, now.month);
  final previousMonth = DateTime(now.year, now.month - 1);

  late List<String> requested;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
    requested = [];
  });

  // days: los días entrenados de cada mes (clave AAAA-MM). failing: la API de los días falla
  Future<void> openMonth(WidgetTester tester, {Map<String, List<String>> days = const {}, bool failing = false}) async {
    tester.view.physicalSize = const Size(390, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final auth = AuthProvider(
      httpRequest: (path, {method = 'GET', body, token}) async {
        if (path.startsWith('/users/me/sessions/days')) {
          if (failing) throw ApiException('No se pudo cargar', 500);
          final month = path.split('month=').last;
          requested.add(month);
          return {'days': days[month] ?? <String>[]};
        }
        return {
          'workouts': [
            {'_id': 'w1', 'name': 'Pierna', 'days': ['MONDAY'], 'exercises': <dynamic>[]},
          ],
        };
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
    await tester.tap(find.text('Mes'));
    await tester.pumpAndSettle();
  }

  // Las fichas de los días llevan su etiqueta de accesibilidad: "Día 3, entrenado", "Día 3, hoy"…
  Finder cell(Pattern label) => find.byWidgetPredicate((w) {
        if (w is! Semantics) return false;
        final text = w.properties.label;
        return text != null && (label is RegExp ? label.hasMatch(text) : text == label);
      });

  String day(DateTime month, int n) => '${monthKey(month)}-${n.toString().padLeft(2, '0')}';

  testWidgets('los días entrenados salen marcados y los demás no', (tester) async {
    // El 1 y el 3 del mes, salvo que uno sea hoy (hoy tiene su propio estado)
    final marked = [1, 3].where((n) => n != now.day).toList();
    await openMonth(tester, days: {monthKey(thisMonth): [for (final n in marked) day(thisMonth, n)]});

    expect(requested, contains(monthKey(thisMonth)));
    for (final n in marked) {
      expect(cell(RegExp('^Día $n, .*entrenado')), findsOneWidget);
    }
    expect(cell(RegExp(r'entrenado')), findsNWidgets(marked.length));
  });

  testWidgets('un mes sin entrenamientos no marca ningún día', (tester) async {
    await openMonth(tester);

    expect(cell(RegExp(r'entrenado')), findsNothing);
  });

  testWidgets('al pasar al mes anterior se ven sus días entrenados', (tester) async {
    await openMonth(tester, days: {
      monthKey(thisMonth): [day(thisMonth, 1)],
      monthKey(previousMonth): [day(previousMonth, 10), day(previousMonth, 11)],
    });

    await tester.tap(find.byTooltip('Mes anterior'));
    await tester.pumpAndSettle();

    expect(requested, contains(monthKey(previousMonth)));
    expect(cell(RegExp(r'^Día 10, .*entrenado')), findsOneWidget);
    expect(cell(RegExp(r'^Día 11, .*entrenado')), findsOneWidget);
    expect(cell(RegExp(r'entrenado')), findsNWidgets(2));
  });

  testWidgets('si no se pueden cargar los días, sale un mensaje y no un calendario sin marcas', (tester) async {
    await openMonth(tester, failing: true);

    expect(find.text('No se pudo cargar'), findsWidgets);
    expect(cell('Día 1'), findsNothing);
    // El panel con las rutinas se ve igual
    expect(find.text('Asignar rutina'), findsOneWidget);
  });
}
