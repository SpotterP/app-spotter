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

// Las franjas de comida: desayuno, comida, cena y snack
void main() {
  final avena = {'_id': 'f1', 'name': 'Avena', 'caloriesPer100g': 389};
  final pollo = {'_id': 'f2', 'name': 'Pollo a la plancha', 'caloriesPer100g': 165};

  Meal meal(String id, int calories, [String? time]) => Meal.fromJson({
        '_id': id,
        'food': avena,
        'grams': 50,
        'date': 'hoy',
        'calories': calories,
        if (time != null) 'mealTime': time,
      });

  group('lógica de las franjas', () {
    test('junta por franja en el orden del día y suma cada una', () {
      final groups = groupByMealTime([meal('1', 100, 'comida'), meal('2', 200, 'desayuno'), meal('3', 50, 'comida'), meal('4', 80, 'snack')]);

      expect(groups.map((g) => [g.time, g.calories]).toList(), [
        ['desayuno', 200],
        ['comida', 150],
        ['snack', 80],
      ]);
    });

    test('no salen las franjas vacías', () {
      expect(groupByMealTime([meal('1', 100, 'desayuno')]).map((g) => g.time).toList(), ['desayuno']);
      expect(groupByMealTime([]), isEmpty);
    });

    test('una comida sin franja, o con una que no existe, cuenta como snack', () {
      expect(meal('1', 100).mealTime, 'snack');
      expect(meal('2', 100, 'merienda').mealTime, 'snack');
    });
  });

  group('pantalla Comidas', () {
    late List<Map<String, dynamic>> meals;
    late List<Map<String, dynamic>?> posted;

    setUp(() {
      SharedPreferences.setMockInitialValues({});
      FlutterSecureStorage.setMockInitialValues({'token': 't', 'refreshToken': 'r'});
      meals = [];
      posted = [];
    });

    AuthProvider session() {
      final auth = AuthProvider(
        httpRequest: (path, {method = 'GET', body, token}) async {
          if (path.startsWith('/foods')) {
            final search = Uri.decodeQueryComponent(path.split('search=')[1].split('&')[0]).toLowerCase();
            return {'foods': [if (search.contains('avena')) avena, if (search.contains('pollo')) pollo]};
          }
          if (path.startsWith('/users/me/meals') && method == 'GET') {
            return {'date': 'hoy', 'meals': meals, 'totalCalories': meals.fold<int>(0, (sum, m) => sum + (m['calories'] as int))};
          }
          if (path == '/users/me/meals' && method == 'POST') {
            posted.add(body);
            final food = body!['food'] == 'f1' ? avena : pollo;
            final saved = {
              '_id': 'm${meals.length + 1}',
              'food': food,
              'grams': body['grams'],
              'date': body['date'],
              'calories': ((food['caloriesPer100g'] as int) * (body['grams'] as int) / 100).round(),
              'mealTime': body['mealTime'],
            };
            meals.add(saved);
            return {'meal': saved};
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

      await tester.pumpWidget(ChangeNotifierProvider<AuthProvider>.value(value: session(), child: const MaterialApp(home: MealsScreen())));
      await tester.pumpAndSettle();
    }

    // Busca, elige el alimento, pone los gramos y, si se pide, cambia la franja
    Future<void> apuntar(WidgetTester tester, String busca, String gramos, {String? franja}) async {
      // El bloque de apuntar solo sale al pulsar Apuntar comida (y se cierra al guardar)
      if (find.byIcon(Icons.search).evaluate().isEmpty) {
        await tester.tap(find.widgetWithText(FilledButton, 'Apuntar comida'));
        await tester.pumpAndSettle();
      }
      await tester.enterText(find.widgetWithText(TextField, 'Buscar alimento').first, busca);
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Elegir'));
      await tester.pumpAndSettle();
      await tester.enterText(find.widgetWithText(TextField, 'Gramos'), gramos);
      await tester.pump();
      if (franja != null) {
        await tester.ensureVisible(find.widgetWithText(ChoiceChip, franja));
        await tester.tap(find.widgetWithText(ChoiceChip, franja));
        await tester.pumpAndSettle();
      }
      final saveBtn = find.widgetWithText(FilledButton, 'Guardar en ${(franja ?? 'Merienda').toLowerCase()}');
      await tester.ensureVisible(saveBtn);
      await tester.tap(saveBtn);
      await tester.pumpAndSettle();
    }

    testWidgets('Marta apunta avena en Desayuno y pollo en Comida y ve su día por franjas', (tester) async {
      await open(tester);

      await apuntar(tester, 'avena', '50', franja: 'Desayuno');
      await apuntar(tester, 'pollo', '150', franja: 'Comida');

      expect(posted.map((b) => b!['mealTime']).toList(), ['desayuno', 'comida']);
      // La kcal de cada franja sale una vez en su cabecera y otra en su comida
      expect(find.text('195 kcal'), findsNWidgets(2));
      expect(find.text('248 kcal'), findsNWidgets(2));
      expect(find.text('Sin apuntar todavía'), findsNWidgets(2)); // merienda y cena
      expect(find.text('Total del día: 443 kcal'), findsOneWidget);
    });

    testWidgets('sin tocar la franja, la comida va a Snack (que se ve como Merienda)', (tester) async {
      await open(tester);

      await apuntar(tester, 'avena', '30');

      expect(posted.single!['mealTime'], 'snack');
      expect(find.text('117 kcal'), findsNWidgets(2));
      expect(find.text('Sin apuntar todavía'), findsNWidgets(3)); // desayuno, comida y cena
    });
  });
}
