// ignore_for_file: deprecated_member_use

import 'package:app_spotter/models/user.dart';
import 'package:app_spotter/models/workout.dart';
import 'package:app_spotter/providers/auth_provider.dart';
import 'package:app_spotter/widgets/body_figure.dart';
import 'package:app_spotter/widgets/exercise_media.dart';
import 'package:app_spotter/widgets/plan/routine_grid.dart';
import 'package:app_spotter/widgets/plan/routine_overview.dart';
import 'package:app_spotter/widgets/readiness_card.dart';
import 'package:app_spotter/widgets/trained_month.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> pumpNarrow(WidgetTester tester, Widget child, {double width = 320, double scale = 1.5}) async {
  tester.view.physicalSize = Size(width, 2400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  tester.platformDispatcher.textScaleFactorTestValue = scale;
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  await tester.pumpWidget(MaterialApp(home: Scaffold(body: SingleChildScrollView(child: child))));
  await tester.pumpAndSettle();
}

Workout pierna() => Workout(
      id: 'w1',
      name: 'Pierna y glúteo',
      days: ['MONDAY'],
      exercises: [
        WorkoutExercise(exercise: Exercise(id: 'e1', name: 'Sentadilla', category: 'LEGS', muscle: 'Isquiotibiales'), sets: 4, reps: 10),
      ],
    );

