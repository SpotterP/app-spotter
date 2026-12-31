import 'dart:io';

import 'package:app_spotter/models/body_muscles.dart';
import 'package:app_spotter/models/period_muscles.dart';
import 'package:app_spotter/services/http_client.dart';
import 'package:app_spotter/widgets/body_figure.dart';
import 'package:app_spotter/widgets/period_muscles_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

// La tarjeta de músculos del Progreso: selector Semana / Mes, figura, leyenda, aviso de periodo vacío,
// detalle al tocar un músculo y datos guardados sin conexión. La API se sustituye por una función.
void main() {
  // Miércoles 2 de diciembre de 2026
  final today = DateTime(2026, 12, 2, 20);

  // Lo que manda la API para un periodo, a partir de los grupos que se pidan
  PeriodMuscles answer(PeriodRange range, List<Map<String, dynamic>> groups) => PeriodMuscles.fromJson({
        'from': range.from.toUtc().toIso8601String(),
        'to': range.to.toUtc().toIso8601String(),
        'totalSessions': groups.isEmpty ? 0 : 2,
        'groups': groups,
      });

  Map<String, dynamic> group(String category, int sets, {List<Map<String, dynamic>> exercises = const []}) => {
        'category': category,
        'sets': sets,
        'volume': 4200,
        'lastDate': '2026-12-01T17:30:00.000Z',
        'exercises': exercises,
      };

  // El dibujo de la figura (hay otros CustomPaint en pantalla, como el del indicador de carga)
  final figure = find.byWidgetPredicate((w) => w is CustomPaint && w.painter.runtimeType.toString() == '_BodyPainter');

  Future<void> pump(WidgetTester tester, Future<PeriodMuscles> Function(PeriodRange) loader, {DateTime? now, Object? key, Size size = const Size(800, 2400)}) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    // Los SVG se leen del disco de verdad, fuera del reloj falso del test, y quedan guardados
    await tester.runAsync(() => Future.wait([BodyAssets.load(BodyView.front), BodyAssets.load(BodyView.back)]));

    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: SingleChildScrollView(
          child: PeriodMusclesCard(refreshKey: key ?? 'a', loader: loader, now: () => now ?? today),
        ),
      ),
    ));
    await tester.pumpAndSettle();
  }

  testWidgets('la semana con pierna y pecho: la leyenda los nombra una sola vez, con sus series', (tester) async {
    await pump(tester, (range) async => answer(range, [group('LEGS', 7), group('CHEST', 3)]));

    expect(find.text('Piernas'), findsOneWidget);
    expect(find.text('7 series'), findsOneWidget);
    expect(find.text('Pecho'), findsOneWidget);
    expect(find.text('3 series'), findsOneWidget);
    expect(find.text('No has entrenado esta semana.'), findsNothing);
    // La figura se ha dibujado
    expect(find.byType(BodyFigure), findsOneWidget);
  });

  testWidgets('un grupo con una serie se lee en singular', (tester) async {
    await pump(tester, (range) async => answer(range, [group('CORE', 1)]));

    expect(find.text('1 serie'), findsOneWidget);
  });

  testWidgets('el cambio a Mes pide el mes natural y vuelta a Semana pide la semana', (tester) async {
    final asked = <PeriodRange>[];
    await pump(tester, (range) async {
      asked.add(range);
      return answer(range, [group('LEGS', 7)]);
    });

    await tester.tap(find.textContaining('Ver todo'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ver solo esta semana'));
    await tester.pumpAndSettle();

    expect(asked.map((r) => r.from), [DateTime(2026, 11, 30), DateTime(2026, 12, 1), DateTime(2026, 11, 30)]);
    expect(asked.map((r) => r.to), [DateTime(2026, 12, 7), DateTime(2027, 1, 1), DateTime(2026, 12, 7)]);
  });

  testWidgets('el domingo a las 23:50 sigue pidiendo la semana que acaba', (tester) async {
    final asked = <PeriodRange>[];
    await pump(tester, (range) async {
      asked.add(range);
      return answer(range, []);
    }, now: DateTime(2026, 12, 6, 23, 50));

    expect(asked.single.from, DateTime(2026, 11, 30));
    expect(asked.single.to, DateTime(2026, 12, 7));
  });

  testWidgets('un periodo sin entrenamientos: mensaje y sin lista de grupos', (tester) async {
    await pump(tester, (range) async => answer(range, []));
    await tester.tap(find.textContaining('Ver todo'));
    await tester.pumpAndSettle();

    expect(find.text('No has entrenado este mes.'), findsOneWidget);
    expect(find.text('Piernas'), findsNothing);
  });

  testWidgets('el cardio sale en la lista y no tiene músculo en la figura', (tester) async {
    await pump(tester, (range) async => answer(range, [group('CARDIO', 2)]));

    expect(find.text('Cardio'), findsOneWidget);
    expect(find.text('2 series'), findsOneWidget);
  });

  testWidgets('sin conexión, lo ya cargado se sigue viendo al cambiar de periodo y volver', (tester) async {
    var offline = false;
    await pump(tester, (range) async {
      if (offline) throw ApiException('No se puede conectar con la API', 0);
      return answer(range, [group('LEGS', 7)]);
    });

    // Se cargan los dos periodos con conexión
    await tester.tap(find.textContaining('Ver todo'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ver solo esta semana'));
    await tester.pumpAndSettle();

    // Se cae la conexión y se vuelve a cambiar
    offline = true;
    await tester.tap(find.textContaining('Ver todo'));
    await tester.pumpAndSettle();

    expect(find.text('Piernas'), findsOneWidget);
    expect(find.text('Sin conexión: se ven los últimos datos cargados.'), findsOneWidget);
    expect(find.text('Reintentar'), findsNothing);
  });

  testWidgets('sin conexión y sin nada guardado de ese periodo: error y botón para reintentar', (tester) async {
    await pump(tester, (range) async => throw ApiException('No se puede conectar con la API', 0));

    expect(find.text('No se puede conectar con la API'), findsOneWidget);
    expect(find.text('Reintentar'), findsOneWidget);
  });

  testWidgets('al tocar un músculo se ve el detalle de su grupo', (tester) async {
    await pump(tester, (range) async => answer(range, [
          group('LEGS', 7, exercises: [
            {'_id': 'e1', 'name': 'Sentadilla', 'sets': 4},
            {'_id': 'e2', 'name': 'Prensa de piernas', 'sets': 3},
          ]),
        ]));

    // Un punto de los cuádriceps, de frente
    final shapes = parseBodyShapes(File('assets/body/body-front.svg').readAsStringSync());
    Offset? quads;
    for (var y = 200.0; y < 340 && quads == null; y++) {
      for (var x = 60.0; x < 100; x++) {
        if (shapes.muscleAt(Offset(x, y)) == 'QUADS') {
          quads = Offset(x, y);
          break;
        }
      }
    }

    final box = tester.getRect(figure.first);
    await tester.tapAt(box.topLeft + quads! * (box.width / bodyViewBox.width));
    await tester.pumpAndSettle();

    expect(find.text('Cuádriceps'), findsOneWidget);
    expect(find.text('Sentadilla'), findsOneWidget);
    expect(find.text('4 series'), findsOneWidget);
    expect(find.text('Prensa de piernas'), findsOneWidget);
    expect(find.text('4200 kg'), findsOneWidget);
    expect(find.text('1/12/2026'), findsOneWidget);
  });

  testWidgets('un músculo de un grupo sin entrenar dice que no se ha trabajado', (tester) async {
    await pump(tester, (range) async => answer(range, [group('LEGS', 7)]));

    final shapes = parseBodyShapes(File('assets/body/body-front.svg').readAsStringSync());
    Offset? chest;
    for (var y = 70.0; y < 130 && chest == null; y++) {
      for (var x = 60.0; x < 100; x++) {
        if (shapes.muscleAt(Offset(x, y)) == 'LOWER_CHEST') {
          chest = Offset(x, y);
          break;
        }
      }
    }

    final box = tester.getRect(figure.first);
    await tester.tapAt(box.topLeft + chest! * (box.width / bodyViewBox.width));
    await tester.pumpAndSettle();

    expect(find.text('Pecho'), findsOneWidget);
    expect(find.text('No has trabajado pecho esta semana.'), findsOneWidget);
  });

  testWidgets('el frente y la espalda se ven a la vez, uno al lado del otro y del mismo tamaño', (tester) async {
    await pump(tester, (range) async => answer(range, [group('LEGS', 7)]));

    expect(figure, findsNWidgets(2));
    expect(find.text('Frente'), findsOneWidget);
    expect(find.descendant(of: find.byType(BodyFigure), matching: find.text('Espalda')), findsOneWidget);

    final front = tester.getRect(figure.at(0));
    final back = tester.getRect(figure.at(1));
    expect(front.right, lessThanOrEqualTo(back.left));
    expect(front.top, back.top);
    expect(front.size, back.size);
  });

  testWidgets('en un móvil estrecho caben las dos figuras sin salirse de la tarjeta', (tester) async {
    await pump(tester, (range) async => answer(range, [group('LEGS', 7)]), size: const Size(360, 1600));

    expect(tester.takeException(), isNull);
    final back = tester.getRect(figure.at(1));
    expect(back.right, lessThanOrEqualTo(360));
    expect(tester.getRect(figure.at(0)).width, greaterThan(120));
  });

  testWidgets('al tocar un músculo de la espalda se ve el detalle de su grupo', (tester) async {
    await pump(tester, (range) async => answer(range, [group('BACK', 8)]));

    final shapes = parseBodyShapes(File('assets/body/body-back.svg').readAsStringSync());
    Offset? lats;
    for (var y = 80.0; y < 200 && lats == null; y++) {
      for (var x = 60.0; x < 100; x++) {
        if (shapes.muscleAt(Offset(x, y)) == 'LATS') {
          lats = Offset(x, y);
          break;
        }
      }
    }

    final box = tester.getRect(figure.at(1));
    await tester.tapAt(box.topLeft + lats! * (box.width / bodyViewBox.width));
    await tester.pumpAndSettle();

    expect(find.text('Espalda'), findsWidgets);
    expect(find.text('Dorsal ancho'), findsOneWidget);
    expect(find.text('8 series'), findsWidgets);
  });
}
