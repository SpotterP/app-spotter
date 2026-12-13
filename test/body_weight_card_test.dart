// Este archivo usa widgets de material.dart, que Flutter 3.50 marca como obsoleto (el mismo aviso que
// tiene el resto de la app). Se silencia aquí para que este test no sume incidencias nuevas.
// ignore_for_file: deprecated_member_use

import 'package:app_spotter/providers/auth_provider.dart';
import 'package:app_spotter/services/http_client.dart';
import 'package:app_spotter/utils/meal_math.dart';
import 'package:app_spotter/widgets/body_weight_card.dart';
import 'package:app_spotter/widgets/line_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

// La tarjeta Peso corporal de Progreso: apuntar, ver la gráfica, el vacío y los errores (tarjeta #63)
void main() {
  // Lo que tiene la API ahora, del más reciente al más viejo
  late List<Map<String, dynamic>> stored;
  late List<String> calls;
  late List<Map<String, dynamic>?> bodies;
  // Si no es null, la API rechaza el POST con este mensaje
  late String? rejectWith;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues(
        {'token': 't', 'refreshToken': 'r'});
    stored = [];
    calls = [];
    bodies = [];
    rejectWith = null;
  });

  Map<String, dynamic> weight(String id, double kg, String date) =>
      {'_id': id, 'weightKg': kg, 'date': date};

  Future<void> open(WidgetTester tester) async {
    tester.view.physicalSize = const Size(800, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final auth = AuthProvider(
      httpRequest: (path, {method = 'GET', body, token}) async {
        calls.add('$method $path');
        bodies.add(body);

        if (method == 'POST') {
          if (rejectWith != null) throw ApiException(rejectWith!, 422);
          final saved = weight('nuevo', (body!['weightKg'] as num).toDouble(),
              body['date'] as String);
          stored.insert(0, saved);
          return {'bodyWeight': saved};
        }
        if (method == 'DELETE') {
          stored.removeWhere((w) => path.endsWith('/${w['_id']}'));
          return null;
        }
        return {'bodyWeights': stored};
      },
    );
    auth.token = 't';
    auth.refreshToken = 'r';

    await tester.pumpWidget(
      ChangeNotifierProvider<AuthProvider>.value(
          value: auth,
          child: const MaterialApp(
              home: Scaffold(
                  body: SingleChildScrollView(child: BodyWeightCard())))),
    );
    await tester.pumpAndSettle();
  }

  testWidgets(
      'Marta no ha apuntado ningún peso: ve un mensaje en vez de la gráfica vacía',
      (tester) async {
    await open(tester);

    expect(
        find.textContaining('Todavía no has apuntado tu peso'), findsOneWidget);
    expect(find.byType(LineChart), findsNothing);
  });

  testWidgets('Marta tiene varios pesos: ve la gráfica y los últimos pesos',
      (tester) async {
    stored = [
      weight('b3', 77.0, '2026-12-03'),
      weight('b2', 78.0, '2026-12-02'),
      weight('b1', 79.5, '2026-12-01')
    ];
    await open(tester);

    expect(find.byType(LineChart), findsOneWidget);
    expect(find.text('77 kg'), findsWidgets);
    expect(find.text('79.5 kg'), findsWidgets);
    expect(find.textContaining('Todavía no has apuntado'), findsNothing);
  });

  testWidgets('Marta apunta su peso de hoy y lo ve en la gráfica',
      (tester) async {
    await open(tester);

    await tester.enterText(find.byType(TextField), '78,5');
    await tester.tap(find.text('Guardar'));
    await tester.pumpAndSettle();

    final post = bodies.firstWhere((b) => b != null);
    expect(post!['weightKg'], 78.5);
    expect(post['date'], dayKey(DateTime.now()));
    expect(find.byType(LineChart), findsOneWidget);
    expect(find.text('78.5 kg'), findsWidgets);
    // El campo queda vacío para el siguiente
    expect(tester.widget<TextField>(find.byType(TextField)).controller!.text,
        isEmpty);
  });

  testWidgets(
      'sin escribir nada, o con un peso imposible, sale el aviso y no se manda',
      (tester) async {
    await open(tester);

    await tester.tap(find.text('Guardar'));
    await tester.pumpAndSettle();
    expect(find.text('Escribe tu peso'), findsOneWidget);

    await tester.enterText(find.byType(TextField), '5');
    await tester.tap(find.text('Guardar'));
    await tester.pumpAndSettle();
    expect(find.textContaining('entre 20 y 400 kg'), findsOneWidget);

    expect(calls.where((c) => c.startsWith('POST')), isEmpty);
  });

  testWidgets(
      'si la API rechaza el peso, sale su mensaje y no se pierde lo escrito',
      (tester) async {
    rejectWith = 'weightKg debe ser menor o igual a 500';
    await open(tester);

    await tester.enterText(find.byType(TextField), '80');
    await tester.tap(find.text('Guardar'));
    await tester.pumpAndSettle();

    expect(find.text('weightKg debe ser menor o igual a 500'), findsOneWidget);
    expect(tester.widget<TextField>(find.byType(TextField)).controller!.text,
        '80');
  });

  testWidgets('Marta borra un peso apuntado por error y desaparece',
      (tester) async {
    stored = [
      weight('b2', 78.0, '2026-12-02'),
      weight('b1', 99.0, '2026-12-01')
    ];
    await open(tester);
    expect(find.text('99 kg'), findsWidgets);

    // La papelera del peso de 99 kg (el segundo de la lista)
    await tester.tap(find.byTooltip('Borrar este peso').last);
    await tester.pumpAndSettle();

    expect(calls, contains('DELETE /users/me/body-weights/b1'));
    expect(find.text('99 kg'), findsNothing);
  });
}
