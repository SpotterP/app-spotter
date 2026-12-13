// Este archivo usa widgets de material.dart, que Flutter 3.50 marca como obsoleto (el mismo aviso que
// tiene el resto de la app). Se silencia aquí para que este test no sume incidencias nuevas.
// ignore_for_file: deprecated_member_use

import 'package:app_spotter/models/workout.dart' show weekDays;
import 'package:app_spotter/providers/auth_provider.dart';
import 'package:app_spotter/screens/plan_screen.dart';
import 'package:app_spotter/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

// Una rutina con nombre largo en el panel del día de Plan > Mes, en un móvil estrecho (tarjeta #116)
void main() {
  const nombre = 'Día de hombro y brazos';

  // La tipografía de verdad de la app: con la de los tests (Ahem) las letras miden otra cosa
  setUpAll(() async {
    final loader = FontLoader('Hanken Grotesk')..addFont(rootBundle.load('assets/fonts/HankenGrotesk-Regular.ttf'));
    await loader.load();
  });

  late List<List<String>> removed;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
    removed = [];
  });

  Future<void> openMonth(WidgetTester tester) async {
    // Un móvil de 390 píxeles de ancho
    tester.view.physicalSize = const Size(390, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    // La rutina toca hoy, así que el panel que se abre (el de hoy) la enseña
    final todayKey = weekDays[DateTime.now().weekday - 1].$1;
    final auth = AuthProvider(
      httpRequest: (path, {method = 'GET', body, token}) async {
        if (method == 'PUT' || method == 'PATCH') {
          removed.add(List<String>.from(body!['days'] as List));
        }
        return {
          'days': <String>[],
          'workouts': [
            {'_id': 'w1', 'name': nombre, 'days': removed.isEmpty ? [todayKey] : <String>[], 'exercises': <dynamic>[]},
          ],
          'workout': {'_id': 'w1', 'name': nombre, 'days': <String>[], 'exercises': <dynamic>[]},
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

  testWidgets('el nombre largo de la rutina se ve entero, sin cortarse', (tester) async {
    await openMonth(tester);

    final texto = tester.renderObject<RenderParagraph>(find.text(nombre));
    final cajas = texto.getBoxesForSelection(const TextSelection(baseOffset: 0, extentOffset: nombre.length));
    final derecha = cajas.map((c) => c.right).reduce((a, b) => a > b ? a : b);

    // Entero quiere decir que todas las letras caen dentro del sitio que tiene el texto, sin puntos suspensivos
    expect(texto.didExceedMaxLines, isFalse);
    expect(derecha, lessThanOrEqualTo(texto.size.width + 0.5));
    expect(tester.takeException(), isNull);
  });

  testWidgets('sigue pudiendo quitar la rutina de ese día con su X', (tester) async {
    await openMonth(tester);

    await tester.tap(find.byTooltip('Quitar de este día'));
    await tester.pumpAndSettle();

    expect(removed, isNotEmpty);
    expect(removed.first, isEmpty);
  });
}
