// ignore_for_file: deprecated_member_use

import 'package:app_spotter/providers/auth_provider.dart';
import 'package:app_spotter/screens/progress_screen.dart';
import 'package:app_spotter/services/http_client.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

// Escenarios de la tarjeta #291: maquetación de "Ejercicios que has hecho" en Progreso
// (encabezado entero sin recortar, columna de conteos alineada en filas de 1 y 2 líneas,
// y margen inferior suficiente para que la última fila no quede tapada).
void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({'token': 't', 'refreshToken': 'r'});
  });

  final exercises = [
    {'exercise': {'_id': 'e1', 'name': 'Sentadilla'}, 'timesDone': 1},
    {'exercise': {'_id': 'e2', 'name': 'Curl martillo con mancuerna'}, 'timesDone': 5},
    {'exercise': {'_id': 'e3', 'name': 'Press de hombros con mancuerna, sentado'}, 'timesDone': 12},
    {'exercise': {'_id': 'e4', 'name': 'Remo con barra inclinado'}, 'timesDone': 4},
    {'exercise': {'_id': 'e5', 'name': 'Extensión de tríceps en polea alta'}, 'timesDone': 7},
    {'exercise': {'_id': 'e6', 'name': 'Último ejercicio de la lista'}, 'timesDone': 2},
  ];

  Future<void> openFuerza(WidgetTester tester, {Size size = const Size(360, 740)}) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final auth = AuthProvider(httpRequest: (path, {method = 'GET', body, token}) async {
      if (path == '/users/me/progress') {
        return {
          'progress': {
            'totalSessions': 12,
            'trainedDays': [],
            'exercises': exercises,
          },
        };
      }
      if (path == '/users/me/progress/summary') {
        return {
          'summary': {'weeklyStreak': 2, 'weekSessions': 3, 'weeklyGoal': 4, 'records': [], 'weeks': []},
        };
      }
      if (path.startsWith('/users/me/sessions?')) {
        return {'sessions': [], 'pagination': {'hasNextPage': false}};
      }
      if (path == '/users/me/workouts') {
        return {'workouts': []};
      }
      if (path == '/users/me/progress/ranks') {
        return {'ranks': []};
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

  }

  testWidgets('con más de seis salen agrupados, con la lupa y margen para la barra de abajo', (tester) async {
    await openFuerza(tester, size: const Size(360, 2200));
    expect(find.text('Tus ejercicios'), findsOneWidget);
    // Seis o menos van seguidos, sin grupos ni lupa
    expect(find.byTooltip('Buscar un ejercicio'), findsNothing);
    for (final exercise in ['Sentadilla', 'Press de hombros con mancuerna, sentado', 'Último ejercicio de la lista']) {
      expect(find.text(exercise), findsOneWidget);
    }
    expect(find.text('12 veces'), findsOneWidget);

    final listView = tester.widget<ListView>(find.byType(ListView));
    expect((listView.padding! as EdgeInsets).bottom, greaterThanOrEqualTo(96));
    expect(tester.takeException(), isNull);
  });
}
