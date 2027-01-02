// ignore_for_file: deprecated_member_use

import 'package:app_spotter/models/meal.dart';
import 'package:app_spotter/models/user.dart';
import 'package:app_spotter/providers/auth_provider.dart';
import 'package:app_spotter/screens/meals_screen.dart';
import 'package:app_spotter/utils/meal_math.dart';
import 'package:app_spotter/widgets/meals/meal_bar.dart';
import 'package:app_spotter/widgets/macros_card.dart';
import 'package:app_spotter/widgets/odometer_text.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

// Los gramos y las barras de la tarjeta: ahora rodan como odómetro y llenan como barra de buffer
List<String> macroGrams(WidgetTester tester) => tester
    .widgetList<OdometerText>(find.descendant(of: find.byType(MacrosCard), matching: find.byType(OdometerText)))
    .map((o) => o.value)
    .toList();

List<double> macroBars(WidgetTester tester) => tester
    .widgetList<MealBar>(find.descendant(of: find.byType(MacrosCard), matching: find.byType(MealBar)))
    .map((b) => b.value)
    .toList();

// Los macros del día en Comidas: proteína, hidratos y grasas con sus gramos y su barra.
// A las 17:30 no toca ninguna comida: salen las cuatro franjas sin la tarjeta dorada
DateTime quietHour() {
  final today = DateTime.now();
  return DateTime(today.year, today.month, today.day, 17, 30);
}

