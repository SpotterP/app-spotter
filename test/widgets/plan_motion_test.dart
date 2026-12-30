// Este archivo usa widgets de material.dart, que Flutter marca como obsoleto (el mismo aviso que
// tiene el resto de la app). Se silencia aquí para que este test no sume incidencias nuevas.
// ignore_for_file: deprecated_member_use

// Motion del flujo de Plan (T12): las fichas del día estilo Dayrise en la tira semanal, el cruce
// suave Semana ↔ Mes, la transición del panel del día y los círculos de día de la tarjeta de
// rutina. Comprueba también que todo honra `MediaQuery.disableAnimationsOf` y que sale bien en
// tema claro y oscuro.
import 'dart:math' as math;

import 'package:app_spotter/models/user.dart';
import 'package:app_spotter/models/workout.dart';
import 'package:app_spotter/providers/auth_provider.dart';
import 'package:app_spotter/screens/plan_screen.dart';
import 'package:app_spotter/services/reminder_service.dart';
import 'package:app_spotter/theme/app_theme.dart';
import 'package:app_spotter/widgets/plan_day_panel.dart';
import 'package:app_spotter/widgets/plan_routine_card.dart';
import 'package:app_spotter/widgets/plan_week_strip.dart';
import 'package:app_spotter/widgets/tactile_press.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helper/fake_reminder_notifier.dart';

// El lunes de la semana actual y la fecha AAAA-MM-DD de un día
DateTime mondayOf(DateTime now) => DateTime(now.year, now.month, now.day - (now.weekday - 1));
String dateKey(DateTime d) => '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

Workout routine({String id = 'w1', String name = 'Pierna', List<String> days = const []}) => Workout(
      id: id,
      name: name,
      days: days,
      exercises: [
        WorkoutExercise(exercise: Exercise(id: 'e-$id', name: 'Sentadilla', category: 'LEGS'), sets: 4, reps: 10),
      ],
    );

// Anfitrión: la app con tema claro u oscuro y, si se pide, con las animaciones reducidas
Widget host(Widget child, {ThemeData? theme, bool reduce = false}) => MaterialApp(
      theme: theme ?? AppTheme.dark(),
      home: Scaffold(
        body: Builder(builder: (context) {
          final body = reduce
              ? MediaQuery(data: MediaQuery.of(context).copyWith(disableAnimations: true), child: child)
              : child;
          return SingleChildScrollView(padding: const EdgeInsets.all(16), child: body);
        }),
      ),
    );

// La escala más grande de todos los `Transform` del árbol (para ver si un "pop" está en marcha)
double maxScaleOf(WidgetTester tester) {
  var max = 1.0;
  for (final el in find.byType(Transform).evaluate()) {
    final transform = el.widget as Transform;
    max = math.max(max, transform.transform.getMaxScaleOnAxis());
  }
  return max;
}

