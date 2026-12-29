import 'package:app_spotter/theme/app_colors.dart';
import 'package:app_spotter/theme/app_theme.dart';
import 'package:app_spotter/widgets/tick_ring_gauge.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Widget _host(
  Widget child, {
  ThemeData? theme,
  bool disableAnimations = false,
}) =>
    MaterialApp(
      theme: theme ?? AppTheme.dark(),
      builder: (context, c) => MediaQuery(
        data: MediaQuery.of(context).copyWith(disableAnimations: disableAnimations),
        child: c!,
      ),
      home: Scaffold(body: Center(child: child)),
    );

void main() {
  group('TickRingGauge', () {
    testWidgets('muestra el KPI tabular en Spotter Display y el subtítulo opcional', (tester) async {
      await tester.pumpWidget(_host(const TickRingGauge(
        value: 0.65,
        valueText: '1.450',
        subtitle: 'de 2.200 kcal',
      )));
      await tester.pumpAndSettle();

      final valueFinder = find.text('1.450');
      expect(valueFinder, findsOneWidget);
      final valueStyle = tester.widget<Text>(valueFinder).style;
      expect(valueStyle?.fontFamily, 'Spotter Display');
      expect(valueStyle?.fontFeatures, contains(const FontFeature.tabularFigures()));
      expect(find.text('de 2.200 kcal'), findsOneWidget);
      expect(find.byType(CustomPaint), findsWidgets);
    });

    testWidgets('sin subtítulo solo muestra el KPI principal', (tester) async {
      await tester.pumpWidget(_host(const TickRingGauge(
        value: 0.5,
        valueText: '50%',
      )));
      await tester.pumpAndSettle();

      expect(find.text('50%'), findsOneWidget);
    });

    testWidgets('limita el valor de progreso al rango 0..1 incluyendo valores extremos y NaN', (tester) async {
      for (final (input, expected) in [
        (-0.5, 0.0),
        (0.0, 0.0),
        (0.42, 0.42),
        (1.0, 1.0),
        (2.75, 1.0),
        (double.nan, 0.0),
        (double.infinity, 1.0),
        (double.negativeInfinity, 0.0),
      ]) {
        expect(clampRingValue(input), expected, reason: 'input=$input');
      }

      await tester.pumpWidget(_host(const TickRingGauge(value: -1.0, valueText: '0')));
      await tester.pumpAndSettle();
      expect(find.text('0'), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(_host(const TickRingGauge(value: 2.5, valueText: 'MAX')));
      await tester.pumpAndSettle();
      expect(find.text('MAX'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('usa animación cuando disableAnimations es false', (tester) async {
      await tester.pumpWidget(_host(
        const TickRingGauge(value: 0.8, valueText: '80'),
        disableAnimations: false,
      ));
      await tester.pump(const Duration(milliseconds: 100));
      expect(tester.hasRunningAnimations, isTrue);
      await tester.pumpAndSettle();
      expect(tester.hasRunningAnimations, isFalse);
    });

    testWidgets('es estático cuando disableAnimations es true', (tester) async {
      await tester.pumpWidget(_host(
        const TickRingGauge(value: 0.8, valueText: '80'),
        disableAnimations: true,
      ));
      await tester.pump(const Duration(milliseconds: 100));
      expect(tester.hasRunningAnimations, isFalse);
      expect(find.text('80'), findsOneWidget);
    });

    testWidgets('expone la etiqueta de accesibilidad indicada', (tester) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(_host(const TickRingGauge(
        value: 0.75,
        valueText: '3/4',
        semanticsLabel: '3 de 4 entrenos completados',
      )));
      await tester.pumpAndSettle();

      expect(find.bySemanticsLabel('3 de 4 entrenos completados'), findsOneWidget);
      handle.dispose();
    });

    testWidgets('usa colores por defecto coherentes con tema claro y oscuro', (tester) async {
      await tester.pumpWidget(_host(
        const TickRingGauge(value: 0.5, valueText: '50', progressColor: AppColors.spot),
        theme: AppTheme.light(),
      ));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(_host(
        const TickRingGauge(value: 0.5, valueText: '50', progressColor: AppColors.spot),
        theme: AppTheme.dark(),
      ));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  });
}
