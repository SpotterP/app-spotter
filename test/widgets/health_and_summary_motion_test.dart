import 'package:app_spotter/models/body_muscles.dart';
import 'package:app_spotter/models/period_muscles.dart';
import 'package:app_spotter/models/progress.dart';
import 'package:app_spotter/models/training.dart';
import 'package:app_spotter/models/workout.dart';
import 'package:app_spotter/screens/session_summary_screen.dart';
import 'package:app_spotter/theme/app_colors.dart';
import 'package:app_spotter/theme/app_theme.dart';
import 'package:app_spotter/utils/meal_math.dart';
import 'package:app_spotter/widgets/body_figure.dart';
import 'package:app_spotter/widgets/health_buffer_bar.dart';
import 'package:app_spotter/widgets/macros_card.dart';
import 'package:app_spotter/widgets/meals/meal_bar.dart';
import 'package:app_spotter/widgets/odometer_text.dart';
import 'package:app_spotter/widgets/profile_stats.dart';
import 'package:app_spotter/widgets/recovery_card.dart';
import 'package:app_spotter/widgets/streak_pet.dart';
import 'package:app_spotter/widgets/tactile_press.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

// T13 (S12): las barras de buffer y los odómetros de RecoveryCard, MacrosCard, StreakPet,
// SessionSummaryScreen y ProfileStats: cada cifra y barra nueva con su animación, su semántica
// y su comportamiento con "menos movimiento" y en los dos temas.
void main() {
  Widget host(Widget child, {ThemeData? theme, bool disableAnimations = false}) => MaterialApp(
        theme: theme ?? AppTheme.dark(),
        builder: (context, c) => MediaQuery(
          data: MediaQuery.of(context).copyWith(disableAnimations: disableAnimations),
          child: c!,
        ),
        home: Scaffold(body: SingleChildScrollView(child: child)),
      );

  List<String> odometerValues(WidgetTester tester) =>
      tester.widgetList<OdometerText>(find.byType(OdometerText)).map((o) => o.value).toList();

  List<double> barValues(WidgetTester tester) =>
      tester.widgetList<HealthBufferBar>(find.byType(HealthBufferBar)).map((b) => b.value).toList();

  List<double> mealValues(WidgetTester tester) => tester.widgetList<MealBar>(find.byType(MealBar)).map((b) => b.value).toList();

  group('RecoveryCard', () {
    // Jueves 3 de diciembre de 2026 a las 18:00
    final now = DateTime(2026, 12, 3, 18);
    String ago(num hours) => now.subtract(Duration(minutes: (hours * 60).round())).toUtc().toIso8601String();

    PeriodMuscles answer(PeriodRange range, List<Map<String, dynamic>> groups) => PeriodMuscles.fromJson({
          'from': range.from.toUtc().toIso8601String(),
          'to': range.to.toUtc().toIso8601String(),
          'totalSessions': groups.isEmpty ? 0 : 3,
          'groups': groups,
        });

    Map<String, dynamic> group(String category, num hoursAgo) => {'category': category, 'sets': 6, 'volume': 3000, 'lastDate': ago(hoursAgo), 'exercises': []};

    // Pierna hace 10 h (cargado), pecho hace 50 h (casi) y brazo hace 60 h (recuperado)
    final mixed = [group('LEGS', 10), group('CHEST', 50), group('ARMS', 60)];

    Future<void> pumpRecovery(WidgetTester tester, List<Map<String, dynamic>> groups,
        {ThemeData? theme, bool disableAnimations = false}) async {
      await tester.runAsync(() async {
        await BodyAssets.load(BodyView.front);
        await BodyAssets.load(BodyView.back);
      });
      await tester.pumpWidget(host(
        RecoveryCard(refreshKey: 'a', loader: (range) async => answer(range, groups), now: () => now),
        theme: theme,
        disableAnimations: disableAnimations,
      ));
      await tester.pumpAndSettle();
    }

    testWidgets('con 3 grupos entrenados y 1 recuperado enseña el 33 % en odómetro y barra', (tester) async {
      await pumpRecovery(tester, mixed);

      expect(barValues(tester), [closeTo(1 / 3, 0.01)]);
      expect(odometerValues(tester), contains('33 %'));
      expect(find.text('Grupos recuperados'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('la barra explica su porcentaje con el lector de pantalla', (tester) async {
      await pumpRecovery(tester, mixed);

      // El contrato de semántica viaja en la widget HealthBufferBar (el nodo se comprueba
      // en health_buffer_bar_test con la barra suelta)
      expect(
        tester.widget<HealthBufferBar>(find.byType(HealthBufferBar)).semanticsLabel,
        '33 % de los grupos entrenados recuperados',
      );
    });

    testWidgets('sin entrenos en 7 días no hay barra ni porcentaje inventado', (tester) async {
      await pumpRecovery(tester, []);

      expect(find.byType(HealthBufferBar), findsNothing);
      expect(find.text('No has entrenado en los últimos 7 días.'), findsOneWidget);
    });

    testWidgets('con movimiento reducido la barra salta al valor y no queda nada en marcha', (tester) async {
      await pumpRecovery(tester, mixed, disableAnimations: true);
      await tester.pump(const Duration(milliseconds: 120));
      await tester.pumpAndSettle();

      expect(tester.hasRunningAnimations, isFalse);
      expect(barValues(tester), [closeTo(1 / 3, 0.01)]);
    });

    testWidgets('se pinta sin excepciones en tema claro y oscuro', (tester) async {
      for (final theme in [AppTheme.light(), AppTheme.dark()]) {
        await pumpRecovery(tester, mixed, theme: theme);
        expect(tester.takeException(), isNull, reason: '$theme');
        expect(barValues(tester), isNotEmpty);
      }
    });
  });

  group('MacrosCard', () {
    testWidgets('cada macro tiene su barra de buffer y sus gramos en odómetro', (tester) async {
      await tester.pumpWidget(host(const MacrosCard(macros: MacroTotals(protein: 46.5, carbs: 0, fat: 5.4))));
      await tester.pumpAndSettle();

      expect(mealValues(tester), [closeTo(0.9, 0.01), 0, closeTo(0.1, 0.01)]);
      expect(odometerValues(tester), ['46,5', '0', '5,4']);
      expect(tester.takeException(), isNull);
    });

    testWidgets('cada barra lleva la semántica con el macro y sus gramos', (tester) async {
      await tester.pumpWidget(host(const MacrosCard(macros: MacroTotals(protein: 46.5, carbs: 0, fat: 5.4))));
      await tester.pumpAndSettle();

      // El contrato de semántica viaja en la widget MealBar; el nodo suelto bajo
      // Card se cubre en health_buffer_bar_test, y el de la franja en StreakPet más abajo
      expect(
        tester.widgetList<MealBar>(find.byType(MealBar)).map((b) => b.semanticsLabel),
        ['Proteína 46,5 gramos', 'Hidratos 0 gramos', 'Grasas 5,4 gramos'],
      );
    });

    testWidgets('con movimiento reducido y en los dos temas las barras salen al valor', (tester) async {
      for (final theme in [AppTheme.light(), AppTheme.dark()]) {
        await tester.pumpWidget(host(
          const MacrosCard(macros: MacroTotals(protein: 46.5, carbs: 0, fat: 5.4)),
          theme: theme,
          disableAnimations: true,
        ));
        await tester.pump(const Duration(milliseconds: 60));
        await tester.pumpAndSettle();

        expect(tester.hasRunningAnimations, isFalse, reason: '$theme');
        expect(mealValues(tester), [closeTo(0.9, 0.01), 0, closeTo(0.1, 0.01)]);
        expect(tester.takeException(), isNull, reason: '$theme');
      }
    });
  });

  group('StreakPet', () {
    setUp(() => SharedPreferences.setMockInitialValues({}));

    ProgressSummary summary(int weeks, {int sessions = 2, int goal = 3}) =>
        ProgressSummary(streak: 0, weeklyStreak: weeks, weekSessions: sessions, weeklyGoal: goal, records: [], weeks: []);

    Future<void> pumpPet(WidgetTester tester, ProgressSummary s, {String? userId, ThemeData? theme, bool disableAnimations = false}) async {
      await tester.pumpWidget(host(
        StreakPet(summary: s, userId: userId),
        theme: theme,
        disableAnimations: disableAnimations,
      ));
      await tester.pumpAndSettle();
    }

    int litFlames(WidgetTester tester, ThemeData theme) {
      final flame = theme.brightness == Brightness.dark ? AppColors.darkFigureIntensity[3] : AppColors.lightFigureIntensity[3];
      return tester.widgetList<Icon>(find.byIcon(Icons.local_fire_department)).where((i) => i.color == flame).length;
    }

    testWidgets('la barra de etapa es una HealthBufferBar y la franja enciende las semanas de racha', (tester) async {
      final theme = AppTheme.dark();
      await pumpPet(tester, summary(3), theme: theme);

      expect(barValues(tester), [0.5]);
      expect(find.byIcon(Icons.local_fire_department), findsNWidgets(7));
      expect(litFlames(tester, theme), 3);
      // El punto activo solo bajo la última semana encendida
      expect(find.byKey(const ValueKey('streak-active-dot')), findsOneWidget);
    });

    testWidgets('con racha máxima todas las llamas encendidas y barra llena', (tester) async {
      final theme = AppTheme.light();
      await pumpPet(tester, summary(8), theme: theme);

      expect(barValues(tester), [1]);
      expect(litFlames(tester, theme), 7);
      expect(find.byKey(const ValueKey('streak-active-dot')), findsOneWidget);
    });

    testWidgets('sin racha ninguna llama encendida ni punto activo', (tester) async {
      final theme = AppTheme.dark();
      await pumpPet(tester, summary(0, sessions: 0), theme: theme);

      expect(barValues(tester), [0]);
      expect(litFlames(tester, theme), 0);
      expect(find.byKey(const ValueKey('streak-active-dot')), findsNothing);
    });

    testWidgets('la franja cuenta las semanas de racha con el lector de pantalla', (tester) async {
      final handle = tester.ensureSemantics();
      await pumpPet(tester, summary(3));

      expect(find.bySemanticsLabel('Racha: 3 de las últimas 7 semanas con el objetivo cumplido'), findsOneWidget);
      handle.dispose();
    });

    testWidgets('el aviso de crecimiento entra con animación y se asienta', (tester) async {
      SharedPreferences.setMockInitialValues({'petStage.u1': 'young'});
      await tester.pumpWidget(host(StreakPet(summary: summary(4), userId: 'u1')));
      await tester.pump(const Duration(milliseconds: 150));
      expect(find.text('¡Tu mascota ha crecido! Ahora es atleta'), findsOneWidget);
      // Entra con animación (escala + opacidad)
      expect(tester.hasRunningAnimations, isTrue);

      await tester.pumpAndSettle();
      expect(tester.hasRunningAnimations, isFalse);
    });

    testWidgets('con movimiento reducido la franja y el aviso están quietos', (tester) async {
      SharedPreferences.setMockInitialValues({'petStage.u1': 'young'});
      await tester.pumpWidget(host(
        StreakPet(summary: summary(4), userId: 'u1'),
        disableAnimations: true,
      ));
      await tester.pump(const Duration(milliseconds: 120));
      await tester.pumpAndSettle();

      expect(tester.hasRunningAnimations, isFalse);
      expect(find.text('¡Tu mascota ha crecido! Ahora es atleta'), findsOneWidget);
    });

    testWidgets('se pinta sin excepciones en tema claro y oscuro', (tester) async {
      for (final theme in [AppTheme.light(), AppTheme.dark()]) {
        await pumpPet(tester, summary(3), theme: theme);
        expect(tester.takeException(), isNull, reason: '$theme');
      }
    });
  });

  group('SessionSummaryScreen', () {
    final exercises = [
      ActiveExercise(exercise: Exercise(id: 'e1', name: 'Prensa', category: 'LEGS', muscle: 'Cuádriceps'))
        ..sets.addAll([ActiveSet(reps: 10, weight: 100), ActiveSet(reps: 10, weight: 100)]),
    ];

    Widget screen({bool disableAnimations = false, ThemeData? theme}) => MaterialApp(
          theme: theme ?? AppTheme.dark(),
          builder: (context, c) => MediaQuery(
            data: MediaQuery.of(context).copyWith(disableAnimations: disableAnimations),
            child: c!,
          ),
          home: SessionSummaryScreen(
            startedAt: DateTime.now().subtract(const Duration(minutes: 45)),
            exercises: exercises,
            recordText: 'Prensa · 100 kg × 10',
            achievementText: '10 entrenos completados',
          ),
        );

    testWidgets('las 3 cifras entran escalonadas y el KPI roda en odómetro', (tester) async {
      await tester.pumpWidget(screen());
      await tester.pump(const Duration(milliseconds: 150));
      // Las entradas escalonadas siguen en marcha
      expect(tester.hasRunningAnimations, isTrue);

      await tester.pumpAndSettle();
      expect(tester.hasRunningAnimations, isFalse);
      expect(odometerValues(tester), containsAll(['2', '2.000 kg']));
      expect(find.text('TIEMPO'), findsOneWidget);
      expect(find.text('SERIES'), findsOneWidget);
      expect(find.text('VOLUMEN'), findsOneWidget);
    });

    testWidgets('las tarjetas de récord y logro entran con resorte y su brillo se asienta', (tester) async {
      await tester.pumpWidget(screen());
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.text('Nuevo récord'), findsOneWidget);
      expect(find.text('Nuevo logro'), findsOneWidget);
      // Resorte + shimmer en marcha
      expect(tester.hasRunningAnimations, isTrue);

      await tester.pumpAndSettle();
      expect(tester.hasRunningAnimations, isFalse);
      expect(tester.takeException(), isNull);
    });

    testWidgets('con movimiento reducido todo aparece quieto', (tester) async {
      await tester.pumpWidget(screen(disableAnimations: true));
      await tester.pump(const Duration(milliseconds: 120));
      await tester.pumpAndSettle();

      expect(tester.hasRunningAnimations, isFalse);
      expect(odometerValues(tester), containsAll(['2', '2.000 kg']));
      expect(find.text('Nuevo récord'), findsOneWidget);
    });

    testWidgets('se pinta sin excepciones en tema claro y oscuro', (tester) async {
      for (final theme in [AppTheme.light(), AppTheme.dark()]) {
        await tester.pumpWidget(screen(theme: theme));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: '$theme');
      }
    });
  });

  group('ProfileStats', () {
    testWidgets('los KPI rodan en odómetro y las fichas tienen feedback táctil', (tester) async {
      await tester.pumpWidget(host(const ProfileStats(streakWeeks: 3, weeklyGoal: 4, sessions: 42)));
      await tester.pumpAndSettle();

      expect(odometerValues(tester), ['3', '4', '42']);
      expect(find.byType(TactilePress), findsNWidgets(3));
      expect(find.text('RACHA'), findsOneWidget);
      expect(find.text('sem'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('sin datos las cifras salen como guion', (tester) async {
      await tester.pumpWidget(host(const ProfileStats()));
      await tester.pumpAndSettle();

      expect(find.text('—'), findsNWidgets(3));
      expect(find.byType(OdometerText), findsNothing);
    });

    testWidgets('con movimiento reducido y en los dos temas no queda nada en marcha', (tester) async {
      for (final theme in [AppTheme.light(), AppTheme.dark()]) {
        await tester.pumpWidget(host(
          const ProfileStats(streakWeeks: 3, weeklyGoal: 4, sessions: 42),
          theme: theme,
          disableAnimations: true,
        ));
        await tester.pump(const Duration(milliseconds: 60));
        await tester.pumpAndSettle();

        expect(tester.hasRunningAnimations, isFalse, reason: '$theme');
        expect(odometerValues(tester), ['3', '4', '42']);
        expect(tester.takeException(), isNull, reason: '$theme');
      }
    });
  });
}