void main() {
  group('Tira semanal estilo Dayrise', () {
    final now = DateTime.now();
    final monday = mondayOf(now);
    final todayIndex = now.weekday - 1;
    // El día hecho de la tira: uno distinto de hoy si se puede
    final doneIndex = todayIndex == 0 ? 1 : 0;
    final doneKey = weekDays[doneIndex].$1;

    Widget strip({Set<String>? trained, bool reduce = false, ThemeData? theme}) => host(
          PlanWeekStrip(
            monday: monday,
            workouts: [routine(days: [doneKey])],
            trainedDays: trained ?? {dateKey(monday.add(Duration(days: doneIndex)))},
            today: now,
          ),
          reduce: reduce,
          theme: theme,
        );

    testWidgets('la ficha de hoy es un mosaico luminoso: esquinas 14, degradado, brillo y escala 1.04', (tester) async {
      await tester.pumpWidget(strip());

      final tile = tester.widget<AnimatedContainer>(find.byKey(Key('strip-${weekDays[todayIndex].$1}')));
      final deco = tile.decoration as BoxDecoration;
      expect(deco.borderRadius, BorderRadius.circular(14));
      expect(deco.border!.top.color, Theme.of(tester.element(find.byKey(Key('strip-${weekDays[todayIndex].$1}' )))).colorScheme.primary);
      // Degradado de acento de arriba abajo y brillo suave alrededor
      expect(deco.gradient, isA<LinearGradient>());
      expect((deco.gradient as LinearGradient).begin, Alignment.topCenter);
      expect(deco.boxShadow, isNotEmpty);
      expect(tile.duration, const Duration(milliseconds: 200));
      expect(tile.curve, Curves.easeOutCubic);

      // Escala sutil de la ficha activa y feedback táctil alrededor
      final scale = tester.widget<AnimatedScale>(find.ancestor(of: find.byKey(Key('strip-${weekDays[todayIndex].$1}')), matching: find.byType(AnimatedScale)));
      expect(scale.scale, 1.04);
      expect(find.ancestor(of: find.byKey(Key('strip-${weekDays[todayIndex].$1}')), matching: find.byType(TactilePress)), findsWidgets);
      expect(tester.takeException(), isNull);
    });

    testWidgets('los días entrenados llevan una pip luminosa con check debajo', (tester) async {
      await tester.pumpWidget(strip());

      final pip = find.byKey(Key('strip-pip-$doneKey'));
      expect(pip, findsOneWidget);
      final pipDeco = (tester.widget<Container>(pip)).decoration as BoxDecoration;
      expect(pipDeco.shape, BoxShape.circle);
      expect(pipDeco.boxShadow, isNotEmpty); // la pip brilla
      expect(find.descendant(of: pip, matching: find.byIcon(Icons.check)), findsOneWidget);

      // Los días sin entrenar no llevan pip
      expect(find.byKey(Key('strip-pip-${weekDays[todayIndex].$1}')), findsNothing);
    });

    testWidgets('con las animaciones reducidas, las fichas van directas (duración cero y escala al instante)', (tester) async {
      await tester.pumpWidget(strip(reduce: true));

      final tile = tester.widget<AnimatedContainer>(find.byKey(Key('strip-${weekDays[todayIndex].$1}')));
      expect(tile.duration, Duration.zero);
      // La escala del día activo es un estado visual: se aplica al instante, sin animación
      final scale = tester.widget<AnimatedScale>(find.ancestor(of: find.byKey(Key('strip-${weekDays[todayIndex].$1}')), matching: find.byType(AnimatedScale)));
      expect(scale.scale, 1.04);
      expect(scale.duration, Duration.zero);
      expect(tester.takeException(), isNull);
    });

    testWidgets('sale bien en tema claro y en oscuro', (tester) async {
      for (final theme in [AppTheme.light(), AppTheme.dark()]) {
        await tester.pumpWidget(strip(theme: theme));
        await tester.pumpAndSettle();
        final tile = find.byKey(Key('strip-${weekDays[todayIndex].$1}'));
        final deco = tester.widget<AnimatedContainer>(tile).decoration as BoxDecoration;
        expect(deco.border, isNotNull);
        expect(deco.gradient, isA<LinearGradient>());
        expect(tester.takeException(), isNull);
      }
    });
  });

  group('PlanScreen', () {
    late List<Object?> puts;

    setUp(() {
      SharedPreferences.setMockInitialValues({});
      puts = [];
    });

    Future<void> open(WidgetTester tester) async {
      tester.view.physicalSize = const Size(360, 1600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      final workouts = [
        {'_id': '1', 'name': 'Pierna', 'days': <String>[], 'exercises': []},
      ];
      final auth = AuthProvider(httpRequest: (path, {method = 'GET', body, token}) async {
        if (method == 'PUT') puts.add(body!['days']);
        return {'workouts': workouts, 'workout': workouts.first, 'days': <dynamic>[], 'sessions': <dynamic>[]};
      });
      auth.user = User(id: 'u1', name: 'Marta', email: 'marta@example.com', role: 'USER');
      auth.token = 't';
      auth.refreshToken = 'r';

      await tester.pumpWidget(ChangeNotifierProvider<AuthProvider>.value(
        value: auth,
        child: MaterialApp(
          theme: AppTheme.dark(),
          home: Scaffold(body: PlanScreen(reminders: ReminderService(FakeNotifier()))),
        ),
      ));
      await tester.pumpAndSettle();
    }

    testWidgets('Semana ↔ Mes se cruza con fundido y deslizamiento (260 ms, easeOutCubic)', (tester) async {
      await open(tester);

      // El Skeletonizer también lleva un AnimatedSwitcher interno: buscamos el de la vista (260 ms)
      final vistas = find.byType(AnimatedSwitcher).evaluate().map((e) => e.widget as AnimatedSwitcher).where((s) => s.duration == const Duration(milliseconds: 260));
      expect(vistas, hasLength(1));
      final switcher = vistas.single;
      expect(switcher.switchInCurve, Curves.easeOutCubic);

      await tester.tap(find.text('Mes'));
      await tester.pump();
      // A mitad del cruce, la vista que sale y la que entra se ven a la vez
      await tester.pump(const Duration(milliseconds: 130));
      expect(find.text('TUS RUTINAS'), findsOneWidget);
      expect(find.text('ENTRENOS'), findsOneWidget);

      await tester.pumpAndSettle();
      expect(find.text('TUS RUTINAS'), findsNothing);
      expect(find.text('ENTRENOS'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('PlanDayPanel', () {
    Widget panelBody(DateTime date) => PlanDayPanel(
          date: date,
          today: DateTime(2026, 12, 20),
          workouts: const [],
          trained: false,
          onStart: (_) {},
          onView: (_) {},
          onRemove: (_) {},
          onAssign: () {},
        );

    Widget panel(DateTime date) => host(panelBody(date));

    testWidgets('el contenido del día se cruza con fundido y deslizamiento vertical (220 ms)', (tester) async {
      await tester.pumpWidget(panel(DateTime(2026, 12, 7))); // lunes
      expect(find.text('LUNES 7'), findsOneWidget);

      final switcher = tester.widget<AnimatedSwitcher>(find.byType(AnimatedSwitcher));
      expect(switcher.duration, const Duration(milliseconds: 220));
      expect(switcher.switchInCurve, Curves.easeOutCubic);

      await tester.pumpWidget(panel(DateTime(2026, 12, 8))); // martes
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 110));
      // A mitad del cruce, los dos días se ven a la vez
      expect(find.text('LUNES 7'), findsOneWidget);
      expect(find.text('MARTES 8'), findsOneWidget);

      await tester.pumpAndSettle();
      expect(find.text('LUNES 7'), findsNothing);
      expect(find.text('MARTES 8'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('con las animaciones reducidas el cambio va directo', (tester) async {
      Widget reduced(DateTime date) => MaterialApp(
            home: Scaffold(
              body: Builder(builder: (context) => SingleChildScrollView(
                    child: MediaQuery(
                      data: MediaQuery.of(context).copyWith(disableAnimations: true),
                      child: panelBody(date),
                    ),
                  )),
            ),
          );

      await tester.pumpWidget(reduced(DateTime(2026, 12, 7)));
      expect(tester.widget<AnimatedSwitcher>(find.byType(AnimatedSwitcher)).duration, Duration.zero);

      await tester.pumpWidget(reduced(DateTime(2026, 12, 8)));
      await tester.pump();
      expect(find.text('LUNES 7'), findsNothing);
      expect(find.text('MARTES 8'), findsOneWidget);
    });
  });

  group('PlanRoutineCard', () {
    testWidgets('los círculos de día se animan (180 ms), hacen pop al activarse y avisan al tocar', (tester) async {
      final toggled = <String>[];
      Widget card(List<String> days) => host(PlanRoutineCard(
            workout: routine(days: days),
            onStart: () {},
            onEdit: () {},
            onDelete: () {},
            onToggleDay: toggled.add,
          ));

      await tester.pumpWidget(card(const []));

      // El círculo del día es un AnimatedContainer de 180 ms con easeOutCubic
      final circle = tester.widget<AnimatedContainer>(find.descendant(of: find.byKey(const Key('Pierna-MONDAY')), matching: find.byType(AnimatedContainer)).first);
      expect(circle.duration, const Duration(milliseconds: 180));
      expect(circle.curve, Curves.easeOutCubic);
      // La tecla con nombre de la rutina lleva el tap; el feedback táctil va dentro
      expect(find.byKey(const Key('Pierna-MONDAY')), findsOneWidget);
      expect(tester.widget<GestureDetector>(find.byKey(const Key('Pierna-MONDAY'))), isNotNull);
      expect(find.descendant(of: find.byKey(const Key('Pierna-MONDAY')), matching: find.byType(TactilePress)), findsOneWidget);

      // Al tocar, avisa con el día (mecánica anterior intacta)
      await tester.tap(find.byKey(const Key('Pierna-MONDAY')));
      await tester.pumpAndSettle();
      expect(toggled, ['MONDAY']);

      // Al pasar a asignado, el círculo hace un pop sutil (escala > 1) y luego se asienta
      await tester.pumpWidget(card(const ['MONDAY']));
      await tester.pump(const Duration(milliseconds: 80));
      expect(maxScaleOf(tester), greaterThan(1.05));
      await tester.pumpAndSettle();
      expect(maxScaleOf(tester), 1.0);
      expect(tester.takeException(), isNull);
    });

    testWidgets('con las animaciones reducidas no hay pop y el contenedor va directo', (tester) async {
      final toggled = <String>[];
      await tester.pumpWidget(MaterialApp(
        theme: AppTheme.dark(),
        home: Scaffold(
          body: Builder(builder: (context) => SingleChildScrollView(
                child: MediaQuery(
                  data: MediaQuery.of(context).copyWith(disableAnimations: true),
                  child: PlanRoutineCard(
                    workout: routine(),
                    onStart: () {},
                    onEdit: () {},
                    onDelete: () {},
                    onToggleDay: toggled.add,
                  ),
                ),
              )),
        ),
      ));

      final circle = tester.widget<AnimatedContainer>(find.descendant(of: find.byKey(const Key('Pierna-MONDAY')), matching: find.byType(AnimatedContainer)).first);
      expect(circle.duration, Duration.zero);

      await tester.pumpWidget(MaterialApp(
        theme: AppTheme.dark(),
        home: Scaffold(
          body: Builder(builder: (context) => SingleChildScrollView(
                child: MediaQuery(
                  data: MediaQuery.of(context).copyWith(disableAnimations: true),
                  child: PlanRoutineCard(
                    workout: routine(days: const ['MONDAY']),
                    onStart: () {},
                    onEdit: () {},
                    onDelete: () {},
                    onToggleDay: toggled.add,
                  ),
                ),
              )),
        ),
      ));
      await tester.pump(const Duration(milliseconds: 80));
      expect(maxScaleOf(tester), 1.0); // sin pop
      expect(tester.takeException(), isNull);
    });
  });
}