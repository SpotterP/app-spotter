import 'dart:ui' show ImageByteFormat, PointerDeviceKind;

import 'package:app_spotter/theme/app_colors.dart';
import 'package:app_spotter/theme/app_theme.dart';
import 'package:app_spotter/widgets/line_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

// La gráfica de líneas (T7): dibujo progresivo, línea base discontinua, scrub con el dedo o el ratón,
// cruz vertical, punto activo con halo, y el tooltip con valor, fecha, detalle y la variación (↑/↓).

const _canvasKey = ValueKey('line_chart_canvas');
const _tooltipKey = ValueKey('line_chart_tooltip');
const _deltaKey = ValueKey('line_chart_delta');

String _kg(num value) => '${value.toStringAsFixed(1)} kg';
String _day(DateTime date) => '${date.day}/${date.month}';

List<ChartPoint> _series(List<double> values) => [
      for (var i = 0; i < values.length; i++)
        ChartPoint(date: DateTime(2026, 1, 1 + i * 7), value: values[i], detail: '${i + 1} series'),
    ];

Future<void> _pump(
  WidgetTester tester, {
  required List<ChartPoint> points,
  bool dark = false,
  bool disableAnimations = false,
  double width = 320,
  bool settle = true,
  GlobalKey? boundaryKey,
}) async {
  final chart = SizedBox(
    width: width,
    child: LineChart(
      points: points,
      formatValue: _kg,
      formatDate: _day,
      semanticsLabel: 'Evolución de prueba',
    ),
  );

  await tester.pumpWidget(
    MaterialApp(
      theme: dark ? AppTheme.dark() : AppTheme.light(),
      home: MediaQuery(
        data: MediaQueryData(size: Size(width, 600), disableAnimations: disableAnimations),
        child: Scaffold(
          body: Align(
            alignment: Alignment.topLeft,
            child: boundaryKey == null ? chart : RepaintBoundary(key: boundaryKey, child: chart),
          ),
        ),
      ),
    ),
  );
  if (settle) await tester.pumpAndSettle();
}

// Los píxeles pintados de la gráfica: sirve para comprobar que la línea se traza de verdad
Future<List<int>> _pixels(WidgetTester tester, GlobalKey boundaryKey) async {
  final boundary = boundaryKey.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  final bytes = await tester.runAsync(() async {
    final image = await boundary.toImage();
    final data = await image.toByteData(format: ImageByteFormat.rawRgba);
    image.dispose();
    return data!.buffer.asUint8List().toList();
  });
  return bytes!;
}

Text _deltaText(WidgetTester tester) => tester.widget<Text>(find.byKey(_deltaKey));

