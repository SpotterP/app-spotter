import 'package:app_spotter/models/training.dart';
import 'package:app_spotter/models/workout.dart';
import 'package:app_spotter/screens/session_summary_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

ActiveExercise _exercise(String name, double weight) =>
    ActiveExercise(exercise: Exercise(id: name, name: name, category: 'LEGS'))..sets.add(ActiveSet(reps: 10, weight: weight));

void main() {
  // Las vibraciones que pide la pantalla
  late List<Object?> vibrations;

  setUp(() {
    vibrations = [];
    TestWidgetsFlutterBinding.ensureInitialized();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'HapticFeedback.vibrate') vibrations.add(call.arguments);
      return null;
    });
  });

  tearDown(() =>
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, null));

  Future<void> open(WidgetTester tester, List<ActiveExercise> exercises, {bool reduced = false, double textScale = 1}) async {
    await tester.pumpWidget(MaterialApp(
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(disableAnimations: reduced, textScaler: TextScaler.linear(textScale)),
        child: child!,
      ),
      home: SessionSummaryScreen(startedAt: DateTime.now().subtract(const Duration(minutes: 52)), exercises: exercises),
    ));
  }

  testWidgets('carga un disco por ejercicio, vibra con cada uno y termina con los kilos, el tiempo y las series', (tester) async {
    await open(tester, [_exercise('Prensa', 100), _exercise('Curl', 30)]);
    expect(find.text('Hoy has movido'), findsOneWidget);
    expect(find.text('Saltar'), findsOneWidget);
    expect(find.text('Ver el resumen'), findsNothing);

    // El primer disco está entrando: se dice de qué ejercicio es
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.text('Prensa'), findsOneWidget);

    await tester.pumpAndSettle();
    expect(find.text('1.300'), findsOneWidget);
    expect(find.text('52 min, 2 series'), findsOneWidget);
    expect(find.text('un canguro'), findsNothing);
    expect(find.text('casi un tigre'), findsNothing);
    expect(find.text('Como levantar'), findsOneWidget);
    // Dos discos y el final
    expect(vibrations, ['HapticFeedbackType.lightImpact', 'HapticFeedbackType.lightImpact', 'HapticFeedbackType.mediumImpact']);
  });

  testWidgets('tocar la pantalla salta la animación sin vibrar', (tester) async {
    await open(tester, [_exercise('Prensa', 100)]);

    await tester.tapAt(const Offset(10, 200));
    await tester.pump();

    expect(find.text('1.000'), findsOneWidget);
    expect(find.text('Ver el resumen'), findsOneWidget);
    expect(vibrations, isEmpty);

    await tester.tap(find.text('Ver el resumen'));
    await tester.pump();
    expect(find.text('Lo que has levantado'), findsOneWidget);
  });

  testWidgets('con "reducir movimiento" sale ya cargada', (tester) async {
    await open(tester, [_exercise('Prensa', 100)], reduced: true);

    expect(find.text('1.000'), findsOneWidget);
    expect(find.text('Ver el resumen'), findsOneWidget);
    expect(tester.hasRunningAnimations, isFalse);
    expect(vibrations, isEmpty);
  });

  testWidgets('sin kilos enseña series y tiempo, sin fingir discos', (tester) async {
    await open(tester, [_exercise('Plancha', 0)]);
    await tester.pumpAndSettle();

    expect(find.text('Hoy has hecho'), findsOneWidget);
    expect(find.text('serie'), findsOneWidget);
    expect(find.text('52 min, 1 serie'), findsOneWidget);
    expect(find.text('Hoy, sin pesas'), findsOneWidget);
    expect(find.textContaining('kg'), findsNothing);

    await tester.tap(find.text('Ver el resumen'));
    await tester.pumpAndSettle();
    expect(find.text('Sin peso'), findsOneWidget);
  });

  testWidgets('cabe a 320 px con la letra al 130 %', (tester) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await open(tester, [for (var i = 0; i < 12; i++) _exercise('Extensión de cuádriceps $i', 100)], textScale: 1.3);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('Ver el resumen'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
