import 'package:app_spotter/models/meal.dart';
import 'package:app_spotter/providers/auth_provider.dart';
import 'package:app_spotter/screens/add_meal_screen.dart';
import 'package:app_spotter/widgets/meals/food_row.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({'token': 't', 'refreshToken': 'r'});
  });

  testWidgets('escribo lo que he comido, lo estimo con IA, corrijo los gramos y lo guardo en otra franja', (tester) async {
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
      child: const MaterialApp(
        home: Scaffold(body: SingleChildScrollView(child: AddMealSheet(date: '2026-12-10', initialMealTime: 'cena'))),
      ),
    ));

    await tester.enterText(find.byKey(const Key('meal-text')), 'Un plato de macarrones');
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Estimar con IA'));
    await tester.pumpAndSettle();

    expect(find.text('314 kcal'), findsOneWidget);
    expect(find.textContaining('USDA FoodData Central'), findsOneWidget);

    // Editar gramos de 200 a 100 -> 157 kcal
    await tester.enterText(find.byKey(const Key('ai-grams-0')), '100');
    await tester.pump();
    expect(find.text('157 kcal'), findsOneWidget);

    // Cambiar franja a Comida y guardar
    await tester.ensureVisible(find.byKey(const Key('slot-comida')));
    await tester.tap(find.byKey(const Key('slot-comida')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Añadir 157 kcal'));
    await tester.tap(find.text('Añadir 157 kcal'));
    await tester.pumpAndSettle();

    expect(savedBatch?['mealTime'], 'comida');
    expect((savedBatch?['items'] as List).single['grams'], 100);
    expect(savedSingle, isNull);
  });

  testWidgets('lo que suelo comer se apunta de un toque con la misma cantidad', (tester) async {
    Map<String, dynamic>? savedSingle;
    (String, int)? saved;

    final auth = AuthProvider(httpRequest: (path, {method = 'GET', body, token}) async {
      if (path == '/users/me/meals' && method == 'POST') {
        savedSingle = body;
        return {
          'meal': {'_id': 'm2', 'grams': 80, 'date': '2026-12-10', 'calories': 311},
        };
      }
      return {'date': '2026-12-10', 'meals': [], 'totalCalories': 0};
    });
    auth.token = 't';
    auth.refreshToken = 'r';

    await tester.pumpWidget(ChangeNotifierProvider<AuthProvider>.value(
      value: auth,
      child: MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: AddMealSheet(
              date: '2026-12-10',
              initialMealTime: 'desayuno',
              habituals: [
                Meal(id: 'm1', food: Food(id: 'f1', name: 'Avena', caloriesPer100g: 389), grams: 80, date: '2026-12-09', calories: 311, protein: 13.5),
              ],
              onSaved: (time, calories) => saved = (time, calories),
            ),
          ),
        ),
      ),
    ));

    expect(find.text('311 kcal, 13,5 g de proteína'), findsOneWidget);
    await tester.tap(find.text('Avena'));
    await tester.pumpAndSettle();

    expect(savedSingle?['food'], 'f1');
    expect(savedSingle?['grams'], 80);
    expect(savedSingle?['mealTime'], 'desayuno');
    expect(saved, ('desayuno', 311));
  });

  testWidgets('un alimento del catálogo se ajusta con − y + antes de guardarlo', (tester) async {
    Map<String, dynamic>? savedSingle;

    final auth = AuthProvider(httpRequest: (path, {method = 'GET', body, token}) async {
      if (path.startsWith('/foods?')) {
        return {
          'foods': [
            {'_id': 'f1', 'name': 'Avena', 'caloriesPer100g': 389},
          ]
        };
      }
      if (path == '/users/me/meals' && method == 'POST') {
        savedSingle = body;
        return {
          'meal': {'_id': 'm1', 'grams': 80, 'date': '2026-12-10', 'calories': 311},
        };
      }
      return {'date': '2026-12-10', 'meals': [], 'totalCalories': 0};
    });
    auth.token = 't';
    auth.refreshToken = 'r';

    await tester.pumpWidget(ChangeNotifierProvider<AuthProvider>.value(
      value: auth,
      child: const MaterialApp(home: Scaffold(body: SingleChildScrollView(child: AddMealSheet(date: '2026-12-10')))),
    ));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('meal-text')), 'avena');
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(FoodRow));
    await tester.pumpAndSettle();

    // − y + cambian de diez en diez
    await tester.tap(find.byTooltip('Diez gramos más'));
    await tester.pump();
    expect(find.text('Añadir 428 kcal'), findsOneWidget);
    await tester.tap(find.byTooltip('Diez gramos menos'));
    await tester.pump();
    expect(find.text('Añadir 389 kcal'), findsOneWidget);
    await tester.enterText(find.widgetWithText(TextField, 'Gramos'), '80');
    await tester.pump();

    await tester.ensureVisible(find.text('Añadir 311 kcal'));
    await tester.tap(find.text('Añadir 311 kcal'));
    await tester.pumpAndSettle();

    expect(savedSingle?['food'], 'f1');
    expect(savedSingle?['grams'], 80);
    expect(savedSingle?['mealTime'], 'snack');
  });

  testWidgets('sin habituales salen ejemplos, y sin permiso de micrófono lo explica', (tester) async {
    final auth = AuthProvider(httpRequest: (path, {method = 'GET', body, token}) async {
      if (path.startsWith('/foods?')) return {'foods': []};
      return {'date': '2026-12-10', 'meals': [], 'totalCalories': 0};
    });
    auth.token = 't';
    auth.refreshToken = 'r';

    // Un micrófono falso que no da permiso
    const microphone = MethodChannel('com.llfbandit.record/messages');
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(microphone, (call) async => call.method == 'hasPermission' ? false : null);
    addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(microphone, null));

    await tester.pumpWidget(ChangeNotifierProvider<AuthProvider>.value(
      value: auth,
      child: const MaterialApp(home: Scaffold(body: SingleChildScrollView(child: AddMealSheet(date: '2026-12-10')))),
    ));
    await tester.pumpAndSettle();

    await tester.tap(find.text('200 g de lentejas'));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(TextField, '200 g de lentejas'), findsOneWidget);
    expect(find.text('No hay ningún alimento con ese nombre'), findsOneWidget);

    await tester.tap(find.byTooltip('Grabar un audio'));
    await tester.pumpAndSettle();
    expect(find.textContaining('No has dado permiso para usar el micrófono'), findsOneWidget);
    expect(find.text('Reintentar'), findsOneWidget);
  });
}