void main() {
  testWidgets('sin puntos no dibuja nada y no falla', (tester) async {
    await _pump(tester, points: const []);

    expect(find.byKey(_canvasKey), findsNothing);
    expect(find.byKey(_tooltipKey), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('un solo punto se dibuja, mantiene la semántica y su tooltip no tiene variación', (tester) async {
    final handle = tester.ensureSemantics();
    await _pump(tester, points: _series([75]));

    expect(find.byKey(_canvasKey), findsOneWidget);
    expect(find.bySemanticsLabel('Evolución de prueba'), findsOneWidget);

    final chart = tester.getRect(find.byType(LineChart));
    await tester.tapAt(chart.center);
    await tester.pump();

    expect(find.byKey(_tooltipKey), findsOneWidget);
    expect(find.text('75.0 kg'), findsOneWidget);
    expect(find.text('1/1'), findsOneWidget);
    expect(find.text('1 series'), findsOneWidget);
    // Con un solo punto no hay contra qué comparar: no sale variación
    expect(find.byKey(_deltaKey), findsNothing);
    expect(tester.takeException(), isNull);
    handle.dispose();
  });

  testWidgets('varios puntos: al tocar muestra valor, fecha, detalle y la variación contra el primero', (tester) async {
    await _pump(tester, points: _series([60, 70, 65, 80]));

    expect(find.byKey(_tooltipKey), findsNothing);

    final chart = tester.getRect(find.byType(LineChart));
    // Último punto: 80 kg frente a 60 kg del primero
    await tester.tapAt(Offset(chart.right - 30, chart.center.dy));
    await tester.pump();

    expect(find.byKey(_tooltipKey), findsOneWidget);
    expect(find.text('80.0 kg'), findsWidgets);
    expect(find.text('22/1'), findsOneWidget);
    expect(find.text('4 series'), findsOneWidget);
    expect(_deltaText(tester).data, '↑ 20.0 kg');
    expect(tester.takeException(), isNull);
  });

  testWidgets('la variación baja en rojo cuando el punto está por debajo del primero', (tester) async {
    await _pump(tester, points: _series([80, 72, 65]));

    final chart = tester.getRect(find.byType(LineChart));
    await tester.tapAt(Offset(chart.right - 30, chart.center.dy));
    await tester.pump();

    expect(_deltaText(tester).data, '↓ 15.0 kg');
    expect(_deltaText(tester).style?.color, AppColors.lightDanger);
    expect(tester.takeException(), isNull);
  });

  testWidgets('el primero no lleva variación y tocar el mismo punto otra vez quita el tooltip', (tester) async {
    await _pump(tester, points: _series([60, 70, 65, 80]));

    final chart = tester.getRect(find.byType(LineChart));
    final first = Offset(chart.left + 60, chart.center.dy);

    await tester.tapAt(first);
    await tester.pump();
    expect(find.byKey(_tooltipKey), findsOneWidget);
    expect(find.text('60.0 kg'), findsWidgets);
    expect(find.text('1/1'), findsOneWidget);
    expect(find.byKey(_deltaKey), findsNothing);

    // Tocar el mismo punto otra vez quita el tooltip (comportamiento de siempre)
    await tester.tapAt(first);
    await tester.pump();
    expect(find.byKey(_tooltipKey), findsNothing);
    expect(find.text('1 series'), findsNothing);
  });

  testWidgets('arrastrar en horizontal mueve el tooltip de punto en punto y sigue tras soltar', (tester) async {
    await _pump(tester, points: _series([60, 70, 65, 80]));

    final chart = tester.getRect(find.byType(LineChart));
    final gesture = await tester.startGesture(Offset(chart.left + 60, chart.center.dy));
    // El dedo se apoya sin moverse: el punto bajo el dedo se ilumina en cuanto vence el tiempo de pulsación
    await tester.pump(const Duration(milliseconds: 150));
    expect(find.text('60.0 kg'), findsWidgets);

    await gesture.moveTo(Offset(chart.right - 30, chart.center.dy));
    await tester.pump();
    expect(find.text('80.0 kg'), findsWidgets);
    expect(_deltaText(tester).data, '↑ 20.0 kg');

    await gesture.up();
    await tester.pump();
    // Tras soltar, el punto elegido sigue a la vista
    expect(find.byKey(_tooltipKey), findsOneWidget);
    expect(find.text('80.0 kg'), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('con el ratón encima (web/escritorio) el tooltip sigue al puntero', (tester) async {
    await _pump(tester, points: _series([60, 70, 65, 80]));

    final chart = tester.getRect(find.byType(LineChart));
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: Offset.zero);
    addTearDown(mouse.removePointer);

    await mouse.moveTo(Offset(chart.right - 30, chart.center.dy));
    await tester.pump();
    expect(find.byKey(_tooltipKey), findsOneWidget);
    expect(find.text('80.0 kg'), findsWidgets);

    await mouse.moveTo(Offset(chart.left + 60, chart.center.dy));
    await tester.pump();
    expect(find.text('60.0 kg'), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('el tooltip se queda dentro de la gráfica aunque se toque el borde', (tester) async {
    await _pump(tester, points: _series([60, 70, 65, 80]), width: 240);

    final chart = tester.getRect(find.byType(LineChart));
    await tester.tapAt(Offset(chart.right - 2, chart.top + 4));
    await tester.pump();

    final tip = tester.getRect(find.byKey(_tooltipKey));
    expect(tip.left, greaterThanOrEqualTo(chart.left - 0.01));
    expect(tip.right, lessThanOrEqualTo(chart.right + 0.01));
    expect(tip.top, greaterThanOrEqualTo(chart.top - 0.01));
    expect(tip.bottom, lessThanOrEqualTo(chart.bottom + 0.01));
    expect(tester.takeException(), isNull);
  });

  testWidgets('la línea se dibuja progresivamente al montar', (tester) async {
    final key = GlobalKey();
    await _pump(tester, points: _series([60, 70, 65, 80]), settle: false, boundaryKey: key);

    // En el primer fotograma la línea todavía no se ha trazado
    final start = await _pixels(tester, key);

    // A mitad de animación hay más línea dibujada que al principio
    await tester.pump(const Duration(milliseconds: 200));
    final midway = await _pixels(tester, key);
    expect(midway, isNot(equals(start)));

    await tester.pumpAndSettle();
    final done = await _pixels(tester, key);
    expect(done, isNot(equals(midway)));

    // Cuando termina ya no se pinta más
    await tester.pump(const Duration(milliseconds: 300));
    expect(await _pixels(tester, key), equals(done));
  });

  testWidgets('con disableAnimations la línea se pinta entera en el primer fotograma', (tester) async {
    final points = _series([60, 70, 65, 80]);

    // Referencia: cómo se ve la gráfica cuando la animación ha terminado
    final animatedKey = GlobalKey();
    await _pump(tester, points: points, boundaryKey: animatedKey);
    final finished = await _pixels(tester, animatedKey);

    // Sin animaciones: ya está entera en el primer fotograma, sin esperar a nada
    final reducedKey = GlobalKey();
    await _pump(tester, points: points, disableAnimations: true, settle: false, boundaryKey: reducedKey);
    expect(await _pixels(tester, reducedKey), equals(finished));

    await tester.pump(const Duration(milliseconds: 300));
    expect(await _pixels(tester, reducedKey), equals(finished));
  });

  testWidgets('cambiar los puntos vuelve a animar el trazado, pero reconstruir con los mismos no', (tester) async {
    final key = GlobalKey();
    await _pump(tester, points: _series([60, 70]), boundaryKey: key);

    // Mismos datos en una lista nueva: la línea ya está entera y no se vuelve a trazar
    await _pump(tester, points: _series([60, 70]), settle: false, boundaryKey: key);
    final rebuilt = await _pixels(tester, key);
    await tester.pump(const Duration(milliseconds: 200));
    expect(await _pixels(tester, key), equals(rebuilt));

    // Datos distintos: se traza otra vez de izquierda a derecha
    await _pump(tester, points: _series([50, 80, 90]), settle: false, boundaryKey: key);
    final start = await _pixels(tester, key);
    await tester.pump(const Duration(milliseconds: 200));
    expect(await _pixels(tester, key), isNot(equals(start)));

    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('valores todos iguales y ancho estrecho no rompen el dibujo ni el tooltip', (tester) async {
    await _pump(tester, points: _series([50, 50, 50]), width: 140);

    final chart = tester.getRect(find.byType(LineChart));
    await tester.tapAt(Offset(chart.right - 10, chart.center.dy));
    await tester.pump();

    expect(find.byKey(_tooltipKey), findsOneWidget);
    expect(find.text('50.0 kg'), findsWidgets);
    // Sin diferencia contra el primero no hay insignia de variación
    expect(find.byKey(_deltaKey), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('tema oscuro: la insignia de subida usa el verde de éxito oscuro y todo se lee', (tester) async {
    await _pump(tester, points: _series([60, 70, 65, 80]), dark: true);

    final chart = tester.getRect(find.byType(LineChart));
    await tester.tapAt(Offset(chart.right - 30, chart.center.dy));
    await tester.pump();

    expect(find.byKey(_tooltipKey), findsOneWidget);
    expect(find.text('80.0 kg'), findsWidgets);
    expect(_deltaText(tester).data, '↑ 20.0 kg');
    expect(_deltaText(tester).style?.color, AppColors.darkSuccess);
    expect(tester.takeException(), isNull);
  });

  testWidgets('tema claro: la insignia de subida usa el verde de éxito claro', (tester) async {
    await _pump(tester, points: _series([60, 70, 65, 80]), dark: false);

    final chart = tester.getRect(find.byType(LineChart));
    await tester.tapAt(Offset(chart.right - 30, chart.center.dy));
    await tester.pump();

    expect(_deltaText(tester).style?.color, AppColors.lightSuccess);
    expect(tester.takeException(), isNull);
  });
}
