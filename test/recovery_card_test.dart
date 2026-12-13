// Este archivo usa widgets de material.dart, que Flutter 3.50 marca como obsoleto (el mismo aviso que
// tiene el resto de la app). Se silencia aquí para que este test no sume incidencias nuevas.
// ignore_for_file: deprecated_member_use

import 'dart:io';

import 'package:app_spotter/models/body_muscles.dart';
import 'package:app_spotter/models/period_muscles.dart';
import 'package:app_spotter/services/http_client.dart';
import 'package:app_spotter/theme/app_theme.dart';
import 'package:app_spotter/widgets/body_figure.dart';
import 'package:app_spotter/widgets/recovery_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

// La tarjeta de recuperación muscular del Progreso: figura en rojo, naranja, verde y gris según las horas
// desde el último entrenamiento de cada grupo, leyenda, lista, periodo vacío, sin conexión y detalle al tocar.
void main() {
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

  // Pierna hace 10 h (rojo), pecho hace 50 h (naranja) y brazo hace 60 h (verde)
  final mixed = [group('LEGS', 10), group('CHEST', 50), group('ARMS', 60)];

  final figure = find.byWidgetPredicate((w) => w is CustomPaint && w.painter.runtimeType.toString() == '_BodyPainter');

  Future<void> pump(WidgetTester tester, Future<PeriodMuscles> Function(PeriodRange) loader,
      {Object? key, Size size = const Size(800, 2400), ThemeData? theme}) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.runAsync(() => Future.wait([BodyAssets.load(BodyView.front), BodyAssets.load(BodyView.back)]));

    await tester.pumpWidget(MaterialApp(
      theme: theme,
      home: Scaffold(
        body: SingleChildScrollView(child: RecoveryCard(refreshKey: key ?? 'a', loader: loader, now: () => now)),
      ),
    ));
    await tester.pumpAndSettle();
  }

  // Un punto del dibujo (coordenadas del SVG) que pertenece a un músculo
  Offset pointOf(String svg, String muscle) {
    final shapes = parseBodyShapes(File('assets/body/$svg.svg').readAsStringSync());
    for (var y = 60.0; y < 400; y++) {
      for (var x = 40.0; x < 100; x++) {
        if (shapes.muscleAt(Offset(x, y)) == muscle) return Offset(x, y);
      }
    }
    throw StateError('No encuentro $muscle');
  }

  BodyFigure body(WidgetTester tester) => tester.widget<BodyFigure>(find.byType(BodyFigure));

  testWidgets('pide los últimos 7 días, hasta un minuto después de ahora', (tester) async {
    final asked = <PeriodRange>[];
    await pump(tester, (range) async {
      asked.add(range);
      return answer(range, mixed);
    });

    expect(asked.single.from, DateTime(2026, 11, 26, 18));
    expect(asked.single.to, DateTime(2026, 12, 3, 18, 1));
  });

  testWidgets('rojo, naranja, verde y gris a la vez, en modo recuperación', (tester) async {
    await pump(tester, (range) async => answer(range, mixed));

    final figureWidget = body(tester);
    expect(figureWidget.mode, BodyFigureMode.recovery);
    expect(figureWidget.levels['QUADS'], 1);
    expect(figureWidget.levels['UPPER_CHEST'], 2);
    expect(figureWidget.levels['BICEPS'], 3);
    expect(figureWidget.levels['LATS'], 0);
    expect(figureWidget.levels['ABS'], 0);
  });

  testWidgets('la lista dice cuándo estará recuperado cada grupo, con texto además del color', (tester) async {
    await pump(tester, (range) async => answer(range, mixed));

    expect(find.text('Pierna'), findsOneWidget);
    expect(find.text('recuperado en 62 h'), findsOneWidget);
    expect(find.text('Pecho'), findsOneWidget);
    expect(find.text('recuperado en 22 h'), findsOneWidget);
    expect(find.text('Brazo'), findsOneWidget);
    expect(find.text('recuperado'), findsOneWidget);
    // Espalda, hombro y core no se han entrenado
    expect(find.text('sin entrenar esta semana'), findsNWidgets(3));
    // El cardio no sale
    expect(find.text('Cardio'), findsNothing);
  });

  testWidgets('la leyenda tiene los cuatro estados', (tester) async {
    await pump(tester, (range) async => answer(range, mixed));

    expect(find.text('Cargado: hoy descansa'), findsOneWidget);
    expect(find.text('Casi recuperado: ve suave'), findsOneWidget);
    expect(find.text('Recuperado: toca entrenarlo'), findsOneWidget);
    expect(find.text('Sin entrenar esta semana'), findsOneWidget);
  });

  testWidgets('sin nada entrenado en 7 días: figura gris y mensaje, sin lista', (tester) async {
    await pump(tester, (range) async => answer(range, []));

    expect(find.text('No has entrenado en los últimos 7 días.'), findsOneWidget);
    expect(body(tester).levels.values.every((level) => level == 0), isTrue);
    expect(find.text('Pierna'), findsNothing);
  });

  testWidgets('sin conexión y sin nada cargado: error y botón para reintentar', (tester) async {
    await pump(tester, (range) async => throw ApiException('No se puede conectar con la API', 0));

    expect(find.text('No se puede conectar con la API'), findsOneWidget);
    expect(find.text('Reintentar'), findsOneWidget);
    expect(body(tester).levels.values.every((level) => level == 0), isTrue);
  });

  testWidgets('si se cae la conexión al recargar, se siguen viendo los datos cargados', (tester) async {
    var offline = false;
    Future<PeriodMuscles> loader(PeriodRange range) async {
      if (offline) throw ApiException('No se puede conectar con la API', 0);
      return answer(range, mixed);
    }

    await pump(tester, loader, key: 'a');
    offline = true;
    // Una recarga del progreso (otro refreshKey) vuelve a pedir y falla
    await pump(tester, loader, key: 'b');

    expect(find.text('Sin conexión: se ven los últimos datos cargados.'), findsOneWidget);
    expect(find.text('recuperado en 62 h'), findsOneWidget);
    expect(find.text('Reintentar'), findsNothing);
  });

  testWidgets('se vuelve a pedir sola al cambiar refreshKey', (tester) async {
    var calls = 0;
    Future<PeriodMuscles> loader(PeriodRange range) async {
      calls++;
      return answer(range, calls == 1 ? [] : mixed);
    }

    await pump(tester, loader, key: 'a');
    expect(find.text('No has entrenado en los últimos 7 días.'), findsOneWidget);

    await pump(tester, loader, key: 'b');
    expect(calls, 2);
    expect(find.text('recuperado en 62 h'), findsOneWidget);
  });

  testWidgets('al tocar el cuádriceps se ve su grupo, la última vez y cuándo estará recuperado', (tester) async {
    await pump(tester, (range) async => answer(range, mixed));

    final box = tester.getRect(figure.first);
    await tester.tapAt(box.topLeft + pointOf('body-front', 'QUADS') * (box.width / bodyViewBox.width));
    await tester.pumpAndSettle();

    expect(find.text('Cuádriceps'), findsOneWidget);
    expect(find.text('Cargado: hoy descansa'), findsNWidgets(2));
    expect(find.text('Último entrenamiento: 3/12/2026 (hace 10 h)'), findsOneWidget);
    expect(find.text('Estará recuperado en 62 h.'), findsOneWidget);
  });

  testWidgets('al tocar un músculo de la espalda sin entrenar se dice que no hay datos', (tester) async {
    await pump(tester, (range) async => answer(range, mixed));

    final box = tester.getRect(figure.at(1));
    await tester.tapAt(box.topLeft + pointOf('body-back', 'LATS') * (box.width / bodyViewBox.width));
    await tester.pumpAndSettle();

    expect(find.text('Dorsal ancho'), findsOneWidget);
    expect(find.text('No has entrenado espalda en los últimos 7 días.'), findsOneWidget);
  });

  testWidgets('frente y espalda lado a lado, y en un móvil de 360 px no se sale nada', (tester) async {
    await pump(tester, (range) async => answer(range, mixed), size: const Size(360, 2000));

    expect(tester.takeException(), isNull);
    expect(figure, findsNWidgets(2));
    final front = tester.getRect(figure.at(0));
    final back = tester.getRect(figure.at(1));
    expect(front.right, lessThanOrEqualTo(back.left));
    expect(front.top, back.top);
    expect(back.right, lessThanOrEqualTo(360));
  });

  testWidgets('en tema oscuro los tres colores de la recuperación son distintos entre sí y del gris', (tester) async {
    late BodyFigureColors colors;
    await pump(tester, (range) async => answer(range, mixed), theme: AppTheme.dark());
    colors = BodyFigureColors.of(tester.element(find.byType(BodyFigure)));

    final tones = [for (var level = 0; level <= 3; level++) colors.levelColor(level, BodyFigureMode.recovery)];
    expect(tones.toSet().length, 4);
    // El modo entrenado sigue con su amarillo
    expect(colors.levelColor(1), isNot(tones[1]));
  });
}
