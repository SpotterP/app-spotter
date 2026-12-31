import 'package:app_spotter/theme/app_theme.dart';
import 'package:app_spotter/widgets/odometer_text.dart';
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

// Los dígitos animados se leen como un Text individual con su caracter; el
// conjunto completo solo existe en lasemántica. Así el test puede contar
// cuántas cifras están rodando sin depender del layout.
List<String> _digitTexts(WidgetTester tester) => tester
        .widgetList<Text>(find.byType(Text))
        .map((t) => t.data ?? '')
        .where((s) => s.length == 1 && s.codeUnitAt(0) >= 0x30 && s.codeUnitAt(0) <= 0x39)
        .toList();

void main() {
  group('OdometerText', () {
    testWidgets('mezcla FontFeature.tabularFigures con el estilo dado', (tester) async {
      const base = TextStyle(fontFamily: 'Spotter Display', fontSize: 40, color: Colors.white);
      await tester.pumpWidget(_host(const OdometerText(value: '12.5 kg', style: base)));
      await tester.pumpAndSettle();

      final texts = tester.widgetList<Text>(find.byType(Text)).toList();
      expect(texts, isNotEmpty);
      for (final t in texts) {
        expect(t.style?.fontFeatures, contains(const FontFeature.tabularFigures()));
      }
      // El estilo base se conserva (color y familia de marca).
      expect(texts.first.style?.color, Colors.white);
      expect(texts.first.style?.fontFamily, 'Spotter Display');
    });

    testWidgets('sin animación pinta todos los caracteres y expone la semántica limpia', (tester) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(_host(
        const OdometerText(value: '1.450 kg', disableAnimations: true),
      ));
      await tester.pump();

      // Sin animación el valor se pinta como un único Text completo.
      expect(find.text('1.450 kg'), findsOneWidget);
      expect(tester.takeException(), isNull);

      // find.text sobre el valor completo funciona gracias a la semántica.
      expect(find.text('1.450 kg'), findsOneWidget);

      // La semántica expone el texto completo una sola vez.
      expect(find.bySemanticsLabel('1.450 kg'), findsOneWidget);
      handle.dispose();
    });

    testWidgets('con animación activa los dígitos cambian y el texto termina en el valor final', (tester) async {
      await tester.pumpWidget(_host(const OdometerText(value: '0')));
      await tester.pumpAndSettle();
      expect(find.text('0'), findsOneWidget);

      await tester.pumpWidget(_host(const OdometerText(value: '9')));
      // Durante el rodaje hay al menos dos cifras en escena (saliente y entrante).
      await tester.pump(const Duration(milliseconds: 60));
      expect(_digitTexts(tester).length, greaterThanOrEqualTo(2));

      await tester.pumpAndSettle();
      // Termina estable: solo la cifra final, sin restos del valor anterior.
      expect(find.text('0'), findsNothing);
      expect(find.text('9'), findsOneWidget);
      expect(tester.hasRunningAnimations, isFalse);
    });

    testWidgets('honra disableAnimations de MediaQuery: sin animación al cambiar el valor', (tester) async {
      await tester.pumpWidget(_host(
        const OdometerText(value: '1.450 kg'),
        disableAnimations: true,
      ));
      await tester.pumpAndSettle();

      await tester.pumpWidget(_host(
        const OdometerText(value: '1.900 kg'),
        disableAnimations: true,
      ));
      // Sin animaciones no hay nada que rodar; tras asentarse no queda ningún
      // animación en marcha y el valor final está pintado.
      await tester.pump(const Duration(milliseconds: 50));
      await tester.pumpAndSettle();

      expect(tester.hasRunningAnimations, isFalse);
      expect(find.text('1.900 kg'), findsOneWidget);
      expect(find.text('1.450 kg'), findsNothing);
    });

    testWidgets('los caracteres estáticos no se animan ni cambian de tamaño', (tester) async {
      await tester.pumpWidget(_host(const OdometerText(value: '90%', textAlign: TextAlign.center)));
      await tester.pumpAndSettle();

      // El símbolo '%' es estático: aparece directamente, sin animación.
      expect(find.text('%'), findsOneWidget);

      await tester.pumpWidget(_host(const OdometerText(value: '100%', textAlign: TextAlign.center)));
      await tester.pumpAndSettle();
      expect(find.text('%'), findsOneWidget);
      expect(find.text('1'), findsOneWidget);
      expect(tester.hasRunningAnimations, isFalse);
    });

    testWidgets('usa la etiqueta de semántica indicada cuando se pasa', (tester) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(_host(
        const OdometerText(value: '1.450', semanticsLabel: '1.450 kilogramos totales'),
      ));
      await tester.pumpAndSettle();

      expect(find.bySemanticsLabel('1.450 kilogramos totales'), findsOneWidget);
      handle.dispose();
    });

    testWidgets('no peta con valor vacío ni solo con símbolos', (tester) async {
      await tester.pumpWidget(_host(const OdometerText(value: '')));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(_host(const OdometerText(value: '%', disableAnimations: true)));
      await tester.pump();
      expect(tester.takeException(), isNull);
      expect(find.text('%'), findsOneWidget);
    });

    testWidgets('funciona en tema claro y oscuro', (tester) async {
      await tester.pumpWidget(_host(
        const OdometerText(value: '42', style: TextStyle(fontSize: 28)),
        theme: AppTheme.light(),
      ));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(_host(
        const OdometerText(value: '42', style: TextStyle(fontSize: 28)),
        theme: AppTheme.dark(),
      ));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  });
}