// El mismo aviso de material.dart que tiene el resto de la app
// ignore_for_file: deprecated_member_use

import 'package:app_spotter/providers/auth_provider.dart';
import 'package:app_spotter/services/import_service.dart';
import 'package:app_spotter/utils/meal_math.dart';
import 'package:app_spotter/widgets/body_measurements_card.dart';
import 'package:app_spotter/theme/app_theme.dart';
import 'package:app_spotter/widgets/progress/value_line.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

// La tarjeta Medidas de Progreso: apuntar, la gráfica de cada medida, el vacío, el error y borrar
void main() {
  late List<Map<String, dynamic>> stored;
  late List<String> calls;
  late List<Map<String, dynamic>?> bodies;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({'token': 't', 'refreshToken': 'r'});
    stored = [];
    calls = [];
    bodies = [];
  });

  Future<void> open(WidgetTester tester) async {
    tester.view.physicalSize = const Size(400, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final auth = AuthProvider(
      httpRequest: (path, {method = 'GET', body, token}) async {
        calls.add('$method $path');
        bodies.add(body);

        if (method == 'POST') {
          stored.insert(0, {'_id': 'nuevo', ...body!});
          return {'bodyMeasurement': stored.first};
        }
        if (method == 'DELETE') {
          stored.removeWhere((m) => path.endsWith('/${m['_id']}'));
          return null;
        }
        return {'bodyMeasurements': stored};
      },
    );
    auth.token = 't';
    auth.refreshToken = 'r';

    await tester.pumpWidget(ChangeNotifierProvider.value(
      value: auth,
      child: MaterialApp(
          theme: AppTheme.dark(),
          home: const Scaffold(body: SingleChildScrollView(child: BodyMeasurementsCard()))),
    ));
    await tester.pumpAndSettle();
  }

  Future<void> add(WidgetTester tester, Map<String, String> fields) async {
    await tester.tap(find.text('Apuntar medidas'));
    await tester.pumpAndSettle();
    for (final field in fields.entries) {
      await tester.enterText(find.widgetWithText(TextField, field.key), field.value);
    }
    await tester.tap(find.text('Guardar medidas'));
    await tester.pumpAndSettle();
  }

  Future<void> openRow(WidgetTester tester, String measure) async {
    await tester.tap(find.text(measure));
    await tester.pumpAndSettle();
  }

  testWidgets('sin medidas anima a apuntar la primera', (tester) async {
    await open(tester);

    expect(find.textContaining('Apunta la primera'), findsOneWidget);
    expect(find.byType(ValueLine), findsNothing);
  });

  testWidgets('guarda solo lo rellenado, con la fecha de hoy, y sale en el historial', (tester) async {
    await open(tester);
    await add(tester, {'Cintura (cm)': '74,5', 'Brazo (cm)': '31'});

    expect(bodies.firstWhere((b) => b != null),
        {'waistCm': 74.5, 'armCm': 31.0, 'date': dayKey(DateTime.now())});
    // Las filas enseñan el último valor de cada una
    expect(find.text('74.5 cm'), findsOneWidget);
    expect(find.text('31 cm'), findsOneWidget);
    expect(find.text('Primera medida'), findsNWidgets(2));
    expect(find.text('Sin medir'), findsNWidgets(3));

    await openRow(tester, 'Cintura');
    expect(find.text('Cintura 74.5 cm, Brazo 31 cm'), findsOneWidget);
    expect(find.byType(ValueLine), findsOneWidget);
  });

  testWidgets('una cintura de 5 cm da error y no se guarda', (tester) async {
    await open(tester);
    await add(tester, {'Cintura (cm)': '5'});

    expect(find.text('Cintura: escribe una medida entre 10 y 300 cm'), findsOneWidget);
    expect(calls.where((c) => c.startsWith('POST')), isEmpty);
  });

  testWidgets('sin rellenar nada no se guarda', (tester) async {
    await open(tester);
    await add(tester, {});

    expect(find.text('Escribe al menos una medida'), findsOneWidget);
    expect(calls.where((c) => c.startsWith('POST')), isEmpty);
  });

  testWidgets('cada fila dice cuánto ha cambiado, y al tocarla se ve su historia y se borra un registro', (tester) async {
    stored = [
      {'_id': 'b', 'date': '2026-12-01', 'waistCm': 74, 'hipsCm': 95},
      {'_id': 'a', 'date': '2026-11-01', 'waistCm': 76},
    ];
    await open(tester);
    expect(find.text('2 cm menos que la vez anterior'), findsOneWidget);

    await openRow(tester, 'Cadera');
    expect(tester.widget<ValueLine>(find.byType(ValueLine)).points.map((p) => p.value), [95.0]);

    await tester.tap(find.byTooltip('Borrar estas medidas').first);
    await tester.pumpAndSettle();

    expect(calls, contains('DELETE /users/me/body-measurements/b'));
    // La hoja se actualiza sola, sin línea, y la fila de Cadera vuelve a estar sin medir
    expect(find.byType(ValueLine), findsNothing);
    expect(find.text('76 cm'), findsOneWidget);
    expect(find.text('Sin medir'), findsNWidgets(4));
  });

  testWidgets('desde la fila de una medida se apunta solo esa', (tester) async {
    await open(tester);
    await openRow(tester, 'Pecho');
    expect(find.textContaining('parte más ancha, sin apretar'), findsOneWidget);

    await tester.enterText(find.widgetWithText(TextField, 'Pecho (cm)'), '91');
    await tester.tap(find.text('Guardar'));
    await tester.pumpAndSettle();

    expect(bodies.firstWhere((b) => b != null), {'chestCm': 91.0, 'date': dayKey(DateTime.now())});
    expect(find.byType(ValueLine), findsOneWidget);
  });

  test('el mensaje de importar cuenta las medidas', () {
    final message = ImportResult.fromJson(
            {'routines': 0, 'sessions': 0, 'bodyWeights': 0, 'bodyMeasurements': 2})
        .message;

    expect(message, contains('2 registros de medidas'));
  });

  testWidgets('la hoja de un contorno cabe en 320 con la letra al 150 %', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 1.5;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    stored = [
      {'_id': 'b', 'date': '2026-12-01', 'waistCm': 74, 'hipsCm': 95, 'chestCm': 91, 'armCm': 28, 'thighCm': 55},
    ];
    await open(tester);
    tester.view.physicalSize = const Size(320, 700);
    await tester.pumpAndSettle();
    await openRow(tester, 'Cintura');

    expect(tester.takeException(), isNull);
  });
}