void main() {
  group('cuentas de los macros', () {
    Meal meal({double? protein, double? carbs, double? fat}) => Meal(
          id: 'm',
          food: Food(id: 'f', name: 'Pollo', caloriesPer100g: 165),
          grams: 150,
          date: '2026-03-02',
          calories: 248,
          protein: protein,
          carbs: carbs,
          fat: fat,
        );

    test('usa los totales de la API cuando vienen', () {
      final day = DayMeals(date: '2026-03-02', meals: [meal(protein: 46.5, carbs: 0, fat: 5.4)], totalCalories: 248, totalProtein: 46.5, totalCarbs: 0, totalFat: 5.4);
      final macros = dayMacros(day);

      expect(macros.protein, 46.5);
      expect(macros.carbs, 0);
      expect(macros.fat, 5.4);
    });

    test('si la API no trae totales, suma las comidas', () {
      final day = DayMeals(
        date: '2026-03-02',
        meals: [meal(protein: 46.5, carbs: 0, fat: 5.4), meal(protein: 5.4, carbs: 56.4, fat: 0.6)],
        totalCalories: 508,
      );
      final macros = dayMacros(day);

      expect(macros.protein, 51.9);
      expect(macros.carbs, 56.4);
      expect(macros.fat, 6);
    });

    test('las comidas sin macros suman 0 y no inventan valores', () {
      final macros = dayMacros(DayMeals(date: '2026-03-02', meals: [meal(), meal(protein: 10)], totalCalories: 496));

      expect(macros.protein, 10);
      expect(macros.carbs, 0);
      expect(macros.fat, 0);
      expect(dayMacros(DayMeals(date: '2026-03-02', meals: const [], totalCalories: 0)).protein, 0);
    });

    test('la barra llena la parte de ese macro de los gramos del día', () {
      const totals = MacroTotals(protein: 50, carbs: 100, fat: 50);

      expect(macroShare(50, totals), closeTo(0.25, 0.001));
      expect(macroShare(100, totals), closeTo(0.5, 0.001));
      expect(macroShare(0, const MacroTotals(protein: 0, carbs: 0, fat: 0)), 0);
    });

    test('los gramos se escriben enteros o con una décima y coma', () {
      expect(formatGrams(0), '0');
      expect(formatGrams(150), '150');
      expect(formatGrams(46.5), '46,5');
      expect(formatGrams(5.44), '5,4');
    });
  });

  group('pantalla Comidas', () {
    final today = dayKey(DateTime.now());

    Map<String, dynamic> mealJson(String id, String name, int grams, int kcal, String time, {double? protein, double? carbs, double? fat}) => {
          '_id': id,
          'food': {'_id': 'f$id', 'name': name, 'caloriesPer100g': 100},
          'grams': grams,
          'date': today,
          'calories': kcal,
          'mealTime': time,
          if (protein != null) 'protein': protein,
          if (carbs != null) 'carbs': carbs,
          if (fat != null) 'fat': fat,
        };

    late List<Map<String, dynamic>> meals;

    Future<void> open(WidgetTester tester) async {
      tester.view.physicalSize = const Size(800, 2400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      final auth = AuthProvider(
        httpRequest: (path, {method = 'GET', body, token}) async {
          if (method == 'DELETE' && path.startsWith('/users/me/meals/')) {
            meals.removeWhere((meal) => meal['_id'] == path.split('/').last);
            return <String, dynamic>{};
          }
          if (path.startsWith('/users/me/meals?date=')) {
            // Los totales los manda la API, como el backend con los macros
            double? sum(String key) => meals.isEmpty ? 0 : meals.fold<double>(0, (total, meal) => total + ((meal[key] as num?)?.toDouble() ?? 0));
            return {
              'date': today,
              'meals': meals,
              'totalCalories': meals.fold<int>(0, (s, m) => s + (m['calories'] as int)),
              'totalProtein': sum('protein'),
              'totalCarbs': sum('carbs'),
              'totalFat': sum('fat'),
            };
          }
          return {'foods': []};
        },
      );
      auth.user = User(id: 'u1', name: 'Marta', email: 'marta@example.com', role: 'USER', calorieGoal: 2200);
      auth.token = 't';
      auth.refreshToken = 'r';

      await tester.pumpWidget(ChangeNotifierProvider<AuthProvider>.value(value: auth, child: const MaterialApp(home: MealsScreen(now: quietHour))));
      await tester.pumpAndSettle();
    }

    testWidgets('junto al anillo salen proteína, hidratos y grasas con sus gramos y su barra', (tester) async {
      meals = [mealJson('m1', 'Pollo a la plancha', 150, 248, 'comida', protein: 46.5, carbs: 0, fat: 5.4)];
      await open(tester);

      expect(find.byType(MacrosCard), findsOneWidget);
      for (final label in ['Proteína', 'Hidratos', 'Grasa']) {
        expect(find.text(label), findsOneWidget, reason: label);
      }
      expect(macroGrams(tester), ['46,5', '0', '5,4']);
      // Una barra de buffer por macro, en el tono de cada macro
      expect(macroBars(tester), [closeTo(0.9, 0.01), 0, closeTo(0.1, 0.01)]);
    });

    testWidgets('la comida enseña sus macros y se actualizan al borrarla', (tester) async {
      meals = [mealJson('m1', 'Pollo a la plancha', 150, 248, 'comida', protein: 46.5, carbs: 0, fat: 5.4)];
      await open(tester);

      await tester.tap(find.text('Pollo a la plancha'));
      await tester.pumpAndSettle();
      for (final line in ['Proteína: 46,5 g', 'Hidratos: 0 g', 'Grasa: 5,4 g']) {
        expect(find.text(line), findsOneWidget, reason: line);
      }

      await tester.tap(find.text('Quitar'));
      await tester.pumpAndSettle();
      expect(macroGrams(tester), ['0', '0', '0']);
      await tester.pump(const Duration(seconds: 7));
      await tester.pumpAndSettle();

      expect(find.byType(MacrosCard), findsOneWidget);
      expect(find.text('46,5 g'), findsNothing);
      expect(macroGrams(tester), ['0', '0', '0']);
    });

    testWidgets('un día sin comidas enseña el resumen a 0 g', (tester) async {
      meals = [];
      await open(tester);

      expect(find.byType(MacrosCard), findsOneWidget);
      expect(macroGrams(tester), ['0', '0', '0']);
    });

    testWidgets('las comidas antiguas sin macros no enseñan barras ni valores inventados', (tester) async {
      meals = [mealJson('vieja', 'Tortilla de antes', 120, 240, 'comida')];
      await open(tester);

      // La comida sale, pero sin la línea de macros y con el resumen del día a 0 g
      expect(find.text('Tortilla de antes'), findsWidgets);
      expect(macroGrams(tester), ['0', '0', '0']);
      expect(macroBars(tester), [0, 0, 0]);
      await tester.tap(find.text('Tortilla de antes'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Proteína:'), findsNothing);
    });
  });
}