Widget readiness() {
  SharedPreferences.setMockInitialValues({});
  final auth = AuthProvider(httpRequest: (path, {method = 'GET', body, token}) async => {
        'readiness': {
          'date': '2026-12-29',
          'level': 'YELLOW',
          'enoughData': true,
          'recommendation': 'MAINTAIN',
          'summary': 'Día normal.',
          'signals': [
            {'key': 'mood', 'value': 4, 'unit': '/5', 'effect': 'FAVOR', 'reason': 'Te sientes bien'},
          ],
          'missing': ['sleep'],
          'note': '',
        },
      });
  auth.user = User.fromJson({'_id': 'u1', 'name': 'Marta', 'email': 'marta@example.com'});

  return ChangeNotifierProvider<AuthProvider>.value(value: auth, child: ReadinessCard(canAdjust: false, onApply: (_) {}));
}

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    final loader = FontLoader('Hanken Grotesk')..addFont(rootBundle.load('assets/fonts/HankenGrotesk-Regular.ttf'));
    await loader.load();
  });

  group('BodyFigure', () {
    testWidgets('resume la recuperación por estados', (tester) async {
      final semantics = tester.ensureSemantics();
      await pumpNarrow(tester, const BodyFigure(levels: {'QUADS': 1, 'ABS': 2, 'BICEPS': 3}, mode: BodyFigureMode.recovery));

      expect(
        find.bySemanticsLabel('Figura del cuerpo de frente. Cargados: Cuádriceps. Casi recuperados: Abdominales. Recuperados: Bíceps.'),
        findsOneWidget,
      );
      expect(find.bySemanticsLabel(RegExp('^Figura del cuerpo de espalda')), findsOneWidget);
      semantics.dispose();
    });

    testWidgets('en modo entrenado resume lo marcado y sin datos lo dice', (tester) async {
      final semantics = tester.ensureSemantics();
      await pumpNarrow(tester, const BodyFigure(levels: {'ABS': 3}));

      expect(find.bySemanticsLabel('Figura del cuerpo de frente. Músculos marcados: Abdominales.'), findsOneWidget);
      expect(find.bySemanticsLabel('Figura del cuerpo de espalda. Ningún músculo marcado.'), findsOneWidget);
      semantics.dispose();
    });

    testWidgets('cada músculo se puede activar desde el lector de pantalla', (tester) async {
      final semantics = tester.ensureSemantics();
      final tapped = <String>[];
      await pumpNarrow(tester, BodyFigure(levels: const {'ABS': 1}, mode: BodyFigureMode.recovery, onMuscleTap: tapped.add));

      final front = find.bySemanticsLabel(RegExp('^Figura del cuerpo de frente'));
      expect(tester.getSemantics(front).hint, 'Toca un músculo para ver sus detalles');
      tester.semantics.tap(find.semantics.byLabel('Abdominales, cargado'));
      expect(tapped, ['ABS']);
      semantics.dispose();
    });

    testWidgets('sin onMuscleTap no hay nodos de músculo ni pista', (tester) async {
      final semantics = tester.ensureSemantics();
      await pumpNarrow(tester, const BodyFigure(levels: {'ABS': 1}, mode: BodyFigureMode.recovery));

      expect(find.bySemanticsLabel('Abdominales, cargado'), findsNothing);
      expect(tester.getSemantics(find.bySemanticsLabel(RegExp('^Figura del cuerpo de frente'))).hint, isEmpty);
      semantics.dispose();
    });
  });

  group('ReadinessCard', () {
    testWidgets('los chips de ánimo son botones con estado, etiqueta y 48 dp', (tester) async {
      final semantics = tester.ensureSemantics();
      await pumpNarrow(tester, readiness());

      for (var mood = 1; mood <= 5; mood++) {
        expect(
          tester.getSemantics(find.bySemanticsLabel('Ánimo $mood de 5')),
          containsSemantics(isButton: true, isSelected: mood == 4, hasTapAction: true),
        );
        expect(tester.getSize(find.byKey(ValueKey('mood-$mood'))).height, greaterThanOrEqualTo(48));
      }
      expect(tester.takeException(), isNull);
      semantics.dispose();
    });

    testWidgets('los chips miden 48 dp también en escritorio', (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.windows;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);
      await pumpNarrow(tester, readiness(), scale: 1);
      final size = tester.getSize(find.byKey(const ValueKey('mood-1')));
      debugDefaultTargetPlatformOverride = null;

      expect(size.height, greaterThanOrEqualTo(48));
    });
  });

  group('TrainedMonth', () {
    Widget calendar({ValueChanged<DateTime>? onSelect}) => TrainedMonth(
          month: DateTime(2026, 12),
          trainedDays: const {'2026-12-01'},
          workouts: [pierna()],
          today: DateTime(2026, 12, 29),
          weeklyStreak: 12,
          onSelect: onSelect,
          onPrevious: () {},
          onNext: () {},
        );

    for (final scale in [1.5, 2.0]) {
      testWidgets('no desborda con el texto a ${scale}x en 320 dp', (tester) async {
        await pumpNarrow(tester, calendar(), scale: scale);
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('cada día es un botón que el lector de pantalla puede activar', (tester) async {
      final semantics = tester.ensureSemantics();
      final selected = <DateTime>[];
      await pumpNarrow(tester, calendar(onSelect: selected.add), width: 390, scale: 1);

      final day = find.bySemanticsLabel('Día 1, entrenado');
      expect(tester.getSemantics(day), containsSemantics(isButton: true, hasTapAction: true));
      tester.semantics.tap(find.semantics.byLabel('Día 1, entrenado'));
      expect(selected, [DateTime(2026, 12, 1)]);
      semantics.dispose();
    });

    testWidgets('sin onSelect los días no se anuncian como botones', (tester) async {
      final semantics = tester.ensureSemantics();
      await pumpNarrow(tester, calendar(), width: 390, scale: 1);

      expect(tester.getSemantics(find.bySemanticsLabel('Día 1, entrenado')), containsSemantics(isButton: false, hasTapAction: false));
      semantics.dispose();
    });
  });

  group('Rutina y rejilla de rutinas', () {
    testWidgets('los días se anuncian completos, con selección, y se pueden activar', (tester) async {
      final semantics = tester.ensureSemantics();
      final toggled = <String>[];
      await pumpNarrow(tester, RoutineDaysPicker(days: pierna().days, onToggle: toggled.add), width: 360, scale: 1);

      Finder day(String key) => find.byKey(Key('day-$key'));
      expect(tester.getSemantics(day('MONDAY')), containsSemantics(isButton: true, isSelected: true, hasTapAction: true));
      expect(tester.getSemantics(day('TUESDAY')), containsSemantics(isButton: true, isSelected: false, hasTapAction: true));
      tester.semantics.tap(find.semantics.byLabel(RegExp(r'^Martes \d+$')));
      expect(toggled, ['TUESDAY']);
      semantics.dispose();
    });

    testWidgets('cada día tiene al menos 44x48 dp en 360 dp con margen de pantalla', (tester) async {
      await pumpNarrow(tester, Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: RoutineDaysPicker(days: const [], onToggle: (_) {})), width: 360, scale: 1);

      final size = tester.getSize(find.byKey(const Key('day-TUESDAY')));
      expect(size.width, greaterThanOrEqualTo(44));
      expect(size.height, greaterThanOrEqualTo(48));
    });

    testWidgets('no desborda con el texto a 1.5x en 320 dp', (tester) async {
      await pumpNarrow(tester, Column(children: [
        RoutineSummary(workout: pierna()),
        RoutineDaysPicker(days: pierna().days, onToggle: (_) {}),
        RoutineGrid(workouts: [pierna()], onOpen: (_) {}, onNew: () {}),
      ]));
      expect(tester.takeException(), isNull);
    });
  });

  group('ExerciseMedia', () {
    testWidgets('el hueco, la carga y la miniatura tienen etiqueta', (tester) async {
      final semantics = tester.ensureSemantics();
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: Column(children: [
            ExerciseMedia(exercise: Exercise(id: 'e1', name: 'Remo')),
            ExerciseThumbnail(exercise: Exercise(id: 'e2', name: 'Press')),
            ExerciseMedia(exercise: Exercise(id: 'e3', name: 'Dominada', mediaUrl: 'http://files/d.gif', mediaType: 'GIF')),
          ]),
        ),
      ));

      expect(find.bySemanticsLabel('Sin imagen de Remo'), findsOneWidget);
      expect(find.bySemanticsLabel('Sin imagen de Press'), findsOneWidget);
      expect(find.bySemanticsLabel('Cargando imagen de Dominada'), findsOneWidget);
      semantics.dispose();
    });
  });
}
