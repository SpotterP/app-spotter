// Este archivo usa widgets de material.dart, que Flutter marca como obsoleto (el mismo aviso que
// tiene el resto de la app). Se silencia aquí para que este test no sume incidencias nuevas.
// ignore_for_file: deprecated_member_use

import 'package:app_spotter/models/meal.dart';
import 'package:app_spotter/models/user.dart';
import 'package:app_spotter/providers/auth_provider.dart';
import 'package:app_spotter/screens/meals_screen.dart';
import 'package:app_spotter/utils/meal_math.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

// Apuntar lo que se come: las cuentas, el modelo y la pantalla Comidas, con una API falsa.
void main() {
  group('las cuentas', () {
    test('165 kcal por 100 g y 150 g son 248 kcal (se redondea)', () {
      expect(mealCalories(165, 150), 248);
      expect(mealCalories(130, 200), 260);
      expect(mealCalories(52, 1), 1);
    });

    test('los gramos valen entre 1 y 5000', () {
      expect(gramsError('150'), isNull);
      expect(gramsError('1'), isNull);
      expect(gramsError('5000'), isNull);
      expect(gramsError('0'), isNotNull);
      expect(gramsError('5001'), isNotNull);
      expect(gramsError('-5'), isNotNull);
      expect(gramsError('mucho'), isNotNull);
      expect(gramsError(''), isNotNull);
    });

    test('el día se escribe AAAA-MM-DD con ceros', () {
      expect(dayKey(DateTime(2026, 12, 2)), '2026-12-02');
      expect(dayKey(DateTime(2026, 11, 30)), '2026-11-30');
    });
  });

  test('el día de la API se lee entero', () {
    final day = DayMeals.fromJson({
      'date': '2026-12-02',
      'totalCalories': 508,
      'meals': [
        {
          '_id': 'm1',
          'food': {'_id': 'f1', 'name': 'Pollo a la plancha', 'caloriesPer100g': 165},
          'grams': 150,
          'date': '2026-12-02',
          'calories': 248,
        },
      ],
    });

    expect(day.totalCalories, 508);
    expect(day.meals.single.food.name, 'Pollo a la plancha');
    expect(day.meals.single.calories, 248);
  });

  group('pantalla Comidas', () {
    final pollo = {'_id': 'f1', 'name': 'Pollo a la plancha', 'caloriesPer100g': 165};

    late List<String> called;
    late List<Map<String, dynamic>> meals;

    setUp(() {
      SharedPreferences.setMockInitialValues({});
      FlutterSecureStorage.setMockInitialValues({'token': 't', 'refreshToken': 'r'});
      called = [];
      meals = [];
    });

    // Una API falsa con lo justo: buscar alimentos, ver el día, apuntar y borrar
    AuthProvider session() {
      final auth = AuthProvider(
        httpRequest: (path, {method = 'GET', body, token}) async {
          called.add('$method $path');

          if (path.startsWith('/foods')) {
            final search = Uri.decodeQueryComponent(path.split('search=')[1].split('&')[0]);
            return {'foods': search.toLowerCase().contains('pollo') ? [pollo] : []};
          }
          if (path.startsWith('/users/me/meals') && method == 'GET') {
            return {'date': 'hoy', 'meals': meals, 'totalCalories': meals.fold<int>(0, (sum, m) => sum + (m['calories'] as int))};
          }
          if (path == '/users/me/meals' && method == 'POST') {
            final meal = {'_id': 'm${meals.length + 1}', 'food': pollo, 'grams': body!['grams'], 'date': body['date'], 'calories': 248};
            meals.add(meal);
            return {'meal': meal};
          }
          if (method == 'DELETE') {
            meals.removeWhere((m) => path.endsWith(m['_id'] as String));
            return null;
          }
          return null;
        },
      );
      auth.user = User(id: 'u1', name: 'Marta', email: 'marta@example.com', role: 'USER');
      auth.token = 't';
      auth.refreshToken = 'r';
      return auth;
    }

    Future<void> open(WidgetTester tester) async {
      // Pantalla alta: con el bloque de la IA encima, en la de por defecto los botones quedan fuera de la vista
      tester.view.physicalSize = const Size(800, 1600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        ChangeNotifierProvider<AuthProvider>.value(value: session(), child: const MaterialApp(home: MealsScreen())),
      );
      await tester.pumpAndSettle();
    }

    // Escribe en el buscador y espera a que pase la pausa antes de buscar
    Future<void> search(WidgetTester tester, String text) async {
      // El bloque de apuntar solo sale al pulsar Apuntar comida
      if (find.byIcon(Icons.search).evaluate().isEmpty) {
        await tester.tap(find.widgetWithText(FilledButton, 'Apuntar comida'));
        await tester.pumpAndSettle();
      }
      await tester.enterText(find.widgetWithText(TextField, 'Buscar alimento').first, text);
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pumpAndSettle();
    }

    testWidgets('día sin comidas: un mensaje en vez de la lista vacía', (tester) async {
      await open(tester);

      expect(find.text('Todavía no has apuntado nada este día'), findsOneWidget);
      expect(find.textContaining('Total del día'), findsNothing);
    });

    testWidgets('Marta escribe pollo, elige Pollo a la plancha, pone 150 g y ve 248 kcal en su día', (tester) async {
      await open(tester);

      await search(tester, 'pollo');
      expect(find.text('Pollo a la plancha'), findsOneWidget);
      expect(find.text('165 kcal por 100 g'), findsOneWidget);

      await tester.tap(find.text('Elegir'));
      await tester.pumpAndSettle();
      await tester.enterText(find.widgetWithText(TextField, 'Gramos'), '150');
      await tester.pump();
      expect(find.text('248 kcal'), findsOneWidget);

      await tester.ensureVisible(find.text('Guardar en merienda'));
      await tester.tap(find.text('Guardar en merienda'));
      await tester.pumpAndSettle();

      expect(called.any((c) => c == 'POST /users/me/meals'), isTrue);
      // La comida sale en el día, con su total
      expect(find.text('150 g'), findsOneWidget);
      // La kcal sale en la cabecera de la franja y en la comida
      expect(find.text('248 kcal'), findsNWidgets(2));
      expect(find.text('Total del día: 248 kcal'), findsOneWidget);
    });

    testWidgets('un alimento que no existe enseña un mensaje', (tester) async {
      await open(tester);

      await search(tester, 'zzz');

      expect(find.text('No hay ningún alimento con ese nombre'), findsOneWidget);
    });

    testWidgets('con unos gramos que no valen no se puede añadir', (tester) async {
      await open(tester);
      await search(tester, 'pollo');
      await tester.tap(find.text('Elegir'));
      await tester.pumpAndSettle();

      await tester.enterText(find.widgetWithText(TextField, 'Gramos'), '0');
      await tester.pump();

      expect(find.text('Escribe los gramos, entre 1 y 5000'), findsOneWidget);
      expect(tester.widget<FilledButton>(find.widgetWithText(FilledButton, 'Guardar en merienda')).onPressed, isNull);
    });

    testWidgets('borrar una comida la quita y baja el total', (tester) async {
      meals.add({'_id': 'm1', 'food': pollo, 'grams': 150, 'date': 'hoy', 'calories': 248});
      await open(tester);
      expect(find.text('Total del día: 248 kcal'), findsOneWidget);

      await tester.tap(find.byTooltip('Borrar'));
      await tester.pumpAndSettle();

      expect(called.any((c) => c.startsWith('DELETE /users/me/meals/m1')), isTrue);
      expect(find.text('Todavía no has apuntado nada este día'), findsOneWidget);
    });
  });
}
