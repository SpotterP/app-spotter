import 'package:app_spotter/models/progress.dart';
import 'package:app_spotter/theme/app_colors.dart';
import 'package:app_spotter/theme/app_theme.dart';
import 'package:app_spotter/widgets/weekly_bars_card.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

// La gráfica de barras en 3D isométrico de WeeklyBarsCard: prismas con CustomPaint, caja de objetivo
// punteada, selección tocando o pasando el ratón, cambio de dato y periodo, movimiento reducido y temas.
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

  Future<void> pumpCard(
    WidgetTester tester, {
    ThemeData? theme,
    bool disableAnimations = false,
  }) async {
    tester.view.physicalSize = const Size(800, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(MaterialApp(
      theme: theme ?? AppTheme.dark(),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(disableAnimations: disableAnimations),
        child: child!,
      ),
      home: Scaffold(body: SingleChildScrollView(child: WeeklyBarsCard(loader: () async => summary))),
    ));
    await tester.pump();
    await tester.pump();
  }

  WeeklyBars3DPainter painterOf(WidgetTester tester) => tester
      .widgetList<CustomPaint>(find.descendant(of: find.byType(WeeklyBars3DChart), matching: find.byType(CustomPaint)))
      .map((paint) => paint.painter)
      .whereType<WeeklyBars3DPainter>()
      .first;

  Rect chartRect(WidgetTester tester) => tester.getRect(find.byType(WeeklyBars3DChart));

  testWidgets('pinta las barras en 3D con CustomPaint y conserva la etiqueta accesible', (tester) async {
    final handle = tester.ensureSemantics();
    await pumpCard(tester);
    await tester.pumpAndSettle();

    final painter = painterOf(tester);
    expect(painter.values.length, 13);
    expect(painter.selectedIndex, 12);
    expect(painter.target, 180);
    expect(painter.progress, closeTo(1.0, 0.001));
    expect(painter.selectionScale, closeTo(1.0, 0.001));
    expect(painter.dark, isTrue);
    expect(find.bySemanticsLabel('Una barra por cada semana'), findsOneWidget);
    expect(tester.takeException(), isNull);

    // La cifra destacada va en tabular para que no baile
    final kpi = tester.widget<Text>(find.byWidgetPredicate((w) => w is Text && w.textSpan?.toPlainText() == '3 h esta semana'));
    final valueSpan = (kpi.textSpan! as TextSpan).children!.first as TextSpan;
    expect(valueSpan.style?.fontFeatures, contains(const FontFeature.tabularFigures()));
    handle.dispose();
  });

  testWidgets('tocar una barra selecciona esa semana, anima el KPI y la leyenda', (tester) async {
    await pumpCard(tester);
    await tester.pumpAndSettle();

    final chart = chartRect(tester);
    await tester.tapAt(Offset(chart.left + chart.width / 26, chart.bottom - 4));
    await tester.pumpAndSettle();

    expect(painterOf(tester).selectedIndex, 0);
    expect(find.textContaining('Semana del 21/9/2026: 1 h', findRichText: true), findsOneWidget);
    // Leyenda: objetivo (3 h), dato elegido (1 h) y porcentaje del objetivo (60 de 180)
    expect(find.textContaining('Objetivo 3 h', findRichText: true), findsOneWidget);
    expect(find.textContaining('Duración 1 h', findRichText: true), findsOneWidget);
    expect(find.text('33%'), findsOneWidget);
  });

  testWidgets('pasar el ratón por encima selecciona la columna', (tester) async {
    await pumpCard(tester);
    await tester.pumpAndSettle();

    final chart = chartRect(tester);
    final slot = chart.width / 13;
    final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await gesture.addPointer(location: Offset.zero);
    addTearDown(gesture.removePointer);
    await tester.pump();
    await gesture.moveTo(Offset(chart.left + slot * 2.5, chart.center.dy));
    await tester.pumpAndSettle();

    expect(painterOf(tester).selectedIndex, 2);
  });

  testWidgets('cambiar de métrica y de periodo actualiza los valores y reinicia la animación', (tester) async {
    await pumpCard(tester);
    await tester.pumpAndSettle();

    await tester.tap(find.text('Volumen'));
    await tester.pump(const Duration(milliseconds: 80));
    expect(tester.hasRunningAnimations, isTrue);
    await tester.pumpAndSettle();
    expect(painterOf(tester).values.last, 1200);
    expect(painterOf(tester).target, 1200);

    await tester.tap(find.text('Reps'));
    await tester.pumpAndSettle();
    expect(painterOf(tester).values.last, 100);

    await tester.tap(find.text('Todo'));
    await tester.pumpAndSettle();
    final painter = painterOf(tester);
    expect(painter.values.length, 20);
    expect(painter.values[10], 0);
    expect(painter.target, 100);
  });

  testWidgets('cambiar de barra anima el rebote de la barra elegida', (tester) async {
    await pumpCard(tester);
    await tester.pumpAndSettle();

    final chart = chartRect(tester);
    await tester.tapAt(Offset(chart.left + chart.width / 26, chart.bottom - 4));
    await tester.pump(const Duration(milliseconds: 60));

    expect(tester.hasRunningAnimations, isTrue);
    expect(painterOf(tester).selectionScale, lessThan(1.0));

    await tester.pumpAndSettle();
    expect(painterOf(tester).selectionScale, closeTo(1.0, 0.001));
  });

  testWidgets('con disableAnimations pinta las barras ya crecidas y sin animación', (tester) async {
    await pumpCard(tester, disableAnimations: true);
    await tester.pump(const Duration(milliseconds: 120));

    expect(tester.hasRunningAnimations, isFalse);
    expect(painterOf(tester).progress, 1.0);

    final chart = chartRect(tester);
    await tester.tapAt(Offset(chart.left + chart.width / 26, chart.bottom - 4));
    await tester.pump(const Duration(milliseconds: 120));

    expect(tester.hasRunningAnimations, isFalse);
    expect(painterOf(tester).selectedIndex, 0);
    expect(painterOf(tester).selectionScale, 1.0);
    expect(find.textContaining('Semana del 21/9/2026: 1 h', findRichText: true), findsOneWidget);
  });

  testWidgets('se ve bien en tema claro y oscuro con paletas propias', (tester) async {
    await pumpCard(tester, theme: AppTheme.light());
    await tester.pumpAndSettle();
    final light = painterOf(tester);
    expect(tester.takeException(), isNull);
    expect(light.dark, isFalse);
    expect(light.accent, AppColors.spot);
    expect(light.mutedInk, AppColors.lightInk);

    await pumpCard(tester, theme: AppTheme.dark());
    await tester.pumpAndSettle();
    final dark = painterOf(tester);
    expect(tester.takeException(), isNull);
    expect(dark.dark, isTrue);
    expect(dark.accent, AppColors.spot);
    expect(dark.mutedInk, AppColors.darkInk);
    expect(light.wireframe, isNot(dark.wireframe));
  });
}
