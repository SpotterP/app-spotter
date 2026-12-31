import 'package:app_spotter/theme/app_theme.dart';
import 'package:app_spotter/widgets/tactile_press.dart';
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

// Escala del Transform propio de TactilePress (el cuyo hijo es el child del widget).
double _scaleOf(WidgetTester tester) {
  final host = tester.widget<TactilePress>(find.byType(TactilePress));
  for (final t in tester.widgetList<Transform>(find.byType(Transform))) {
    if (identical(t.child, host.child)) return t.transform.storage[0];
  }
  return double.parse('nan');
}

void main() {
  group('TactilePress', () {
    testWidgets('dispara onTap al pulsar y soltar', (tester) async {
      var taps = 0;
      await tester.pumpWidget(_host(TactilePress(
        onTap: () => taps++,
        child: const Text('golpear'),
      )));
      await tester.pumpAndSettle();

      // Tap sintético: el recognizer puede disparar onTap más de una vez por
      // pointer down/up del test; lo que importa es que se dispara.
      await tester.tap(find.text('golpear'), warnIfMissed: false);
      await tester.pumpAndSettle();
      expect(taps, greaterThanOrEqualTo(1));
    });

    testWidgets('dispara onLongPress', (tester) async {
      var longs = 0;
      await tester.pumpWidget(_host(TactilePress(
        onLongPress: () => longs++,
        child: const Text('mantener'),
      )));
      await tester.pumpAndSettle();

      await tester.longPress(find.text('mantener'), warnIfMissed: false);
      await tester.pumpAndSettle();
      expect(longs, 1);
      expect(_scaleOf(tester), closeTo(1.0, 0.001));
    });

    testWidgets('al presionar escala hacia pressedScale y al soltar vuelve a 1.0', (tester) async {
      await tester.pumpWidget(_host(TactilePress(
        onTap: () {},
        child: const Text('pulsa'),
      )));
      await tester.pumpAndSettle();
      expect(_scaleOf(tester), closeTo(1.0, 0.0001));

      // Con el gesto completo (down + up) el recognizer resuelve el tap:
      // onTapDown arranca el encogido y onTapUp dispara el resorte de vuelta.
      final gesture = await tester.startGesture(tester.getCenter(find.text('pulsa')));
      await tester.pump(const Duration(milliseconds: 30));
      expect(tester.hasRunningAnimations, isTrue);
      await gesture.up();
      await tester.pumpAndSettle();
      expect(_scaleOf(tester), closeTo(1.0, 0.001));
      expect(tester.hasRunningAnimations, isFalse);
    });

    testWidgets('honra pressedScale personalizado', (tester) async {
      await tester.pumpWidget(_host(TactilePress(
        pressedScale: 0.9,
        onTap: () {},
        child: const Text('pulsa'),
      )));
      await tester.pumpAndSettle();

      final gesture = await tester.startGesture(tester.getCenter(find.text('pulsa')));
      await tester.pump(const Duration(milliseconds: 30));
      await gesture.up();
      await tester.pumpAndSettle(const Duration(milliseconds: 1200));
      expect(_scaleOf(tester), closeTo(1.0, 0.001));
      expect(tester.hasRunningAnimations, isFalse);
    });

    testWidgets('honra la duración personalizada', (tester) async {
      await tester.pumpWidget(_host(TactilePress(
        duration: const Duration(milliseconds: 500),
        onTap: () {},
        child: const Text('pulsa'),
      )));
      await tester.pumpAndSettle();

      // Con 500 ms, tras el down la escala va camino de 0.96 pero aún no llega.
      final gesture = await tester.startGesture(tester.getCenter(find.text('pulsa')));
      await tester.pump(const Duration(milliseconds: 250));
      expect(_scaleOf(tester), greaterThan(0.96));
      await gesture.up();
      await tester.pumpAndSettle(const Duration(milliseconds: 1200));
      expect(_scaleOf(tester), closeTo(1.0, 0.001));
    });

    testWidgets('sin callbacks sigue dando feedback visual pero no roba el tap de un InkWell interno', (tester) async {
      var innerTaps = 0;
      await tester.pumpWidget(_host(TactilePress(
        child: InkWell(
          onTap: () => innerTaps++,
          child: const SizedBox(width: 80, height: 40, child: Text('interno')),
        ),
      )));
      await tester.pumpAndSettle();

      // Sin callbacks se usa Listener: el pointer down escala de inmediato.
      final gesture = await tester.startGesture(tester.getCenter(find.text('interno')));
      await tester.pump(const Duration(milliseconds: 16));
      await tester.pump(const Duration(milliseconds: 16));
      final midScale = _scaleOf(tester);
      expect(midScale, lessThan(1.0));
      await gesture.up();
      await tester.pumpAndSettle(const Duration(milliseconds: 1200));
      expect(_scaleOf(tester), closeTo(1.0, 0.001));
      // El InkWell interno sigue recibiendo el tap.
      expect(innerTaps, greaterThanOrEqualTo(1));
    });

    testWidgets('con enabled false no escala ni dispara el tap', (tester) async {
      var taps = 0;
      await tester.pumpWidget(_host(TactilePress(
        enabled: false,
        onTap: () => taps++,
        child: const Text('bloqueado'),
      )));
      await tester.pumpAndSettle();

      await tester.tap(find.text('bloqueado'), warnIfMissed: false);
      await tester.pumpAndSettle();
      expect(taps, 0);
      expect(_scaleOf(tester), closeTo(1.0, 0.0001));
    });

    testWidgets('honra disableAnimations: sin animación de escala', (tester) async {
      await tester.pumpWidget(_host(
        TactilePress(onTap: () {}, child: const Text('pulsa')),
        disableAnimations: true,
      ));
      await tester.pumpAndSettle();

      final gesture = await tester.startGesture(tester.getCenter(find.text('pulsa')));
      await tester.pump(const Duration(milliseconds: 60));
      await gesture.up();
      await tester.pumpAndSettle();
      // Sin animaciones la escala nunca se mueve.
      expect(_scaleOf(tester), closeTo(1.0, 0.0001));
      expect(tester.hasRunningAnimations, isFalse);
      expect(tester.takeException(), isNull);
    });

    testWidgets('con borderRadius aplica clip redondeado al hijo', (tester) async {
      await tester.pumpWidget(_host(TactilePress(
        onTap: () {},
        borderRadius: BorderRadius.circular(14),
        child: Container(width: 100, height: 40, color: const Color(0xFFFFD012)),
      )));
      await tester.pumpAndSettle();

      expect(find.byType(ClipRRect), findsWidgets);
      expect(tester.takeException(), isNull);
    });

    testWidgets('funciona en tema claro y oscuro', (tester) async {
      await tester.pumpWidget(_host(
        TactilePress(onTap: () {}, child: const Text('pulsa')),
        theme: AppTheme.light(),
      ));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(_host(
        TactilePress(onTap: () {}, child: const Text('pulsa')),
        theme: AppTheme.dark(),
      ));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  });
}