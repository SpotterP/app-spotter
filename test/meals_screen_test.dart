// ignore_for_file: deprecated_member_use

import 'package:app_spotter/models/user.dart';
import 'package:app_spotter/providers/auth_provider.dart';
import 'package:app_spotter/screens/meals_screen.dart';
import 'package:app_spotter/services/http_client.dart';
import 'package:app_spotter/theme/app_theme.dart';
import 'package:app_spotter/utils/meal_math.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

// Jerarquía y accesibilidad de Comidas: resumen arriba, selector de día, franjas y letra grande.
// A las 17:30 no toca ninguna comida: salen las cuatro franjas sin la tarjeta dorada
DateTime quietHour() {
  final today = DateTime.now();
  return DateTime(today.year, today.month, today.day, 17, 30);
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({'token': 't', 'refreshToken': 'r'});
  });

  final meals = [
    {
      '_id': 'm1',
      'food': {'_id': 'f1', 'name': 'Pechuga de pollo a la plancha con verduras de temporada', 'caloriesPer100g': 165},
      'grams': 1500,
      'date': dayKey(DateTime.now()),
      'calories': 2475,
      'mealTime': 'comida',
      'protein': 46.5,
      'carbs': 20,
      'fat': 5.4,
    },
  ];

  Future<void> open(WidgetTester tester, {List<Map<String, dynamic>> day = const [], double scale = 1, Size size = const Size(800, 2400)}) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    tester.platformDispatcher.textScaleFactorTestValue = scale;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

    final auth = AuthProvider(
      httpRequest: (path, {method = 'GET', body, token}) async =>
          {'date': dayKey(DateTime.now()), 'meals': day, 'totalCalories': day.fold<int>(0, (s, m) => s + (m['calories'] as int))},
    );
    auth.user = User(id: 'u1', name: 'Marta', email: 'marta@example.com', role: 'USER', calorieGoal: 2200);
    auth.token = 't';
    auth.refreshToken = 'r';

    await tester.pumpWidget(ChangeNotifierProvider<AuthProvider>.value(
      value: auth,
      child: MaterialApp(theme: AppTheme.light(), home: const MealsScreen(now: quietHour)),
    ));
    await tester.pumpAndSettle();
  }

  testWidgets('el resumen y las franjas tienen encabezado y el resumen se lee entero', (tester) async {
    final handle = tester.ensureSemantics();
    await open(tester, day: meals);

    final summary = find.bySemanticsLabel(RegExp('^Resumen del día:'));
    expect(
      tester.getSemantics(summary),
      isSemantics(label: 'Resumen del día: 2.475 kcal de 2.200. Proteína 46,5 gramos, Hidratos 20 gramos, Grasas 5,4 gramos', isHeader: true),
    );
    expect(tester.getSemantics(find.text('Desayuno')), isSemantics(isHeader: true));
    expect(tester.getTopLeft(find.text('Proteína')).dy, lessThan(tester.getTopLeft(find.text('Desayuno')).dy));
    handle.dispose();
  });

  testWidgets('las flechas del día miden al menos 48 y cambian de día', (tester) async {
    await open(tester);

    for (final tooltip in ['Día anterior', 'Día siguiente']) {
      final size = tester.getSize(find.widgetWithIcon(IconButton, tooltip == 'Día anterior' ? Icons.chevron_left : Icons.chevron_right));
      expect(size.width, greaterThanOrEqualTo(48));
      expect(size.height, greaterThanOrEqualTo(48));
    }
    await tester.tap(find.byTooltip('Día anterior'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Ayer, '), findsOneWidget);
  });

  testWidgets('un día vacío enseña las cuatro franjas con su +', (tester) async {
    await open(tester);

    expect(find.text('Sin apuntar'), findsNWidgets(4));
    for (final name in ['Desayuno', 'Comida', 'Snack', 'Cena']) {
      expect(find.byTooltip('Apuntar en $name'), findsOneWidget, reason: name);
    }
  });

  testWidgets('con la letra a 1.5x en un móvil estrecho nada se sale', (tester) async {
    await open(tester, day: meals, scale: 1.5, size: const Size(320, 640));

    expect(tester.takeException(), isNull);
    for (var i = 0; i < 20; i++) {
      await tester.drag(find.byType(ListView), const Offset(0, -300));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    }
    expect(find.text('Las kcal son aproximadas.'), findsOneWidget);
  });

  testWidgets('los suplementos salen al final del día de hoy y abren su pantalla', (tester) async {
    tester.view.physicalSize = const Size(800, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    var fail = false;
    final auth = AuthProvider(httpRequest: (path, {method = 'GET', body, token}) async {
      if (path == '/users/me/supplements') {
        if (fail) throw ApiException('caído', 500);
        return {
          'supplements': [
            {'_id': 's1', 'name': 'Creatina', 'dose': '5 g', 'reminderTime': '14:00'},
          ],
        };
      }
      return {'date': dayKey(DateTime.now()), 'meals': [], 'totalCalories': 0};
    });
    auth.token = 't';
    auth.refreshToken = 'r';
    Future<void> pump() async {
      await tester.pumpWidget(ChangeNotifierProvider<AuthProvider>.value(
        value: auth,
        child: MaterialApp(theme: AppTheme.light(), home: MealsScreen(key: UniqueKey(), now: quietHour)),
      ));
      await tester.pumpAndSettle();
    }

    await pump();
    expect(find.text('Suplementos'), findsOneWidget);
    expect(find.text('Creatina'), findsOneWidget);
    expect(find.text('5 g, a las 14:00'), findsOneWidget);
    expect(find.byType(Checkbox), findsNothing);

    // Otro día no salen
    await tester.tap(find.byTooltip('Día anterior'));
    await tester.pumpAndSettle();
    expect(find.text('Suplementos'), findsNothing);

    // Si no cargan, Comidas sigue igual
    fail = true;
    await pump();
    expect(find.text('Suplementos'), findsNothing);
    expect(find.text('Sin apuntar'), findsNWidgets(4));
  });
}
