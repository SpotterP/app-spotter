import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:app_spotter/models/recovery.dart';
import 'package:app_spotter/screens/training_screen.dart';
import 'package:app_spotter/theme/app_colors.dart';
import 'package:app_spotter/theme/app_theme.dart';
import 'package:app_spotter/widgets/week_goal_card.dart';

Widget host(Widget child) =>
    MaterialApp(home: Scaffold(body: SingleChildScrollView(child: child)));

void main() {
  group('CaloriesTodayCard', () {
    testWidgets('con objetivo muestra las kcal comidas sobre el objetivo', (tester) async {
      await tester.pumpWidget(host(const CaloriesTodayCard(eaten: 1200, goal: 2000)));
      expect(find.text('CALORÍAS HOY'), findsOneWidget);
      expect(find.text('1200 / 2000'), findsOneWidget);
    });

    testWidgets('sin objetivo invita a ponerlo en el perfil', (tester) async {
      await tester.pumpWidget(host(const CaloriesTodayCard(eaten: null, goal: null)));
      expect(find.text('CALORÍAS HOY'), findsOneWidget);
      expect(find.text('Pon tu objetivo de kcal en el perfil'), findsOneWidget);
      expect(find.textContaining('/'), findsNothing);
    });
  });

  group('RecoveryTodayCard', () {
    testWidgets('muestra músculos listos y cargados', (tester) async {
      await tester.pumpWidget(host(RecoveryTodayCard(groups: [
        GroupRecovery(category: 'LEGS', state: RecoveryState.recovered, lastDate: DateTime(2026, 12, 7), hoursLeft: 0),
        GroupRecovery(category: 'BACK', state: RecoveryState.loaded, lastDate: DateTime(2026, 12, 10), hoursLeft: 60),
      ])));
      expect(find.text('RECUPERACIÓN'), findsOneWidget);
      expect(find.text('Pierna: lista'), findsOneWidget);
      expect(find.text('Espalda: cargada'), findsOneWidget);
    });

    testWidgets('sin datos esta semana muestra mensaje vacío', (tester) async {
      await tester.pumpWidget(host(RecoveryTodayCard(groups: [
        GroupRecovery(category: 'LEGS', state: RecoveryState.noData, lastDate: null, hoursLeft: 0),
      ])));
      expect(find.text('RECUPERACIÓN'), findsOneWidget);
      expect(find.text('Sin entrenos esta semana'), findsOneWidget);
    });
  });

  group('RecoveryTodayCard colores', () {
    for (final (theme, ready, almost) in [
      (AppTheme.light(), AppColors.lightSuccess, AppColors.lightSpotText),
      (AppTheme.dark(), AppColors.darkSuccess, AppColors.darkFigureRecovery[1]),
    ]) {
      testWidgets('los puntos usan colores del tema ${theme.brightness.name}', (tester) async {
        await tester.pumpWidget(MaterialApp(
          theme: theme,
          home: Scaffold(
            body: RecoveryTodayCard(groups: [
              GroupRecovery(category: 'LEGS', state: RecoveryState.recovered, lastDate: DateTime(2026, 12, 7), hoursLeft: 0),
              GroupRecovery(category: 'BACK', state: RecoveryState.almost, lastDate: DateTime(2026, 12, 9), hoursLeft: 5),
            ]),
          ),
        ));
        await tester.pumpAndSettle();

        final dots = tester
            .widgetList<Container>(find.byType(Container))
            .map((c) => c.decoration)
            .whereType<BoxDecoration>()
            .where((d) => d.shape == BoxShape.circle)
            .map((d) => d.color)
            .toList();
        expect(dots, [ready, almost]);
      });
    }
  });

  group('WeekGoalCard', () {
    testWidgets('sin racha invita a cumplir el objetivo para que nazca la mascota', (tester) async {
      await tester.pumpWidget(host(WeekGoalCard(done: 1, goal: 4, onChange: () {}, weeklyStreak: 0)));
      expect(find.text('Esta semana: 1 de 4'), findsOneWidget);
      expect(find.text('Cumple tu objetivo esta semana para que nazca tu mascota'), findsOneWidget);
    });

    testWidgets('con racha muestra la racha y la mascota', (tester) async {
      await tester.pumpWidget(host(WeekGoalCard(done: 2, goal: 4, onChange: () {}, weeklyStreak: 3)));
      expect(find.textContaining('Racha de 3 semanas'), findsOneWidget);
      expect(find.textContaining('tu mascota es una'), findsOneWidget);
    });
  });
}