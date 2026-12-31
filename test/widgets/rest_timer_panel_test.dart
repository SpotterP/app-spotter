import 'package:app_spotter/services/rest_timer.dart';
import 'package:app_spotter/theme/app_colors.dart';
import 'package:app_spotter/theme/app_theme.dart';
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
    expect(find.text('Descansando'), findsNothing);
  });

  testWidgets('muestra barra de ticks graduada, cuenta atras tabular y botones circulares', (tester) async {
    timer.start(const Duration(seconds: 90));
    await tester.pumpWidget(wrap(RestTimerPanel(timer: timer)));

    final tickBar = find.byKey(const ValueKey('rest_timer_tick_bar'));
    expect(tickBar, findsOneWidget);
    final customPaint = tester.widget<CustomPaint>(tickBar);
    expect(customPaint.painter, isNotNull);

    final countdown = tester.widget<Text>(find.text('1:30'));
    expect(countdown.style?.fontFeatures, contains(const FontFeature.tabularFigures()));
    expect(countdown.style?.fontSize, greaterThanOrEqualTo(40));

    final minusButton = find.widgetWithText(OutlinedButton, '-15 s');
    final plusButton = find.widgetWithText(OutlinedButton, '+15 s');
    expect(minusButton, findsOneWidget);
    expect(plusButton, findsOneWidget);
    expect(tester.widget<OutlinedButton>(minusButton).style?.shape?.resolve({}), isA<CircleBorder>());
    expect(tester.widget<OutlinedButton>(plusButton).style?.shape?.resolve({}), isA<CircleBorder>());

    expect(find.text('Descansando'), findsOneWidget);
    expect(find.text('Pausa'), findsOneWidget);
    expect(find.text('Reiniciar'), findsOneWidget);
    expect(find.text('Cancelar'), findsOneWidget);
    timer.cancel();
  });

  testWidgets('los botones ajustan, pausan, reanudan, reinician y cancelan', (tester) async {
    timer.start(const Duration(seconds: 90));
    await tester.pumpWidget(wrap(RestTimerPanel(timer: timer)));

    await tester.tap(find.text('-15 s'));
    await tester.pump();
    expect(find.text('1:15'), findsOneWidget);

    await tester.tap(find.text('+15 s'));
    await tester.pump();
    expect(find.text('1:30'), findsOneWidget);

    await tester.tap(find.text('Pausa'));
    await tester.pump();
    expect(find.text('En pausa'), findsOneWidget);
    expect(find.text('Seguir'), findsOneWidget);

    await tester.tap(find.text('Seguir'));
    await tester.pump();
    expect(find.text('Descansando'), findsOneWidget);

    now = now.add(const Duration(seconds: 30));
    timer.tick();
    await tester.pump();
    expect(find.text('1:00'), findsOneWidget);

    await tester.tap(find.text('Reiniciar'));
    await tester.pump();
    expect(find.text('1:30'), findsOneWidget);

    await tester.tap(find.text('Cancelar'));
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
    expect(find.text('Descansando'), findsOneWidget);

    await tester.tap(find.text('Cancelar'));
    await tester.pump();
    expect(find.text('Descansando'), findsNothing);
  });

  testWidgets('usa el color de marca Spotter y funciona en tema claro y con disableAnimations', (tester) async {
    timer.start(const Duration(seconds: 120));
    await tester.pumpWidget(wrap(RestTimerPanel(timer: timer), dark: false, disableAnimations: true));

    final tickBar = find.byKey(const ValueKey('rest_timer_tick_bar'));
    expect(tickBar, findsOneWidget);
    expect(find.text('2:00'), findsOneWidget);
    expect(find.byIcon(Icons.circle).first, findsOneWidget);
    expect(AppColors.spot, const Color(0xFFFFD012));
    expect(tester.takeException(), isNull);
    timer.cancel();
  });

  testWidgets('expone semantica clara para el estado del descanso y los controles', (tester) async {
    final handle = tester.ensureSemantics();
    timer.start(const Duration(seconds: 90));
    await tester.pumpWidget(wrap(RestTimerPanel(timer: timer)));

    expect(find.bySemanticsLabel('Descansando'), findsOneWidget);
    expect(find.bySemanticsLabel('1:30'), findsOneWidget);
    expect(find.bySemanticsLabel('-15 s'), findsOneWidget);
    expect(find.bySemanticsLabel('+15 s'), findsOneWidget);
    expect(tester.getSize(find.widgetWithText(OutlinedButton, '-15 s')).height, greaterThanOrEqualTo(48));
    expect(tester.getSize(find.widgetWithText(OutlinedButton, '+15 s')).height, greaterThanOrEqualTo(48));
    timer.cancel();
    handle.dispose();
  });
}
