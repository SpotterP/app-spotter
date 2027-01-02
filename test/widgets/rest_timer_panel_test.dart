import 'package:app_spotter/services/rest_timer.dart';
import 'package:app_spotter/theme/app_theme.dart';
import 'package:app_spotter/widgets/kit/kit.dart';
import 'package:app_spotter/widgets/rest_timer_panel.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late DateTime now;
  late RestTimer timer;
  late int finishedCount;

  setUp(() {
    now = DateTime(2026, 12, 30, 12, 0);
    finishedCount = 0;
    timer = RestTimer(now: () => now, onFinished: () => finishedCount++, onStarted: () async => true);
  });

  tearDown(() => timer.dispose());

  Widget wrap(Widget child, {bool dark = true, bool disableAnimations = false}) {
    return MaterialApp(
      theme: dark ? AppTheme.dark() : AppTheme.light(),
      home: MediaQuery(
        data: MediaQueryData(disableAnimations: disableAnimations, size: const Size(360, 800)),
        child: Scaffold(body: Center(child: child)),
      ),
    );
  }

  testWidgets('no muestra nada cuando el temporizador esta en idle', (tester) async {
    await tester.pumpWidget(wrap(RestTimerPanel(timer: timer)));

    expect(find.byKey(const ValueKey('rest_timer_tick_bar')), findsNothing);
    expect(find.text('DESCANSA'), findsNothing);
  });

  // El botón redondo que lleva ese texto
  Finder round(String label) => find.ancestor(of: find.text(label), matching: find.byType(MetalSurface)).first;

  testWidgets('muestra la barra de lo que queda, la cuenta atras tabular y los botones redondos', (tester) async {
    timer.start(const Duration(seconds: 90));
    await tester.pumpWidget(wrap(RestTimerPanel(timer: timer)));

    final tickBar = find.byKey(const ValueKey('rest_timer_tick_bar'));
    expect(tickBar, findsOneWidget);
    final customPaint = tester.widget<CustomPaint>(tickBar);
    expect(customPaint.painter, isNotNull);

    final countdown = tester.widget<Text>(find.text('1:30'));
    expect(countdown.style?.fontFeatures, contains(const FontFeature.tabularFigures()));
    expect(countdown.style?.fontSize, greaterThanOrEqualTo(40));

    for (final label in ['−15', '+15']) {
      final size = tester.getSize(round(label));
      expect(size.width, size.height);
    }
    expect(find.text('DESCANSA'), findsOneWidget);
    expect(find.text('Saltar'), findsOneWidget);
    timer.cancel();
  });

  testWidgets('los botones ajustan, pausan, reanudan y saltan', (tester) async {
    timer.start(const Duration(seconds: 90));
    await tester.pumpWidget(wrap(RestTimerPanel(timer: timer)));

    await tester.tap(find.text('−15'));
    await tester.pump();
    expect(find.text('1:15'), findsOneWidget);

    await tester.tap(find.text('+15'));
    await tester.pump();
    expect(find.text('1:30'), findsOneWidget);

    // Tocando el reloj se pausa y se sigue
    await tester.tap(find.byTooltip('Pausar el descanso'));
    await tester.pump();
    expect(find.text('EN PAUSA'), findsOneWidget);

    await tester.tap(find.byTooltip('Seguir el descanso'));
    await tester.pump();
    expect(find.text('DESCANSA'), findsOneWidget);

    now = now.add(const Duration(seconds: 30));
    timer.tick();
    await tester.pump();
    expect(find.text('1:00'), findsOneWidget);

    await tester.tap(find.text('Saltar'));
    await tester.pump();
    expect(find.byKey(const ValueKey('rest_timer_tick_bar')), findsNothing);
  });

  testWidgets('muestra el estado terminado y permite repetir o cerrar', (tester) async {
    timer.start(const Duration(seconds: 60));
    await tester.pumpWidget(wrap(RestTimerPanel(timer: timer)));

    now = now.add(const Duration(seconds: 60));
    timer.tick();
    await tester.pump();

    expect(finishedCount, 1);
    expect(find.text('¡Descanso terminado!'), findsOneWidget);
    expect(find.text('Otra vez 1:00'), findsOneWidget);
    expect(find.text('Cerrar'), findsOneWidget);

    await tester.tap(find.text('Otra vez 1:00'));
    await tester.pump();
    expect(find.text('DESCANSA'), findsOneWidget);

    await tester.tap(find.text('Saltar'));
    await tester.pump();
    expect(find.text('DESCANSA'), findsNothing);
  });

  testWidgets('funciona en tema claro y con disableAnimations', (tester) async {
    timer.start(const Duration(seconds: 120));
    await tester.pumpWidget(wrap(RestTimerPanel(timer: timer), dark: false, disableAnimations: true));

    expect(find.byKey(const ValueKey('rest_timer_tick_bar')), findsOneWidget);
    expect(find.text('2:00'), findsOneWidget);
    expect(tester.takeException(), isNull);
    timer.cancel();
  });

  testWidgets('expone semantica clara para el estado del descanso y los controles', (tester) async {
    final handle = tester.ensureSemantics();
    timer.start(const Duration(seconds: 90));
    await tester.pumpWidget(wrap(RestTimerPanel(timer: timer)));

    expect(find.bySemanticsLabel('Descansa'), findsOneWidget);
    expect(find.bySemanticsLabel('Pausar el descanso, quedan 1:30'), findsOneWidget);
    expect(find.bySemanticsLabel('15 segundos menos'), findsOneWidget);
    expect(find.bySemanticsLabel('15 segundos más'), findsOneWidget);
    expect(tester.getSize(round('−15')).height, greaterThanOrEqualTo(48));
    expect(tester.getSize(round('+15')).height, greaterThanOrEqualTo(48));
    timer.cancel();
    handle.dispose();
  });
}
