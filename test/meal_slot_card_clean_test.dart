// ignore_for_file: deprecated_member_use

import 'package:app_spotter/models/meal.dart';
import 'package:app_spotter/widgets/meal_slot_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

// Escenarios de la tarjeta #282: lista limpia en Comidas sin códigos largos de USDA,
// macros legibles, total completo a la derecha y resumen sin cortar a mitad de un nombre.
void main() {
  Meal item(
    String id,
    String name, {
    required int grams,
    required int calories,
    String? source = 'USDA FoodData Central (Survey (FNDDS); 2707136)',
    double? protein,
    double? carbs,
    double? fat,
  }) =>
      Meal(
        id: id,
        food: Food(id: 'f-$id', name: name, caloriesPer100g: 100),
        grams: grams,
        date: '2026-12-30',
        calories: calories,
        mealTime: 'comida',
        source: source,
        protein: protein,
        carbs: carbs,
        fat: fat,
      );

  testWidgets('muestra cada alimento limpio en una línea sin códigos USDA, con macros y total completo', (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final meals = [
      item('1', 'Bread, white, toasted', grams: 50, calories: 145),
      item('2', 'Pasta with tomato-based sauce and cheese', grams: 300, calories: 372),
      item('3', 'Cheese, cream', grams: 30, calories: 102, protein: 1.9, carbs: 1.7, fat: 10.3),
      item('4', 'Olive oil', grams: 10, calories: 88),
      item('5', 'Apple, raw', grams: 100, calories: 52),
      item('6', 'Tomatoes, raw', grams: 150, calories: 30),
    ];

    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: SingleChildScrollView(
          child: MealSlotCard(
            time: 'comida',
            meals: meals,
            onAdd: () {},
            onDelete: (_) {},
          ),
        ),
      ),
    ));
    await tester.pumpAndSettle();

    // Escenario 1 y 2: no sale el texto largo de códigos USDA
    expect(find.textContaining('USDA FoodData Central'), findsNothing);
    expect(find.textContaining('FNDDS'), findsNothing);
    expect(find.text('Bread, white, toasted'), findsOneWidget);
    expect(find.text('50 g'), findsOneWidget);
    expect(find.text('145 kcal'), findsOneWidget);

    // Macros legibles sin códigos
    expect(find.text('P 1,9 · H 1,7 · G 10,3'), findsOneWidget);

    // Escenario 3: el total 789 kcal se ve completo a la derecha sin recortes ni overflow
    expect(find.text('789 kcal'), findsOneWidget);

    // Escenario 4: en pantalla estrecha el resumen nunca corta a mitad de un alimento
    expect(find.text('6 alimentos'), findsOneWidget);
    expect(find.textContaining('...'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('el resumen muestra los nombres completos que caben seguidos de +N más sin cortar ninguno', (tester) async {
    tester.view.physicalSize = const Size(420, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final meals = [
      item('1', 'Pan', grams: 50, calories: 145),
      item('2', 'Pasta with tomato-based sauce and cheese', grams: 300, calories: 372),
      item('3', 'Cheese, cream', grams: 30, calories: 102),
    ];

    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: MealSlotCard(
          time: 'comida',
          meals: meals,
          onAdd: () {},
          onDelete: (_) {},
        ),
      ),
    ));
    await tester.pumpAndSettle();

    expect(find.text('Pan · +2 más'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
