// Este archivo usa widgets de material.dart, que Flutter 3.50 marca como obsoleto (el mismo aviso que
// tiene el resto de la app). Se silencia aquí para que este test no sume incidencias nuevas.
// ignore_for_file: deprecated_member_use

import 'package:app_spotter/providers/auth_provider.dart';
import 'package:app_spotter/screens/calendar_screen.dart';
import 'package:app_spotter/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

// Una rutina con nombre largo en el Calendario de un móvil estrecho (tarjeta #116)
void main() {
  const nombre = 'Día de hombro y brazos';

  // La tipografía de verdad de la app: con la de los tests (Ahem) las letras miden otra cosa
  setUpAll(() async {
    final loader = FontLoader('Hanken Grotesk')
      ..addFont(rootBundle.load('assets/fonts/HankenGrotesk-Regular.ttf'));
    await loader.load();
  });

  late List<List<String>> removed;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
    removed = [];
  });

  Future<void> openCalendar(WidgetTester tester) async {
    // Un móvil de 390 píxeles de ancho
    tester.view.physicalSize = const Size(390, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final auth = AuthProvider(
      httpRequest: (path, {method = 'GET', body, token}) async {
        if (method == 'PUT' || method == 'PATCH') {
          removed.add(List<String>.from(body!['days'] as List));
        }
        return {
          'workouts': [
            {
              '_id': 'w1',
              'name': nombre,
              'days': removed.isEmpty ? ['FRIDAY'] : <String>[],
              'exercises': <dynamic>[]
            },
          ],
          'workout': {
            '_id': 'w1',
            'name': nombre,
            'days': <String>[],
            'exercises': <dynamic>[]
          },
        };
      },
    );
    auth.token = 't';
    auth.refreshToken = 'r';

    await tester.pumpWidget(
      ChangeNotifierProvider<AuthProvider>.value(
          value: auth,
          child: MaterialApp(
              theme: AppTheme.dark(),
              home: const Scaffold(body: CalendarScreen()))),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('el nombre largo de la rutina se ve entero, sin cortarse',
      (tester) async {
    await openCalendar(tester);

    final texto = tester.renderObject<RenderParagraph>(find.text(nombre));
    final cajas = texto.getBoxesForSelection(
        const TextSelection(baseOffset: 0, extentOffset: nombre.length));
    final derecha = cajas.map((c) => c.right).reduce((a, b) => a > b ? a : b);

    // Entero quiere decir que todas las letras caen dentro del sitio que tiene el texto, sin puntos suspensivos
    expect(texto.didExceedMaxLines, isFalse);
    expect(derecha, lessThanOrEqualTo(texto.size.width + 0.5));

    // Y la etiqueta lo deja ver todo: el texto cabe dentro de ella, en ancho y en alto
    final etiqueta = tester.getRect(find.byType(InputChip));
    final letra = tester.getRect(find.text(nombre));
    expect(etiqueta.contains(letra.topLeft), isTrue,
        reason: 'el principio del nombre queda fuera de la etiqueta');
    expect(etiqueta.contains(letra.bottomRight - const Offset(1, 1)), isTrue,
        reason: 'el final del nombre queda fuera de la etiqueta');
  });

  testWidgets('sigue pudiendo quitar la rutina del viernes con su X',
      (tester) async {
    await openCalendar(tester);

    await tester.tap(find.byIcon(Icons.clear).first);
    await tester.pumpAndSettle();

    expect(removed, isNotEmpty);
    expect(removed.first, isEmpty);
  });
}
