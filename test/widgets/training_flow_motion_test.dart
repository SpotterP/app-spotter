import 'package:app_spotter/models/progress.dart';
import 'package:app_spotter/models/training.dart';
import 'package:app_spotter/models/workout.dart';
import 'package:app_spotter/services/rest_timer.dart';
import 'package:app_spotter/theme/app_colors.dart';
import 'package:app_spotter/theme/app_theme.dart';
import 'package:app_spotter/widgets/current_exercise_card.dart';
import 'package:app_spotter/widgets/numeric_keypad.dart';
import 'package:app_spotter/widgets/odometer_text.dart';
import 'package:app_spotter/widgets/record_banner.dart';
import 'package:app_spotter/widgets/session_progress_header.dart';
import 'package:app_spotter/widgets/set_table.dart';
import 'package:app_spotter/widgets/tactile_press.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

// El movimiento de recent.design en el entrenamiento en curso: cabecera, tabla de
// series, aviso de récord, ejercicio plegable y teclado numérico. Todo se asienta
// solo (nada queda en bucle) y respeta "menos movimiento".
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
      home: Scaffold(
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: child,
        ),
      ),
    );

ActiveExercise _squat({int? sets = 3, int? reps = 10}) =>
    ActiveExercise(exercise: Exercise(id: 'e1', name: 'Sentadilla'), plannedSets: sets, plannedReps: reps);

// Un entrenamiento con "done" series apuntadas de "planned" previstas
TrainingProgress _progress({required int done, required int planned}) {
  final exercise = ActiveExercise(exercise: Exercise(id: 'e1', name: 'Sentadilla'), plannedSets: planned, plannedReps: 10);
  for (var i = 0; i < done; i++) {
    exercise.sets.add(ActiveSet(reps: 10, weight: 60));
  }
  return TrainingProgress([exercise]);
}

ExerciseTableData _tableData({List<SessionSet>? last, VoidCallback? onSetDone}) {
  final timer = RestTimer();
  addTearDown(timer.dispose);
  return ExerciseTableData(
    lastSets: last,
    onSetDone: onSetDone ?? () {},
    onChanged: () {},
    restTimer: timer,
  );
}

// Ancho de lo que se pinta de un widget (con su escala aplicada)
double _paintedWidth(WidgetTester tester, Finder finder) => tester.getRect(finder).width;

