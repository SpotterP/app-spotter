import 'package:app_spotter/theme/app_colors.dart';
import 'package:app_spotter/theme/app_theme.dart';
import 'package:app_spotter/widgets/meals_ring.dart';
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
  group('MealsRing', () {
    test('ringFraction limita entre 0 y 1', () {
      expect(ringFraction(-200, 2000), 0.0);
      expect(ringFraction(0, 2000), 0.0);
      expect(ringFraction(1000, 2000), 0.5);
      expect(ringFraction(2600, 2000), 1.0);
      expect(ringFraction(500, null), 0.0);
      expect(ringFraction(500, 0), 0.0);
    });

    testWidgets('renderiza TickRingGauge con el texto en español y color Spot', (tester) async {
      await tester.pumpWidget(_host(const MealsRing(eaten: 1450, goal: 2200)));
      await tester.pumpAndSettle();

      final gauge = tester.widget<TickRingGauge>(find.byType(TickRingGauge));
      expect(gauge.value, closeTo(1450 / 2200, 0.0001));
      expect(gauge.progressColor, AppColors.spot);
      expect(find.text('1.450'), findsOneWidget);
      expect(find.text('de 2.200 kcal'), findsOneWidget);
      expect(find.text('Te quedan 750 kcal'), findsOneWidget);
    });

    testWidgets('al superar el objetivo usa color de peligro y limita el anillo a 1', (tester) async {
      await tester.pumpWidget(_host(
        const MealsRing(eaten: 2500, goal: 2000),
        theme: AppTheme.dark(),
      ));
      await tester.pumpAndSettle();

      final gauge = tester.widget<TickRingGauge>(find.byType(TickRingGauge));
      expect(gauge.value, 1.0);
      expect(gauge.progressColor, AppColors.darkDanger);
      expect(find.text('Te has pasado 500 kcal'), findsOneWidget);

      await tester.pumpWidget(_host(
        const MealsRing(eaten: 2500, goal: 2000),
        theme: AppTheme.light(),
      ));
      await tester.pumpAndSettle();

      final lightGauge = tester.widget<TickRingGauge>(find.byType(TickRingGauge));
      expect(lightGauge.progressColor, AppColors.lightDanger);
    });

    testWidgets('sin objetivo muestra el anillo vacío y el aviso para el perfil', (tester) async {
      await tester.pumpWidget(_host(const MealsRing(eaten: 800, goal: null)));
      await tester.pumpAndSettle();

      final gauge = tester.widget<TickRingGauge>(find.byType(TickRingGauge));
      expect(gauge.value, 0.0);
      expect(find.text('800'), findsOneWidget);
      expect(find.text('kcal'), findsOneWidget);
      expect(find.text('Pon tu objetivo de calorías en tu perfil para ver cuánto te queda'), findsOneWidget);
    });

    testWidgets('respeta movimiento reducido', (tester) async {
      await tester.pumpWidget(_host(
        const MealsRing(eaten: 1000, goal: 2000),
        disableAnimations: true,
      ));
      await tester.pump(const Duration(milliseconds: 100));

      expect(tester.hasRunningAnimations, isFalse);
      expect(find.byType(TickRingGauge), findsOneWidget);
    });

    testWidgets('expone semántica descriptiva para lectores de pantalla', (tester) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(_host(const MealsRing(eaten: 1450, goal: 2200)));
      await tester.pumpAndSettle();

      expect(
        find.bySemanticsLabel('1.450 de 2.200 kcal'),
        findsOneWidget,
      );
      handle.dispose();
    });
  });
}
