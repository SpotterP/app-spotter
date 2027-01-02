import 'package:app_spotter/theme/app_palette.dart';
import 'package:app_spotter/theme/app_theme.dart';
import 'package:app_spotter/widgets/meals/calorie_balance.dart';
import 'package:app_spotter/widgets/meals/meal_bar.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Widget _host(
  Widget child, {
  ThemeData? theme,
  bool disableAnimations = false,
}) =>
    MaterialApp(
      theme: theme ?? AppTheme.dark(),
      builder: (context, c) => MediaQuery(
        data: MediaQuery.of(context).copyWith(disableAnimations: disableAnimations),
        child: c!,
      ),
      home: Scaffold(body: Center(child: child)),
    );

void main() {
  double fill(WidgetTester tester) => tester.widget<MealBar>(find.byType(MealBar)).value;

  group('CalorieBalance', () {
    test('budgetFraction limita entre 0 y 1', () {
      expect(budgetFraction(-200, 2000), 0.0);
      expect(budgetFraction(0, 2000), 0.0);
      expect(budgetFraction(1000, 2000), 0.5);
      expect(budgetFraction(2600, 2000), 1.0);
      expect(budgetFraction(500, null), 0.0);
      expect(budgetFraction(500, 0), 0.0);
    });

    testWidgets('enseña lo que queda hoy', (tester) async {
      await tester.pumpWidget(_host(const CalorieBalance(eaten: 1450, goal: 2200)));

      expect(find.text('Te quedan'), findsOneWidget);
      expect(find.text('750'), findsOneWidget);
      expect(find.text('kcal de las 2.200 de hoy'), findsOneWidget);
      expect(fill(tester), closeTo(0.659, 0.001));
    });

    testWidgets('al pasarse lo dice en color de peligro y la barra se queda en 1', (tester) async {
      for (final theme in [AppTheme.light(), AppTheme.dark()]) {
        await tester.pumpWidget(_host(const CalorieBalance(eaten: 2500, goal: 2000), theme: theme));
        await tester.pumpAndSettle();

        expect(find.text('Te has pasado'), findsOneWidget);
        expect(tester.widget<Text>(find.text('500')).style!.color, theme.extension<AppPalette>()!.danger);
        expect(fill(tester), 1);
      }
    });

    testWidgets('otro día enseña lo comido', (tester) async {
      await tester.pumpWidget(_host(const CalorieBalance(eaten: 1800, goal: 2000, isToday: false)));

      expect(find.text('Comiste'), findsOneWidget);
      expect(find.text('1.800'), findsOneWidget);
      expect(find.text('de 2.000 kcal'), findsOneWidget);
    });

    testWidgets('sin objetivo la barra va vacía y avisa', (tester) async {
      await tester.pumpWidget(_host(const CalorieBalance(eaten: 800, goal: null)));

      expect(find.text('800'), findsOneWidget);
      expect(find.text('Pon tu objetivo de calorías en tu perfil para ver cuánto te queda'), findsOneWidget);
      expect(fill(tester), 0);
    });

    testWidgets('respeta el movimiento reducido', (tester) async {
      await tester.pumpWidget(_host(const MediaQuery(data: MediaQueryData(disableAnimations: true), child: CalorieBalance(eaten: 1000, goal: 2000))));

      expect(tester.widget<AnimatedFractionallySizedBox>(find.byType(AnimatedFractionallySizedBox)).duration, Duration.zero);
    });

    testWidgets('la barra se lee con lo comido y el objetivo', (tester) async {
      await tester.pumpWidget(_host(const CalorieBalance(eaten: 1450, goal: 2200)));

      expect(find.bySemanticsLabel('1.450 de 2.200 kcal'), findsOneWidget);
    });
  });
}
