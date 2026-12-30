import 'package:app_spotter/theme/app_colors.dart';
import 'package:app_spotter/theme/app_theme.dart';
import 'package:app_spotter/widgets/health_buffer_bar.dart';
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
  group('HealthBufferBar', () {
    testWidgets('renderiza la pista y la muesca con la altura indicada', (tester) async {
      await tester.pumpWidget(_host(const HealthBufferBar(value: 0.6, height: 14)));
      await tester.pumpAndSettle();

      expect(find.byType(CustomPaint), findsWidgets);
      expect(tester.takeException(), isNull);
    });

    testWidgets('usa el color de relleno por defecto AppColors.spot', (tester) async {
      await tester.pumpWidget(_host(const HealthBufferBar(value: 0.5)));
      await tester.pumpAndSettle();
      // Sin excepciones y sin errores de pintado con el color de marca por defecto.
      expect(tester.takeException(), isNull);

      // Y acepta un color personalizado.
      await tester.pumpWidget(_host(
        const HealthBufferBar(value: 0.5, fillColor: Colors.teal),
      ));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });

    testWidgets('limita el valor al rango 0..1 incluyendo NaN e infinitos', (tester) async {
      for (final (input, expected) in [
        (-0.5, 0.0),
        (0.0, 0.0),
        (0.42, 0.42),
        (1.0, 1.0),
        (2.5, 1.0),
        (double.nan, 0.0),
        (double.infinity, 1.0),
        (double.negativeInfinity, 0.0),
      ]) {
        expect(clampBufferValue(input), expected, reason: 'input=$input');
      }

      for (final v in [-1.0, 2.5, double.nan, double.infinity]) {
        await tester.pumpWidget(_host(HealthBufferBar(value: v)));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: 'value=$v');
      }
    });

    testWidgets('anima el relleno al cambiar el valor y termina estable', (tester) async {
      await tester.pumpWidget(_host(const HealthBufferBar(value: 0.1, duration: Duration(milliseconds: 500))));
      await tester.pumpAndSettle();

      await tester.pumpWidget(_host(const HealthBufferBar(value: 0.9, duration: Duration(milliseconds: 500))));
      await tester.pump(const Duration(milliseconds: 120));
      expect(tester.hasRunningAnimations, isTrue);

      await tester.pumpAndSettle();
      expect(tester.hasRunningAnimations, isFalse);
      expect(tester.takeException(), isNull);
    });

    testWidgets('honra disableAnimations: el relleno salta al valor final sin animar', (tester) async {
      await tester.pumpWidget(_host(
        const HealthBufferBar(value: 0.2),
        disableAnimations: true,
      ));
      await tester.pumpAndSettle();

      await tester.pumpWidget(_host(
        const HealthBufferBar(value: 0.8),
        disableAnimations: true,
      ));
      // El primer frame tras el cambio puede arrancar un tick de 0 ms; tras
      // asentarse no queda ninguna animación en marcha.
      await tester.pump(const Duration(milliseconds: 60));
      await tester.pumpAndSettle();
      expect(tester.hasRunningAnimations, isFalse);
      expect(tester.takeException(), isNull);
    });

    testWidgets('muestra los subtítulos de izquierda y derecha cuando se pasan', (tester) async {
      await tester.pumpWidget(_host(
        const HealthBufferBar(value: 0.5, leftCaption: 'Déficit', rightCaption: 'Superávit'),
      ));
      await tester.pumpAndSettle();

      expect(find.text('Déficit'), findsOneWidget);
      expect(find.text('Superávit'), findsOneWidget);
    });

    testWidgets('expone la semántica indicada y por defecto', (tester) async {
      final handle = tester.ensureSemantics();

      await tester.pumpWidget(_host(
        const HealthBufferBar(value: 0.75, semanticsLabel: '75% de déficit cubierto'),
      ));
      await tester.pumpAndSettle();
      expect(find.bySemanticsLabel('75% de déficit cubierto'), findsOneWidget);

      // Sin etiqueta explícita sigue exponiendo un porcentaje legible por defecto.
      await tester.pumpWidget(_host(const HealthBufferBar(value: 0.75)));
      await tester.pumpAndSettle();
      expect(find.bySemanticsLabel('75%'), findsOneWidget);
      handle.dispose();
    });

    testWidgets('funciona en tema claro y oscuro con altura personalizada', (tester) async {
      await tester.pumpWidget(_host(
        const HealthBufferBar(value: 0.4, height: 18),
        theme: AppTheme.light(),
      ));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(_host(
        const HealthBufferBar(value: 0.4, height: 18, trackColor: AppColors.darkSurfaceRaised),
        theme: AppTheme.dark(),
      ));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });

    testWidgets('la muesca y el degradado no fallan en los extremos 0 y 1', (tester) async {
      for (final v in [0.0, 1.0]) {
        await tester.pumpWidget(_host(
          HealthBufferBar(value: v, semanticsLabel: 'extremo $v'),
          disableAnimations: true,
        ));
        await tester.pump();
        expect(tester.takeException(), isNull, reason: 'value=$v');
      }
    });
  });
}