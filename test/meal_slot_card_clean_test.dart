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
    tester.view.physicalSize = const Size(320, 800);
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

    // No sale el texto largo de códigos USDA
    expect(find.textContaining('USDA FoodData Central'), findsNothing);
    expect(find.textContaining('FNDDS'), findsNothing);
    expect(find.text('Bread, white, toasted'), findsOneWidget);
    expect(find.text('145 kcal'), findsOneWidget);
    // El total se ve completo, sin recortes ni overflow
    expect(find.text('789 kcal'), findsOneWidget);
    expect(tester.takeException(), isNull);

    // La cantidad y los macros están al tocar el alimento
    await tester.tap(find.text('Cheese, cream'));
    await tester.pumpAndSettle();
    expect(find.text('30 g, 102 kcal'), findsOneWidget);
    for (final line in ['Proteína: 1,9 g', 'Hidratos: 1,7 g', 'Grasa: 10,3 g']) {
      expect(find.text(line), findsOneWidget, reason: line);
    }
    expect(tester.takeException(), isNull);
  });
}
