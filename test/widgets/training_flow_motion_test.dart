import 'package:app_spotter/models/progress.dart';
import 'package:app_spotter/models/training.dart';
import 'package:app_spotter/models/workout.dart';
import 'package:app_spotter/theme/app_colors.dart';
import 'package:app_spotter/theme/app_palette.dart';
import 'package:app_spotter/theme/app_theme.dart';
import 'package:app_spotter/widgets/current_exercise_card.dart';
import 'package:app_spotter/widgets/kit/kit.dart';
import 'package:app_spotter/widgets/numeric_keypad.dart';
import 'package:app_spotter/widgets/record_banner.dart';
import 'package:app_spotter/widgets/session/mini_figure.dart';
import 'package:app_spotter/widgets/session/set_rows.dart';
import 'package:app_spotter/widgets/session_progress_header.dart';
import 'package:app_spotter/widgets/set_table.dart';
import 'package:app_spotter/widgets/tactile_press.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

// El movimiento de recent.design en el entrenamiento en curso: tramos de arriba, tabla de
// series, aviso de récord, ejercicio actual y teclado numérico. Todo se asienta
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

// Las series de una sentadilla con lo de la última vez
SetRows _rows({int sets = 3}) {
  final rows = SetRows(_squat(sets: sets), lastSets: [SessionSet(reps: 8, weight: 40)]);
  addTearDown(rows.dispose);
  return rows;
}

// Los tramos de arriba para las series de "rows", con la primera sin hacer como la que toca
Widget _header(SetRows? rows) => SessionProgressHeader(
      exercises: [if (rows != null) rows],
      current: rows,
      target: rows == null || rows.firstPending < 0 ? null : (rows, rows.firstPending),
      onSelect: (_) {},
    );

// La tabla de series con su marcado de verdad, como en el entreno
Widget _table(SetRows rows) => StatefulBuilder(
      builder: (context, setState) => SetTable(
        rows: rows,
        current: rows.firstPending,
        onOpen: (_) {},
        onToggle: (i) => setState(() => rows.rows[i].done ? rows.unmark(i) : rows.mark(i)),
        onDelete: (_) {},
        onAdd: () {},
      ),
    );

// Ancho de lo que se pinta de un widget (con su escala aplicada)
double _paintedWidth(WidgetTester tester, Finder finder) => tester.getRect(finder).width;

