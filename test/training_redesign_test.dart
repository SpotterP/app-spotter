import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:app_spotter/widgets/week_goal_card.dart';

Widget host(Widget child) =>
    MaterialApp(home: Scaffold(body: SingleChildScrollView(child: child)));

void main() {
  group('WeekGoalCard', () {
    testWidgets('sin racha invita a cumplir el objetivo para que nazca la mascota', (tester) async {
      await tester.pumpWidget(host(WeekGoalCard(done: 1, goal: 4, onChange: () {}, weeklyStreak: 0)));
      expect(find.text('1 de 4 entrenos'), findsOneWidget);
      expect(find.text('Te faltan 3 entrenos'), findsOneWidget);
      expect(find.text('Cumple tu objetivo esta semana para que nazca tu mascota'), findsOneWidget);
    });

    testWidgets('con racha muestra la racha y la mascota', (tester) async {
      await tester.pumpWidget(host(WeekGoalCard(done: 2, goal: 4, onChange: () {}, weeklyStreak: 3)));
      expect(find.textContaining('Racha de 3 semanas'), findsOneWidget);
      expect(find.textContaining('con Osi'), findsOneWidget);
    });
  });
}