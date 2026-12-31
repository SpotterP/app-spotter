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

    await tester.ensureVisible(find.text('Fuerza'));
    await tester.tap(find.text('Fuerza'));
    await tester.pump(const Duration(milliseconds: 300));
  }

  testWidgets('el encabezado se ve entero, los conteos quedan alineados a la derecha y la última fila tiene margen inferior', (tester) async {
    await openFuerza(tester, size: const Size(360, 2200));

    final header = find.text('Ejercicios que has hecho');
    expect(header, findsOneWidget);
    final headerRect = tester.getRect(header);
    expect(headerRect.height, greaterThanOrEqualTo(16));

    // Escenario 2: todos los conteos comparten exactamente el mismo borde derecho
    // y se alinean con la parte superior de su ejercicio (tanto en 1 como en 2 líneas)
    final countLabels = ['1 vez', '5 veces', '12 veces', '4 veces', '7 veces', '2 veces'];
    final rightEdges = [for (final label in countLabels) tester.getRect(find.text(label)).right];
    for (final right in rightEdges) {
      expect(right, closeTo(rightEdges.first, 0.5));
    }

    final longExerciseRect = tester.getRect(find.text('Press de hombros con mancuerna, sentado'));
    final longCountRect = tester.getRect(find.text('12 veces'));
    expect(longCountRect.top, closeTo(longExerciseRect.top, 2.0));

    // Escenario 3: el ListView deja margen inferior generoso para no quedar tapado por la barra inferior
    final listView = tester.widget<ListView>(find.byType(ListView));
    final padding = listView.padding! as EdgeInsets;
    expect(padding.bottom, greaterThanOrEqualTo(96));
    expect(find.text('Último ejercicio de la lista'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
