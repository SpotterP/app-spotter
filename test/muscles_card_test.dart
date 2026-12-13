// Este archivo usa widgets de material.dart, que Flutter 3.50 marca como obsoleto (el mismo aviso que
// tiene el resto de la app). Se silencia aquí para que este test no sume incidencias nuevas.
// ignore_for_file: deprecated_member_use

import 'dart:io';

import 'package:app_spotter/models/body_muscles.dart';
import 'package:app_spotter/models/period_muscles.dart';
import 'package:app_spotter/widgets/body_figure.dart';
import 'package:app_spotter/widgets/muscles_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

// La tarjeta de Músculos del Progreso: el selector "Trabajados" / "Recuperación" en el mismo sitio, una sola figura
// a la vez, sin volver a pedir nada al cambiar y sin perder lo elegido. La API se sustituye por una función.
void main() {
  // Jueves 3 de diciembre de 2026 a las 18:00
  final now = DateTime(2026, 12, 3, 18);

  // Pierna, 7 series hace 10 h: en Trabajados sale con sus series y en Recuperación en rojo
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
  final legendRecovery = find.text('Cargado: hoy descansa');

  // La tarjeta dentro de una lista, como en el Progreso, con mucho sitio debajo para poder bajar
  Future<void> pump(WidgetTester tester, {Object key = 'a', Size size = const Size(800, 2400)}) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.runAsync(() => Future.wait([BodyAssets.load(BodyView.front), BodyAssets.load(BodyView.back)]));

    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: ListView(
          children: [
            MusclesCard(refreshKey: key, loader: loader, now: () => now),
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

  Set<MusclePeriod> period(WidgetTester tester) =>
      tester.widget<SegmentedButton<MusclePeriod>>(find.byType(SegmentedButton<MusclePeriod>)).selected;

  setUp(() => asked = []);

  testWidgets('por defecto se ven los músculos trabajados, con Semana / Mes', (tester) async {
    await pump(tester);

    expect(find.text('Trabajados'), findsOneWidget);
    expect(find.text('Recuperación'), findsOneWidget);
    expect(find.text('Semana'), findsOneWidget);
    expect(find.text('7 series'), findsOneWidget);
    expect(legendRecovery, findsNothing);
    // Una sola figura (frente y espalda), la de entrenado
    expect(figure, findsNWidgets(2));
    expect(tester.widget<BodyFigure>(find.byType(BodyFigure)).mode, BodyFigureMode.trained);
  });

  testWidgets('al elegir Recuperación se ve su figura, su leyenda y su lista, y no el selector Semana / Mes', (tester) async {
    await pump(tester);
    await choose(tester, 'Recuperación');

    expect(find.text('Semana'), findsNothing);
    expect(find.text('7 series'), findsNothing);
    expect(legendRecovery, findsOneWidget);
    expect(find.text('recuperado en 62 h'), findsOneWidget);
    expect(figure, findsNWidgets(2));
    expect(tester.widget<BodyFigure>(find.byType(BodyFigure)).mode, BodyFigureMode.recovery);

    await choose(tester, 'Trabajados');
    expect(find.text('Semana'), findsOneWidget);
    expect(legendRecovery, findsNothing);
  });

  testWidgets('cambiar de una a otra no vuelve a pedir nada a la API', (tester) async {
    await pump(tester);
    // Al abrir: la semana y los últimos 7 días
    expect(asked.length, 2);

    await choose(tester, 'Recuperación');
    await choose(tester, 'Trabajados');
    await choose(tester, 'Recuperación');
    expect(asked.length, 2);
  });

  testWidgets('el Mes elegido se conserva al ir a Recuperación y volver', (tester) async {
    await pump(tester);
    await choose(tester, 'Mes');
    expect(asked.length, 3);

    await choose(tester, 'Recuperación');
    await choose(tester, 'Trabajados');

    expect(period(tester), {MusclePeriod.month});
    expect(asked.length, 3);
  });

  testWidgets('al cambiar refreshKey se vuelven a pedir las dos', (tester) async {
    await pump(tester, key: 'a');
    await pump(tester, key: 'b');

    expect(asked.length, 4);
  });

  testWidgets('lo elegido se conserva al bajar por la lista y volver a subir', (tester) async {
    await pump(tester);
    await choose(tester, 'Recuperación');

    // Se baja hasta que la tarjeta sale de la pantalla y se vuelve arriba
    await tester.drag(find.byType(ListView), const Offset(0, -5000));
    await tester.pumpAndSettle();
    await tester.drag(find.byType(ListView), const Offset(0, 5000));
    await tester.pumpAndSettle();

    expect(legendRecovery, findsOneWidget);
    expect(asked.length, 2);
  });

  testWidgets('en Recuperación, al tocar el cuádriceps se ve el detalle de recuperación', (tester) async {
    await pump(tester);
    await choose(tester, 'Recuperación');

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

  for (final width in [360.0, 390.0]) {
    testWidgets('en un móvil de ${width.toInt()} px no se sale nada en ninguno de los dos modos', (tester) async {
      await pump(tester, size: Size(width, 2400));
      expect(tester.takeException(), isNull);
      expect(tester.getRect(figure.at(1)).right, lessThanOrEqualTo(width));

      await choose(tester, 'Recuperación');
      expect(tester.takeException(), isNull);
      expect(tester.getRect(figure.at(1)).right, lessThanOrEqualTo(width));
    });
  }
}
