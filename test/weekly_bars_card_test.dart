import 'package:app_spotter/models/progress.dart';
import 'package:app_spotter/services/http_client.dart';
import 'package:app_spotter/widgets/weekly_bars_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

// La tarjeta del Perfil con las barras por semana: el total de esta semana, el cambio de dato y de periodo,
// la semana tocada, el mensaje sin entrenamientos y el reintento. La API se sustituye por una función.
void main() {
  // 20 semanas seguidas; la de en medio sin entrenar. La última (esta semana): 3 h, 1200 kg y 100 repeticiones
  final summary = ProgressSummary(
    streak: 0,
    records: [],
    weeks: [
      for (var i = 0; i < 20; i++)
        WeekVolume(
          weekStart: DateTime(2026, 8, 3).add(Duration(days: 7 * i)),
          volume: i == 10 ? 0 : (i == 19 ? 1200 : 800),
          durationMinutes: i == 10 ? 0 : (i == 19 ? 180 : 60),
          repetitions: i == 10 ? 0 : (i == 19 ? 100 : 50),
        ),
    ],
  );

  Future<void> pump(WidgetTester tester, Future<ProgressSummary> Function() loader) async {
    tester.view.physicalSize = const Size(800, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(MaterialApp(
      home: Scaffold(body: SingleChildScrollView(child: WeeklyBarsCard(loader: loader))),
    ));
    await tester.pumpAndSettle();
  }

  // La gráfica es un CustomPaint propio: se leen los valores que pinta el painter
  WeeklyBars3DPainter chartPainter(WidgetTester tester) => tester
      .widgetList<CustomPaint>(find.descendant(of: find.byType(WeeklyBars3DChart), matching: find.byType(CustomPaint)))
      .map((paint) => paint.painter)
      .whereType<WeeklyBars3DPainter>()
      .first;

  testWidgets('veo las horas de esta semana y una barra por semana de los últimos 3 meses', (tester) async {
    await pump(tester, () async => summary);

    expect(find.textContaining('3 h esta semana', findRichText: true), findsOneWidget);
    expect(find.textContaining('esta semana', findRichText: true), findsOneWidget);
    expect(chartPainter(tester).values.length, 13);
  });

  testWidgets('toco una barra y veo la fecha de esa semana y su valor exacto', (tester) async {
    await pump(tester, () async => summary);

    // Se toca la primera de las 13 barras (la semana 8 de las 20), cerca de la base de la gráfica
    final chart = tester.getRect(find.byType(WeeklyBars3DChart));
    await tester.tapAt(Offset(chart.left + chart.width / 26, chart.bottom - 4));
    await tester.pumpAndSettle();

    expect(find.textContaining('Semana del 21/9/2026: 1 h', findRichText: true), findsOneWidget);
  });

  testWidgets('cambio a volumen y repeticiones', (tester) async {
    await pump(tester, () async => summary);

    await tester.tap(find.text('Volumen'));
    await tester.pumpAndSettle();
    expect(find.textContaining('1200 kg', findRichText: true), findsWidgets);

    await tester.tap(find.text('Reps'));
    await tester.pumpAndSettle();
    expect(find.textContaining('100', findRichText: true), findsWidgets);
    expect(find.textContaining('repeticiones esta semana', findRichText: true), findsOneWidget);
  });

  testWidgets('cambio de periodo: todo enseña las 20 semanas', (tester) async {
    await pump(tester, () async => summary);

    await tester.tap(find.text('Todo'));
    await tester.pumpAndSettle();
    expect(chartPainter(tester).values.length, 20);
  });

  testWidgets('la semana sin entrenar sale sin barra, no se salta', (tester) async {
    await pump(tester, () async => summary);

    await tester.tap(find.text('Todo'));
    await tester.pumpAndSettle();
    final values = chartPainter(tester).values;
    expect(values.length, 20);
    expect(values[10], 0);
  });

  testWidgets('sin entrenamientos veo un mensaje en vez de la gráfica', (tester) async {
    await pump(tester, () async => ProgressSummary(streak: 0, records: [], weeks: []));

    expect(find.textContaining('Todavía no has entrenado'), findsOneWidget);
    expect(find.byType(WeeklyBars3DChart), findsNothing);
  });

  testWidgets('si falla la carga digo el error y puedo reintentar', (tester) async {
    var calls = 0;
    await pump(tester, () async {
      calls++;
      if (calls == 1) throw ApiException('Sin conexión', 0);
      return summary;
    });

    expect(find.text('Sin conexión'), findsOneWidget);
    await tester.tap(find.text('Reintentar'));
    await tester.pumpAndSettle();
    expect(find.byType(WeeklyBars3DChart), findsOneWidget);
  });
}
