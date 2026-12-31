import 'dart:io';

import 'package:app_spotter/models/body_muscles.dart';
import 'package:app_spotter/models/progress.dart';
import 'package:app_spotter/models/soreness.dart';
import 'package:app_spotter/models/workout.dart';
import 'package:app_spotter/models/period_muscles.dart';
import 'package:app_spotter/widgets/body_figure.dart';
import 'package:app_spotter/widgets/period_muscles_card.dart';
import 'package:app_spotter/widgets/progress/body_tab.dart';
import 'package:app_spotter/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

// Progreso > Cuerpo: Trabajado y Descanso en el mismo sitio, una sola figura a la vez, sin volver a pedir nada al
// cambiar y sin perder lo elegido. La API se sustituye por una función.
void main() {
  // Jueves 3 de diciembre de 2026 a las 18:00
  final now = DateTime(2026, 12, 3, 18);

  // Pierna, 7 series hace 10 h: en Trabajado sale con sus series y en Descanso en rojo
  PeriodMuscles answer(PeriodRange range) => PeriodMuscles.fromJson({
        'from': range.from.toUtc().toIso8601String(),
        'to': range.to.toUtc().toIso8601String(),
        'totalSessions': 1,
        'groups': [
          {
            'category': 'LEGS',
            'sets': 7,
            'volume': 3000,
            'lastDate': now.subtract(const Duration(hours: 10)).toUtc().toIso8601String(),
            'exercises': [],
          },
        ],
      });

  // Lo que se ha pedido a la API
  late List<PeriodRange> asked;
  Future<PeriodMuscles> loader(PeriodRange range) async {
    asked.add(range);
    return answer(range);
  }

  final figure = find.byWidgetPredicate((w) => w is CustomPaint && w.painter.runtimeType.toString() == '_BodyPainter');
  final legendRecovery = find.text('Cargado');
  final month = find.text('Ver todo diciembre');
  final backToWeek = find.text('Ver solo esta semana');

  // La pestaña dentro de una lista, como en el Progreso, con mucho sitio debajo para poder bajar
  Future<void> pump(WidgetTester tester,
      {Object key = 'a',
      Size size = const Size(800, 2400),
      double scale = 1,
      List<TrainingSession> sessions = const [],
      List<Workout> workouts = const []}) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.runAsync(() => Future.wait([BodyAssets.load(BodyView.front), BodyAssets.load(BodyView.back)]));

    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.dark(),
      builder: (context, child) => MediaQuery(data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(scale)), child: child!),
      home: Scaffold(
        body: ListView(
          children: [
            BodyTab(refreshKey: key, sessions: sessions, loader: loader, now: () => now, workouts: () async => workouts),
            const SizedBox(height: 6000),
          ],
        ),
      ),
    ));
    await tester.pumpAndSettle();
  }

  Future<void> choose(WidgetTester tester, String option) async {
    await tester.tap(find.text(option));
    await tester.pumpAndSettle();
  }

  setUp(() => asked = []);

  testWidgets('por defecto se ve lo trabajado en la semana, con el enlace para ver el mes', (tester) async {
    await pump(tester);

    for (final chip in ['Trabajado', 'Descanso', 'Nivel', 'Molestias']) {
      expect(find.text(chip), findsOneWidget);
    }
    expect(find.text('Faltan espalda, pecho, hombros, brazos y core'), findsOneWidget);
    expect(find.text('En lo que llevas de semana.'), findsOneWidget);
    expect(find.text('7 series'), findsOneWidget);
    expect(month, findsOneWidget);
    expect(legendRecovery, findsNothing);
    // Una sola figura (frente y espalda), la de entrenado
    expect(figure, findsNWidgets(2));
    expect(tester.widget<BodyFigure>(find.byType(BodyFigure)).mode, BodyFigureMode.trained);
  });

  testWidgets('en Descanso se ve su figura, su leyenda y lo que le falta a cada grupo', (tester) async {
    await pump(tester);
    await choose(tester, 'Descanso');

    expect(month, findsNothing);
    expect(find.text('7 series'), findsNothing);
    expect(find.text('Piernas, mejor otro día'), findsOneWidget);
    expect(legendRecovery, findsOneWidget);
    expect(find.text('Faltan 3 días'), findsOneWidget);
    expect(figure, findsNWidgets(2));
    expect(tester.widget<BodyFigure>(find.byType(BodyFigure)).mode, BodyFigureMode.recovery);

    await choose(tester, 'Trabajado');
    expect(month, findsOneWidget);
    expect(legendRecovery, findsNothing);
  });

  testWidgets('cambiar de una a otra no vuelve a pedir nada a la API', (tester) async {
    await pump(tester);
    // Al abrir: la semana y los últimos 7 días
    expect(asked.length, 2);

    await choose(tester, 'Descanso');
    await choose(tester, 'Trabajado');
    await choose(tester, 'Descanso');
    expect(asked.length, 2);
  });

  testWidgets('el mes elegido se conserva al ir a Descanso y volver', (tester) async {
    await pump(tester);
    await choose(tester, 'Ver todo diciembre');
    expect(asked.length, 3);

    await choose(tester, 'Descanso');
    await choose(tester, 'Trabajado');

    expect(backToWeek, findsOneWidget);
    expect(find.text('En lo que llevas de diciembre.'), findsOneWidget);
    expect(find.byType(PeriodMusclesCard), findsOneWidget);
    expect(asked.length, 3);
  });

  testWidgets('al cambiar refreshKey se vuelven a pedir las dos', (tester) async {
    await pump(tester, key: 'a');
    await pump(tester, key: 'b');

    expect(asked.length, 4);
  });

  testWidgets('lo elegido se conserva al bajar por la lista y volver a subir', (tester) async {
    await pump(tester);
    await choose(tester, 'Descanso');

    // Se baja hasta que la tarjeta sale de la pantalla y se vuelve arriba
    await tester.drag(find.byType(ListView), const Offset(0, -5000));
    await tester.pumpAndSettle();
    await tester.drag(find.byType(ListView), const Offset(0, 5000));
    await tester.pumpAndSettle();

    expect(legendRecovery, findsOneWidget);
    expect(asked.length, 2);
  });

  testWidgets('en Descanso, al tocar el cuádriceps se ve el detalle de recuperación', (tester) async {
    await pump(tester);
    await choose(tester, 'Descanso');

    final shapes = parseBodyShapes(File('assets/body/body-front.svg').readAsStringSync());
    Offset? point;
    for (var y = 200.0; y < 400 && point == null; y++) {
      for (var x = 40.0; x < 100; x++) {
        if (shapes.muscleAt(Offset(x, y)) == 'QUADS') {
          point = Offset(x, y);
          break;
        }
      }
    }
    final box = tester.getRect(figure.first);
    await tester.tapAt(box.topLeft + point! * (box.width / bodyViewBox.width));
    await tester.pumpAndSettle();

    expect(find.text('Cuádriceps'), findsOneWidget);
    expect(find.text('Estará recuperado en 62 h.'), findsOneWidget);
  });

  for (final width in [320.0, 360.0, 390.0]) {
    testWidgets('en un móvil de ${width.toInt()} px no se sale nada en Trabajado ni en Descanso', (tester) async {
      await pump(tester, size: Size(width, 2400));
      expect(tester.takeException(), isNull);
      expect(tester.getRect(figure.at(1)).right, lessThanOrEqualTo(width));

      await choose(tester, 'Descanso');
      expect(tester.takeException(), isNull);
      expect(tester.getRect(figure.at(1)).right, lessThanOrEqualTo(width));
    });
  }

  // Hoy es jueves: la rutina Pecho toca hoy y el pecho aún no se ha trabajado
  final todayRoutine = Workout(
    id: 'w1',
    name: 'Empuje',
    days: const ['THURSDAY'],
    exercises: [WorkoutExercise(exercise: Exercise(id: 'e1', name: 'Press banca', category: 'CHEST'), sets: 3, reps: 10)],
  );

  testWidgets('dice qué trabaja la rutina de hoy de lo que falta', (tester) async {
    await pump(tester, workouts: [todayRoutine]);

    expect(find.text('En lo que llevas de semana. La de hoy, Empuje, trabaja pecho.'), findsOneWidget);
  });

  testWidgets('si hoy ya se ha entrenado no habla de la rutina de hoy', (tester) async {
    await pump(tester, workouts: [todayRoutine], sessions: [TrainingSession(id: 's', workoutId: null, startedAt: now, exercises: [])]);

    expect(find.text('En lo que llevas de semana.'), findsOneWidget);
  });

  TrainingSession sore(int day, int level) => TrainingSession(
        id: 's$day',
        workoutId: null,
        startedAt: DateTime(2026, 12, day, 10),
        exercises: [],
        soreness: [Soreness(category: 'LEGS', level: level)],
      );

  testWidgets('sin molestias lo dice', (tester) async {
    await pump(tester);
    await choose(tester, 'Molestias');

    expect(find.text('Sin molestias'), findsOneWidget);
    expect(find.text('No has anotado molestias en el último mes.'), findsOneWidget);
  });

  testWidgets('las molestias salen con su nivel, sus veces y el aviso de los tres últimos entrenos', (tester) async {
    await pump(tester, sessions: [sore(3, 2), sore(2, 4), sore(1, 1)]);
    await choose(tester, 'Molestias');

    expect(find.text('Vigila piernas'), findsOneWidget);
    expect(find.text('Lo apuntaste al acabar el entreno, hoy.'), findsOneWidget);
    expect(find.text('4 de 5'), findsOneWidget);
    expect(find.text('En 3 entrenamientos'), findsOneWidget);
    expect(find.textContaining('te ha dolido en tus 3 últimos entrenamientos'), findsOneWidget);
  });

  testWidgets('Descanso y Molestias caben en 320 con la letra al 150 %', (tester) async {
    await pump(tester, size: const Size(320, 3000), scale: 1.5, sessions: [sore(3, 2), sore(2, 4), sore(1, 1)]);

    for (final view in ['Descanso', 'Molestias']) {
      await choose(tester, view);
      expect(tester.takeException(), isNull, reason: view);
    }
  });
}
