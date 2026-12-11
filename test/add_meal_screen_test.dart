import 'package:app_spotter/models/meal.dart';
import 'package:app_spotter/providers/auth_provider.dart';
import 'package:app_spotter/screens/add_meal_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({'token': 't', 'refreshToken': 'r'});
  });

  testWidgets('los tres modos (Buscar, Describir con IA, Habituales), editar gramos y guardar en franja', (tester) async {
    Map<String, dynamic>? savedBatch;
    Map<String, dynamic>? savedSingle;

    final auth = AuthProvider(httpRequest: (path, {method = 'GET', body, token}) async {
      if (path.startsWith('/foods?')) {
        return {
          'foods': [
            {'_id': 'f1', 'name': 'Pollo a la plancha', 'caloriesPer100g': 165},
          ]
        };
      }
      if (path == '/users/me/meals/estimate' && method == 'POST') {
        return {
          'items': [
            {
              'food': {'_id': 'f2', 'name': 'Macarrones cocidos', 'caloriesPer100g': 157},
              'grams': 200,
              'calories': 314,
              'estimateToken': 'tok-1',
            },
          ],
          'totalCalories': 314,
        };
      }
      if (path == '/users/me/meals/batch' && method == 'POST') {
        savedBatch = body;
        return {'ok': true};
      }
      if (path == '/users/me/meals' && method == 'POST') {
        savedSingle = body;
        return {
          'meal': {
            '_id': 'm1',
            'food': {'_id': 'f1', 'name': 'Pollo a la plancha', 'caloriesPer100g': 165},
            'grams': body?['grams'] ?? 100,
            'date': '2026-12-10',
            'calories': 165,
            'mealTime': body?['mealTime'] ?? 'cena',
          }
        };
      }
      return {'date': '2026-12-10', 'meals': [], 'totalCalories': 0};
    });
    auth.token = 't';
    auth.refreshToken = 'r';

    await tester.pumpWidget(ChangeNotifierProvider<AuthProvider>.value(
      value: auth,
      child: MaterialApp(
        home: AddMealScreen(
          date: '2026-12-10',
          initialMealTime: 'cena',
          habituals: [Food(id: 'f1', name: 'Pollo a la plancha', caloriesPer100g: 165)],
        ),
      ),
    ));

    // Los tres modos están visibles
    expect(find.text('Buscar'), findsOneWidget);
    expect(find.text('Describir con IA'), findsOneWidget);
    expect(find.text('Habituales'), findsOneWidget);

    // Modo IA: estimar, editar gramos (recalcula kcal), ver nota USDA y guardar en cena
    await tester.tap(find.text('Describir con IA'));
    await tester.pumpAndSettle();

    await tester.enterText(find.widgetWithText(TextField, 'Describe lo que has comido'), 'Un plato de macarrones');
    await tester.pump();
    await tester.tap(find.text('Estimar con IA'));
    await tester.pumpAndSettle();

    expect(find.text('Resultado'), findsOneWidget);
    expect(find.text('Aproximado'), findsOneWidget);
    expect(find.text('314 kcal'), findsOneWidget);
    expect(find.textContaining('USDA FoodData Central'), findsOneWidget);

    // Editar gramos de 200 a 100 -> 157 kcal
    await tester.enterText(find.byKey(const Key('ai-grams-0')), '100');
    await tester.pump();
    expect(find.text('157 kcal'), findsOneWidget);
    expect(find.text('≈ 157 kcal'), findsOneWidget);

    // Cambiar franja a Comida y guardar
    await tester.ensureVisible(find.widgetWithText(ChoiceChip, 'Comida'));
    await tester.tap(find.widgetWithText(ChoiceChip, 'Comida'));
    await tester.pump();
    expect(find.text('Guardar en comida'), findsOneWidget);

    await tester.ensureVisible(find.text('Guardar en comida'));
    await tester.tap(find.text('Guardar en comida'));
    await tester.pumpAndSettle();

    expect(savedBatch?['mealTime'], 'comida');
    expect((savedBatch?['items'] as List).single['grams'], 100);
    expect(savedSingle, isNull);
  });

  testWidgets('modo Habituales permite elegir un alimento y guardarlo en la franja elegida', (tester) async {
    Map<String, dynamic>? savedSingle;

    final auth = AuthProvider(httpRequest: (path, {method = 'GET', body, token}) async {
      if (path == '/users/me/meals' && method == 'POST') {
        savedSingle = body;
        return {
          'meal': {
            '_id': 'm1',
            'food': {'_id': 'f1', 'name': 'Avena', 'caloriesPer100g': 389},
            'grams': 80,
            'date': '2026-12-10',
            'calories': 311,
            'mealTime': 'desayuno',
          }
        };
      }
      return {'date': '2026-12-10', 'meals': [], 'totalCalories': 0};
    });
    auth.token = 't';
    auth.refreshToken = 'r';

    await tester.pumpWidget(ChangeNotifierProvider<AuthProvider>.value(
      value: auth,
      child: MaterialApp(
        home: AddMealScreen(
          date: '2026-12-10',
          initialMealTime: 'desayuno',
          initialMode: AddMealMode.habituals,
          habituals: [Food(id: 'f1', name: 'Avena', caloriesPer100g: 389)],
        ),
      ),
    ));

    await tester.tap(find.text('Elegir'));
    await tester.pump();
    await tester.enterText(find.widgetWithText(TextField, 'Gramos'), '80');
    await tester.pump();
    expect(find.text('311 kcal'), findsOneWidget);

    await tester.tap(find.text('Guardar en desayuno'));
    await tester.pumpAndSettle();

    expect(savedSingle?['food'], 'f1');
    expect(savedSingle?['grams'], 80);
    expect(savedSingle?['mealTime'], 'desayuno');
  });
}