void main() {
  group('SessionProgressHeader', () {
    // Monta la cabecera una sola vez y deja cambiar el progreso sin rehacer la app
    Future<ValueNotifier<TrainingProgress>> open(
      WidgetTester tester, {
      required TrainingProgress initial,
      ThemeData? theme,
      bool disableAnimations = false,
    }) async {
      final progress = ValueNotifier<TrainingProgress>(initial);
      addTearDown(progress.dispose);
      await tester.pumpWidget(_host(
        ValueListenableBuilder<TrainingProgress>(
          valueListenable: progress,
          builder: (context, value, _) => SessionProgressHeader(progress: value),
        ),
        theme: theme,
        disableAnimations: disableAnimations,
      ));
      await tester.pumpAndSettle();
      return progress;
    }

    testWidgets('el porcentaje va con OdometerText y la barra texturada marca la fracción exacta', (tester) async {
      await open(tester, initial: _progress(done: 2, planned: 10));

      // La copia de siempre sigue en su RichText
      expect(find.byWidgetPredicate((w) => w is RichText && w.text.toPlainText() == '2 de 10 series'), findsOneWidget);

      // El porcentaje se cuenta con el contador de rodillo
      final odometer = tester.widget<OdometerText>(find.byType(OdometerText));
      expect(odometer.value, '20');
      expect(find.text('%'), findsOneWidget);

      // La barra texturada está puesta y mantiene el indicador de siempre con su valor
      expect(find.byKey(const ValueKey('session_progress_bar')), findsOneWidget);
      final indicator = tester.widget<LinearProgressIndicator>(find.byType(LinearProgressIndicator));
      expect(indicator.value, closeTo(0.2, 0.001));
      expect(indicator.color, AppColors.spot);
      expect(tester.takeException(), isNull);
    });

    testWidgets('al avanzar una serie la barra crece animada y luego se queda quieta', (tester) async {
      final progress = await open(tester, initial: _progress(done: 1, planned: 10));

      progress.value = _progress(done: 6, planned: 10);
      await tester.pump();
      expect(tester.hasRunningAnimations, isTrue, reason: 'la barra y el contador se mueven');

      await tester.pumpAndSettle();
      expect(tester.hasRunningAnimations, isFalse);
      expect(tester.widget<LinearProgressIndicator>(find.byType(LinearProgressIndicator)).value, closeTo(0.6, 0.001));
      expect(tester.widget<OdometerText>(find.byType(OdometerText)).value, '60');
      expect(tester.takeException(), isNull);
    });

    testWidgets('sin animaciones el relleno y el porcentaje saltan al valor final sin animar', (tester) async {
      final progress = await open(
        tester,
        initial: _progress(done: 1, planned: 10),
        disableAnimations: true,
      );

      progress.value = _progress(done: 6, planned: 10);
      await tester.pump();
      await tester.pump();

      expect(tester.hasRunningAnimations, isFalse);
      expect(tester.widget<OdometerText>(find.byType(OdometerText)).value, '60');
      expect(tester.widget<LinearProgressIndicator>(find.byType(LinearProgressIndicator)).value, closeTo(0.6, 0.001));
      expect(tester.takeException(), isNull);
    });

    testWidgets('la cabecera aguanta el 0 %, el 100 % y un entreno sin series en los dos temas', (tester) async {
      for (final theme in [AppTheme.light(), AppTheme.dark()]) {
        await tester.pumpWidget(_host(SessionProgressHeader(progress: _progress(done: 0, planned: 4)), theme: theme));
        await tester.pumpAndSettle();
        expect(tester.widget<OdometerText>(find.byType(OdometerText)).value, '0', reason: theme.brightness.name);
        expect(tester.takeException(), isNull);

        await tester.pumpWidget(_host(SessionProgressHeader(progress: _progress(done: 4, planned: 4)), theme: theme));
        await tester.pumpAndSettle();
        expect(tester.widget<OdometerText>(find.byType(OdometerText)).value, '100', reason: theme.brightness.name);
        expect(tester.takeException(), isNull);

        await tester.pumpWidget(_host(SessionProgressHeader(progress: TrainingProgress(const [])), theme: theme));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      }
    });
  });

  group('SetTable', () {
    testWidgets('la serie hecha se tiñe con AnimatedContainer de 220 ms y el tick da un salto elástico', (tester) async {
      final exercise = _squat();
      await tester.pumpWidget(_host(SetTable(
        exercise: exercise,
        lastSets: [SessionSet(reps: 8, weight: 40)],
        onSetDone: () {},
        onChanged: () {},
      )));
      await tester.pumpAndSettle();

      await tester.tap(find.byTooltip('Serie hecha').first);
      await tester.pump();

      // El tick sigue siendo el mismo botón, ahora lleno
      expect(find.byTooltip('Desmarcar serie'), findsOneWidget);

      // La fila hecha se tiñe del color de "conseguido" con un AnimatedContainer de 220 ms
      final row = find.ancestor(of: find.byTooltip('Desmarcar serie'), matching: find.byType(AnimatedContainer));
      expect(row, findsOneWidget);
      final container = tester.widget<AnimatedContainer>(row);
      expect(container.duration, const Duration(milliseconds: 220));
      final decoration = container.decoration! as BoxDecoration;
      expect(decoration.color, AppColors.darkSuccess.withValues(alpha: 0.18));

      // El tick se hincha al marcar y vuelve a su tamaño: 1.0 -> 1.18 -> 1.0
      await tester.pump(const Duration(milliseconds: 60));
      final growing = _paintedWidth(tester, find.byTooltip('Desmarcar serie'));
      await tester.pumpAndSettle();
      final settled = _paintedWidth(tester, find.byTooltip('Desmarcar serie'));
      expect(growing, greaterThan(settled));
      expect(tester.hasRunningAnimations, isFalse);
      expect(tester.takeException(), isNull);
    });

    testWidgets('sin animaciones la fila y el tick cambian de golpe, sin hincharse', (tester) async {
      final exercise = _squat();
      await tester.pumpWidget(_host(
        SetTable(exercise: exercise, lastSets: [SessionSet(reps: 8, weight: 40)], onSetDone: () {}, onChanged: () {}),
        disableAnimations: true,
      ));
      await tester.pumpAndSettle();

      await tester.tap(find.byTooltip('Serie hecha').first);
      await tester.pump();
      await tester.pump();
      final first = _paintedWidth(tester, find.byTooltip('Desmarcar serie'));
      await tester.pumpAndSettle();
      final later = _paintedWidth(tester, find.byTooltip('Desmarcar serie'));
      expect(first, later);
      expect(tester.takeException(), isNull);
    });

    testWidgets('al desmarcar la serie se destiñe la fila y se recupera el tick vacío', (tester) async {
      final exercise = _squat();
      await tester.pumpWidget(_host(SetTable(
        exercise: exercise,
        lastSets: [SessionSet(reps: 8, weight: 40)],
        onSetDone: () {},
        onChanged: () {},
      )));
      await tester.pumpAndSettle();

      await tester.tap(find.byTooltip('Serie hecha').first);
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Desmarcar serie').first);
      await tester.pumpAndSettle();

      expect(exercise.sets, isEmpty);
      final row = find.byType(AnimatedContainer).first;
      final decoration = tester.widget<AnimatedContainer>(row).decoration! as BoxDecoration;
      expect(decoration.color!.a, 0);
      expect(find.byTooltip('Serie hecha'), findsNWidgets(3));
      expect(tester.takeException(), isNull);
    });

    testWidgets('la tabla de series funciona igual en tema claro', (tester) async {
      final exercise = _squat();
      await tester.pumpWidget(_host(
        SetTable(exercise: exercise, lastSets: [SessionSet(reps: 8, weight: 40)], onSetDone: () {}, onChanged: () {}),
        theme: AppTheme.light(),
      ));
      await tester.pumpAndSettle();

      await tester.tap(find.byTooltip('Serie hecha').first);
      await tester.pumpAndSettle();

      final row = find.ancestor(of: find.byTooltip('Desmarcar serie'), matching: find.byType(AnimatedContainer));
      final decoration = tester.widget<AnimatedContainer>(row).decoration! as BoxDecoration;
      expect(decoration.color, AppColors.lightSuccess.withValues(alpha: 0.18));
      expect(tester.takeException(), isNull);
    });
  });

  group('RecordBanner', () {
    final record = NewRecord(name: 'Sentadilla', reps: 8, weight: 80);

    testWidgets('entra deslizando desde arriba con rebote y un barrido de brillo de una sola pasada', (tester) async {
      await tester.pumpWidget(_host(RecordBanner(record: record, onClose: () {})));

      const copy = 'Nuevo récord · Sentadilla 80 kg × 8';
      expect(find.text(copy), findsOneWidget);
      // El brillo metálico se pinta por encima del aviso
      expect(
        find.descendant(of: find.byType(RecordBanner), matching: find.byType(CustomPaint)),
        findsWidgets,
      );

      // Primer fotograma: el aviso aún está por encima de su sitio y la entrada está en marcha
      final start = tester.getTopLeft(find.text(copy)).dy;
      expect(tester.hasRunningAnimations, isTrue);

      await tester.pumpAndSettle();
      final settled = tester.getTopLeft(find.text(copy)).dy;
      expect(settled, greaterThan(start), reason: 'baja deslizando hasta su sitio');

      // El barrido termina y no vuelve a empezar: nada queda en bucle
      expect(tester.hasRunningAnimations, isFalse);
      await tester.pump(const Duration(seconds: 3));
      expect(tester.hasRunningAnimations, isFalse);
      expect(tester.takeException(), isNull);
    });

    testWidgets('sin animaciones aparece ya colocado y sin brillo en movimiento', (tester) async {
      await tester.pumpWidget(_host(RecordBanner(record: record, onClose: () {}), disableAnimations: true));
      await tester.pump();
      await tester.pump();

      expect(find.text('Nuevo récord · Sentadilla 80 kg × 8'), findsOneWidget);
      expect(tester.hasRunningAnimations, isFalse);
      expect(tester.takeException(), isNull);
    });

    testWidgets('el aviso se ve en los dos temas y la cruz lo cierra', (tester) async {
      var closed = 0;
      for (final theme in [AppTheme.light(), AppTheme.dark()]) {
        await tester.pumpWidget(_host(RecordBanner(record: record, onClose: () => closed++), theme: theme));
        await tester.pumpAndSettle();

        expect(find.text('Nuevo récord · Sentadilla 80 kg × 8'), findsOneWidget, reason: theme.brightness.name);
        expect(RecordBanner.textFor(record), 'Nuevo récord · Sentadilla 80 kg × 8');

        await tester.tap(find.byTooltip('Cerrar aviso'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      }
      expect(closed, 2);
    });
  });

  group('CurrentExerciseCard', () {
    testWidgets('el borde de la tarjeta activa sube al aparecer y se queda quieto', (tester) async {
      await tester.pumpWidget(_host(CurrentExerciseCard(exercise: _squat(), data: _tableData())));

      BorderSide side() {
        final card = tester.widget<Card>(find.byType(Card));
        return (card.shape! as RoundedRectangleBorder).side;
      }

      final start = side().width;
      await tester.pumpAndSettle();
      final settled = side().width;

      expect(start, lessThan(settled));
      expect(settled, greaterThan(1.0));
      expect(tester.hasRunningAnimations, isFalse);
      expect(find.text('Toca ahora'), findsOneWidget);
      expect(find.text('SERIE'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('sin animaciones el borde ya está arriba en el primer fotograma', (tester) async {
      await tester.pumpWidget(_host(CurrentExerciseCard(exercise: _squat(), data: _tableData()), disableAnimations: true));
      await tester.pump();

      final card = tester.widget<Card>(find.byType(Card));
      expect((card.shape! as RoundedRectangleBorder).side.width, greaterThan(1.0));
      expect(tester.hasRunningAnimations, isFalse);
      expect(tester.takeException(), isNull);
    });

    testWidgets('la tarjeta activa se ve en tema claro y oscuro', (tester) async {
      for (final theme in [AppTheme.light(), AppTheme.dark()]) {
        await tester.pumpWidget(_host(CurrentExerciseCard(exercise: _squat(), data: _tableData()), theme: theme));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: theme.brightness.name);
        expect(find.text('Sentadilla'), findsOneWidget);
      }
    });
  });

  group('ExerciseRow', () {
    testWidgets('al tocar el ejercicio se despliega con AnimatedSize y el chevron gira', (tester) async {
      await tester.pumpWidget(_host(ExerciseRow(exercise: _squat(sets: 2, reps: 8), data: _tableData())));
      await tester.pumpAndSettle();

      // Plegado: sin tabla y con el chevron hacia abajo
      expect(find.text('SERIE'), findsNothing);
      final rotation = find.byType(AnimatedRotation);
      expect(rotation, findsOneWidget);
      expect(tester.widget<AnimatedRotation>(rotation).turns, 0);

      await tester.tap(find.text('Sentadilla'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 60));

      expect(tester.widget<AnimatedRotation>(find.byType(AnimatedRotation)).turns, 0.5);
      expect(tester.hasRunningAnimations, isTrue);

      await tester.pumpAndSettle();
      expect(find.text('SERIE'), findsOneWidget);
      expect(find.byType(AnimatedSize), findsOneWidget);
      expect(find.byType(AnimatedSwitcher), findsOneWidget);
      expect(tester.hasRunningAnimations, isFalse);
      expect(tester.takeException(), isNull);

      // Y se vuelve a plegar
      await tester.tap(find.text('Sentadilla'));
      await tester.pumpAndSettle();
      expect(find.text('SERIE'), findsNothing);
      expect(tester.widget<AnimatedRotation>(find.byType(AnimatedRotation)).turns, 0);
      expect(tester.takeException(), isNull);
    });

    testWidgets('sin animaciones se pliega y despliega de golpe', (tester) async {
      await tester.pumpWidget(_host(ExerciseRow(exercise: _squat(sets: 2, reps: 8), data: _tableData()), disableAnimations: true));
      await tester.pumpAndSettle();

      // Sin envoltorios animados: el cuerpo se pliega y se despliega de una vez
      expect(find.byType(AnimatedSize), findsNothing);
      expect(find.byType(AnimatedRotation), findsNothing);

      await tester.tap(find.text('Sentadilla'));
      await tester.pump();
      await tester.pump();

      expect(find.text('SERIE'), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.tap(find.text('Sentadilla'));
      await tester.pump();
      await tester.pump();
      expect(find.text('SERIE'), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('el ejercicio plegado se ve en tema claro', (tester) async {
      await tester.pumpWidget(_host(ExerciseRow(exercise: _squat(sets: 2, reps: 8), data: _tableData()), theme: AppTheme.light()));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Sentadilla'));
      await tester.pumpAndSettle();
      expect(find.text('SERIE'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('NumericKeypad', () {
    late TextEditingController controller;

    setUp(() => controller = TextEditingController());
    tearDown(() => controller.dispose());

    Widget keypad({bool decimal = true, VoidCallback? onHide}) => NumericKeypad(
          target: NumericKeypadTarget(
            controller: controller,
            decimal: decimal,
            label: 'Kg de la serie 1 · «Siguiente» pasa a reps',
            onChanged: () {},
            onNext: () {},
          ),
          onHide: onHide ?? () {},
        );

    Finder key(String label) => find.descendant(of: find.byType(NumericKeypad), matching: find.text(label));

    testWidgets('aparece subiendo desde abajo con un fundido y se asienta', (tester) async {
      await tester.pumpWidget(_host(keypad()));

      // Se mide una tecla: el desplazamiento de la entrada mueve todo el teclado
      final start = tester.getTopLeft(key('Siguiente')).dy;
      expect(tester.hasRunningAnimations, isTrue);
      expect(find.descendant(of: find.byType(NumericKeypad), matching: find.byType(FadeTransition)), findsWidgets);

      await tester.pumpAndSettle();
      final settled = tester.getTopLeft(key('Siguiente')).dy;

      expect(settled, lessThan(start), reason: 'sube hasta su sitio');
      expect(tester.hasRunningAnimations, isFalse);
      expect(tester.takeException(), isNull);
    });

    testWidgets('sin animaciones el teclado ya está en su sitio', (tester) async {
      await tester.pumpWidget(_host(keypad(), disableAnimations: true));
      await tester.pump();
      final first = tester.getTopLeft(key('Siguiente')).dy;
      await tester.pumpAndSettle();
      final later = tester.getTopLeft(key('Siguiente')).dy;

      expect(first, later);
      expect(find.descendant(of: find.byType(NumericKeypad), matching: find.byType(SlideTransition)), findsNothing);
      expect(tester.hasRunningAnimations, isFalse);
      expect(tester.takeException(), isNull);
    });

    testWidgets('las 16 teclas llevan TactilePress 0.93 / 90 ms y se hunden al pulsarlas sin perder el toque', (tester) async {
      await tester.pumpWidget(_host(keypad()));
      await tester.pumpAndSettle();

      final presses = find.descendant(of: find.byType(NumericKeypad), matching: find.byType(TactilePress));
      expect(presses, findsNWidgets(16));
      for (final press in tester.widgetList<TactilePress>(presses)) {
        expect(press.pressedScale, 0.93);
        expect(press.duration, const Duration(milliseconds: 90));
      }

      final settled = _paintedWidth(tester, key('5'));

      final gesture = await tester.startGesture(tester.getCenter(key('5')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 120));
      final pressed = _paintedWidth(tester, key('5'));
      expect(pressed, lessThan(settled));

      await gesture.up();
      await tester.pumpAndSettle();
      expect(controller.text, '5', reason: 'el toque llega al botón');
      expect(_paintedWidth(tester, key('5')), closeTo(settled, 0.01));
      expect(tester.takeException(), isNull);
    });

    testWidgets('sigue escribiendo y cerrando igual en los dos temas', (tester) async {
      for (final theme in [AppTheme.light(), AppTheme.dark()]) {
        controller.clear();
        var hidden = 0;
        await tester.pumpWidget(_host(keypad(onHide: () => hidden++), theme: theme));
        await tester.pumpAndSettle();

        expect(tester.widget<NumericKeypad>(find.byType(NumericKeypad)).target.label, contains('Kg de la serie 1'));
        final next = tester.widget<FilledButton>(
          find.ancestor(of: key('Siguiente'), matching: find.byType(FilledButton)),
        );
        expect(next.style!.backgroundColor!.resolve({}), AppColors.spot);

        await tester.tap(key('7'));
        await tester.pumpAndSettle();
        expect(controller.text, '7', reason: theme.brightness.name);

        final hideButton = find.descendant(of: find.byType(NumericKeypad), matching: find.byIcon(Icons.keyboard_arrow_down));
        expect(hideButton, findsOneWidget);
        await tester.tap(hideButton);
        await tester.pumpAndSettle();
        expect(hidden, 1);
        expect(tester.takeException(), isNull);
      }
    });
  });
}