void main() {
  group('SessionProgressHeader', () {
    Finder segments() => find.descendant(of: find.byType(SessionProgressHeader), matching: find.byType(AnimatedContainer));

    List<Color?> colors(WidgetTester tester) =>
        [for (final s in tester.widgetList<AnimatedContainer>(segments())) (s.decoration! as BoxDecoration).color];

    AppPalette palette(WidgetTester tester) => tester.element(find.byType(SessionProgressHeader)).palette;

    // Monta los tramos una sola vez y deja marcar series sin rehacer la app
    Future<ValueNotifier<int>> open(WidgetTester tester, SetRows rows, {bool disableAnimations = false}) async {
      final done = ValueNotifier<int>(0);
      addTearDown(done.dispose);
      await tester.pumpWidget(_host(
        ValueListenableBuilder<int>(valueListenable: done, builder: (context, value, child) => _header(rows)),
        disableAnimations: disableAnimations,
      ));
      await tester.pumpAndSettle();
      return done;
    }

    testWidgets('un tramo por serie: las hechas en tinta, la que toca en el acento y el resto apagadas', (tester) async {
      final rows = _rows(sets: 5)
        ..mark(0)
        ..mark(1);
      await open(tester, rows);

      final p = palette(tester);
      expect(colors(tester), [p.ink, p.ink, p.accent, p.border, p.border]);
      expect(tester.takeException(), isNull);
    });

    testWidgets('al hacer una serie su tramo cambia animado y luego se queda quieto', (tester) async {
      final rows = _rows();
      final done = await open(tester, rows);

      rows.mark(0);
      done.value++;
      await tester.pump();
      expect(tester.hasRunningAnimations, isTrue, reason: 'el tramo cambia de color');
      expect(tester.widget<AnimatedContainer>(segments().first).duration, const Duration(milliseconds: 300));

      await tester.pumpAndSettle();
      expect(tester.hasRunningAnimations, isFalse);
      expect(colors(tester).first, palette(tester).ink);
      expect(tester.takeException(), isNull);
    });

    testWidgets('sin animaciones el tramo cambia de golpe', (tester) async {
      final rows = _rows();
      final done = await open(tester, rows, disableAnimations: true);

      rows.mark(0);
      done.value++;
      await tester.pump();
      await tester.pump();

      expect(tester.hasRunningAnimations, isFalse);
      expect(tester.widget<AnimatedContainer>(segments().first).duration, Duration.zero);
      expect(colors(tester).first, palette(tester).ink);
      expect(tester.takeException(), isNull);
    });

    testWidgets('aguanta nada hecho, todo hecho y un entreno sin ejercicios en los dos temas', (tester) async {
      for (final theme in [AppTheme.light(), AppTheme.dark()]) {
        final rows = _rows();
        await tester.pumpWidget(_host(_header(rows), theme: theme));
        await tester.pumpAndSettle();
        expect(colors(tester), hasLength(3), reason: theme.brightness.name);
        expect(tester.takeException(), isNull);

        rows
          ..mark(0)
          ..mark(1)
          ..mark(2);
        await tester.pumpWidget(_host(_header(rows), theme: theme));
        await tester.pumpAndSettle();
        expect(colors(tester).toSet(), {palette(tester).ink}, reason: theme.brightness.name);
        expect(tester.takeException(), isNull);

        await tester.pumpWidget(_host(_header(null), theme: theme));
        await tester.pumpAndSettle();
        expect(segments(), findsNothing);
        expect(tester.takeException(), isNull);
      }
    });
  });

  group('SetTable', () {
    // La pastilla de una fila y el círculo para marcarla
    Finder row(int i) => find.ancestor(of: find.byKey(const ValueKey('set-row')).at(i), matching: find.byType(AnimatedContainer)).first;
    Finder tick(String tooltip) => find.descendant(of: find.byTooltip(tooltip), matching: find.byType(AnimatedContainer)).first;

    Decoration? decorationOf(WidgetTester tester, Finder finder) => tester.widget<AnimatedContainer>(finder).decoration;
    Decoration metal(WidgetTester tester, Metal metal) =>
        metalDecoration(tester.element(find.byType(SetTable)), metal, radius: 99);

    testWidgets('la que toca pasa a acero en 220 ms, la hecha queda en cromo y su círculo da un salto', (tester) async {
      final rows = _rows();
      await tester.pumpWidget(_host(_table(rows)));
      await tester.pumpAndSettle();
      expect(decorationOf(tester, row(0)), metal(tester, Metal.steel));

      await tester.tap(find.byTooltip('Serie hecha').first);
      await tester.pump();

      // El círculo sigue siendo el mismo botón, ahora de cromo
      expect(find.byTooltip('Desmarcar serie'), findsOneWidget);
      expect(decorationOf(tester, tick('Desmarcar serie')), metal(tester, Metal.chrome));
      expect(tester.widget<AnimatedContainer>(row(0)).duration, const Duration(milliseconds: 220));
      expect(decorationOf(tester, row(0)), isNot(metal(tester, Metal.steel)));
      expect(decorationOf(tester, row(1)), metal(tester, Metal.steel));

      // El círculo se hincha al marcar y vuelve a su tamaño: 1.0 -> 1.18 -> 1.0
      await tester.pump(const Duration(milliseconds: 60));
      final growing = _paintedWidth(tester, tick('Desmarcar serie'));
      await tester.pumpAndSettle();
      final settled = _paintedWidth(tester, tick('Desmarcar serie'));
      expect(growing, greaterThan(settled));
      expect(tester.hasRunningAnimations, isFalse);
      expect(tester.takeException(), isNull);
    });

    testWidgets('sin animaciones la fila y el círculo cambian de golpe, sin hincharse', (tester) async {
      await tester.pumpWidget(_host(_table(_rows()), disableAnimations: true));
      await tester.pumpAndSettle();

      await tester.tap(find.byTooltip('Serie hecha').first);
      await tester.pump();
      await tester.pump();
      expect(tester.widget<AnimatedContainer>(row(0)).duration, Duration.zero);
      final first = _paintedWidth(tester, tick('Desmarcar serie'));
      await tester.pumpAndSettle();
      final later = _paintedWidth(tester, tick('Desmarcar serie'));
      expect(first, later);
      expect(tester.takeException(), isNull);
    });

    testWidgets('al desmarcar la serie vuelve a ser la que toca y se recupera el círculo vacío', (tester) async {
      final rows = _rows();
      await tester.pumpWidget(_host(_table(rows)));
      await tester.pumpAndSettle();

      await tester.tap(find.byTooltip('Serie hecha').first);
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Desmarcar serie').first);
      await tester.pumpAndSettle();

      expect(rows.exercise.sets, isEmpty);
      expect(decorationOf(tester, row(0)), metal(tester, Metal.steel));
      expect(find.byTooltip('Serie hecha'), findsNWidgets(3));
      expect(tester.takeException(), isNull);
    });

    testWidgets('la tabla de series funciona igual en tema claro', (tester) async {
      await tester.pumpWidget(_host(_table(_rows()), theme: AppTheme.light()));
      await tester.pumpAndSettle();

      await tester.tap(find.byTooltip('Serie hecha').first);
      await tester.pumpAndSettle();

      expect(decorationOf(tester, tick('Desmarcar serie')), metal(tester, Metal.chrome));
      expect(decorationOf(tester, row(1)), metal(tester, Metal.steel));
      expect(tester.takeException(), isNull);
    });
  });

  group('RecordBanner', () {
    final record = NewRecord(name: 'Sentadilla', reps: 8, weight: 80);

    testWidgets('entra deslizando desde arriba con rebote y un barrido de brillo de una sola pasada', (tester) async {
      await tester.pumpWidget(_host(RecordBanner(record: record, onClose: () {})));

      const copy = 'Nuevo récord: Sentadilla, 80 kg × 8';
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

      expect(find.text('Nuevo récord: Sentadilla, 80 kg × 8'), findsOneWidget);
      expect(tester.hasRunningAnimations, isFalse);
      expect(tester.takeException(), isNull);
    });

    testWidgets('el aviso se ve en los dos temas y la cruz lo cierra', (tester) async {
      var closed = 0;
      for (final theme in [AppTheme.light(), AppTheme.dark()]) {
        await tester.pumpWidget(_host(RecordBanner(record: record, onClose: () => closed++), theme: theme));
        await tester.pumpAndSettle();

        expect(find.text('Nuevo récord: Sentadilla, 80 kg × 8'), findsOneWidget, reason: theme.brightness.name);
        expect(RecordBanner.textFor(record), 'Nuevo récord: Sentadilla, 80 kg × 8');

        await tester.tap(find.byTooltip('Cerrar aviso'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      }
      expect(closed, 2);
    });
  });

  group('CurrentExerciseCard', () {
    testWidgets('sale quieto en tema claro y oscuro, con la figura y las opciones como botones', (tester) async {
      var media = 0;
      var options = 0;
      for (final theme in [AppTheme.light(), AppTheme.dark()]) {
        // Desde cero: el cambio de tema de la app sí se anima
        await tester.pumpWidget(const SizedBox());
        await tester.pumpWidget(_host(
          CurrentExerciseCard(exercise: _squat(), partners: const [], onMedia: () => media++, onOptions: () => options++),
          theme: theme,
        ));
        await tester.pump();
        expect(tester.hasRunningAnimations, isFalse, reason: theme.brightness.name);
        expect(find.text('SENTADILLA'), findsOneWidget);

        await tester.tap(find.byType(MiniFigure));
        await tester.tap(find.byTooltip('Opciones del ejercicio'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      }
      expect((media, options), (2, 2));
    });

    testWidgets('en una superserie dice con quién va seguido', (tester) async {
      final press = ActiveExercise(exercise: Exercise(id: 'e2', name: 'Prensa'));
      await tester.pumpWidget(_host(
        CurrentExerciseCard(exercise: _squat(), partners: [press], onMedia: () {}, onOptions: () {}),
      ));
      expect(find.text('Seguido de Prensa, sin descansar'), findsOneWidget);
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
