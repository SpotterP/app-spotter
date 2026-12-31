// ignore_for_file: deprecated_member_use

import 'package:app_spotter/models/workout.dart';
import 'package:app_spotter/theme/app_colors.dart';
import 'package:app_spotter/theme/app_theme.dart';
import 'package:app_spotter/widgets/trained_month.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

// Marzo 2026: el día 1 es domingo, así que la rejilla empieza con 6 huecos y tiene 6 filas.
// Lunes: 2, 9, 16, 23, 30. Entrenados: 5 (jueves), 10 (martes), 15 (hoy, domingo) y 23 (lunes,
// también planificado). Hoy es el 15. La rutina toca los lunes.
final _month = DateTime(2026, 3);
final _today = DateTime(2026, 3, 15);
const _trained = {'2026-03-05', '2026-03-10', '2026-03-15', '2026-03-23'};
final _workouts = <Workout>[
  Workout(id: 'w1', name: 'Pierna y glúteo', days: ['MONDAY'], exercises: []),
];

String _key(DateTime d) => '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

Widget _host(Widget child, {ThemeData? theme, bool disableAnimations = false}) => MaterialApp(
      theme: theme ?? AppTheme.dark(),
      home: Scaffold(
        body: SingleChildScrollView(
          child: Builder(
            builder: (context) => MediaQuery(
              data: MediaQuery.of(context).copyWith(disableAnimations: disableAnimations),
              child: child,
            ),
          ),
        ),
      ),
    );

Future<void> _pump(WidgetTester tester, TrainedMonth calendar, {ThemeData? theme, bool disableAnimations = false}) async {
  await tester.pumpWidget(_host(calendar, theme: theme, disableAnimations: disableAnimations));
  await tester.pumpAndSettle();
}

Container _tile(WidgetTester tester, DateTime d) => tester.widget<Container>(find.byKey(Key('month-${_key(d)}')));
BoxDecoration _deco(WidgetTester tester, DateTime d) => _tile(tester, d).decoration! as BoxDecoration;
bool _anyDimmed(WidgetTester tester) => find
    .byType(Opacity)
    .evaluate()
    .any((e) => (e.widget as Opacity).opacity < 1.0);

// Como Plan: guarda el día elegido y reconstruye TrainedMonth con selected
class _SelectedHost extends StatefulWidget {
  const _SelectedHost({required this.onSelect});
  final ValueChanged<DateTime> onSelect;

  @override
  State<_SelectedHost> createState() => _SelectedHostState();
}

class _SelectedHostState extends State<_SelectedHost> {
  DateTime? _selected;

  @override
  Widget build(BuildContext context) => TrainedMonth(
        month: _month,
        trainedDays: _trained,
        workouts: _workouts,
        today: _today,
        selected: _selected == null ? null : _key(_selected!),
        onSelect: (date) {
          setState(() => _selected = date);
          widget.onSelect(date);
        },
        onPrevious: () {},
        onNext: () {},
      );
}

void main() {
  group('TrainedMonth mapa de calor luminoso', () {
    testWidgets('cada día del mes tiene ficha y los días de otros meses ninguna', (tester) async {
      await _pump(
        tester,
        TrainedMonth(month: _month, trainedDays: _trained, workouts: _workouts, today: _today, onPrevious: () {}, onNext: () {}),
      );

      for (var d = 1; d <= 31; d++) {
        expect(find.byKey(Key('month-2026-03-${d.toString().padLeft(2, '0')}')), findsOneWidget, reason: 'día $d');
      }
      // Los huecos de febrero y abril se pintan sin ficha
      expect(find.byKey(const Key('month-2026-02-28')), findsNothing);
      expect(find.byKey(const Key('month-2026-04-01')), findsNothing);
    });

    testWidgets('las cinco intensidades se distinguen y el hoy brilla con halo', (tester) async {
      await _pump(
        tester,
        TrainedMonth(month: _month, trainedDays: _trained, workouts: _workouts, today: _today, onPrevious: () {}, onNext: () {}),
      );

      final idle = _deco(tester, DateTime(2026, 3, 4)).color; // sin actividad
      final planned = _deco(tester, DateTime(2026, 3, 16)).color; // planificado (lunes)
      final trained = _deco(tester, DateTime(2026, 3, 10)).color; // entrenado
      final trainedPlanned = _deco(tester, DateTime(2026, 3, 23)).color; // entrenado y planificado
      final today = _deco(tester, _today); // hoy

      // Cinco tonos distintos, del fondo tenue al amarillo Spotter brillante
      expect(idle, isNot(planned));
      expect(planned, AppColors.spot.withValues(alpha: 0.07));
      expect(trained, AppColors.spot.withValues(alpha: 0.14));
      expect(trainedPlanned, AppColors.spot.withValues(alpha: 0.24));
      expect(today.color, AppColors.spot);
      // Los tonos cálidos escalan con la intensidad y el hoy lleva el halo luminoso
      expect(_deco(tester, DateTime(2026, 3, 10)).boxShadow, isNotEmpty);
      expect(_deco(tester, DateTime(2026, 3, 23)).boxShadow!, isNotEmpty);
      expect(today.boxShadow, isNotEmpty);

      // Celdas redondeadas y el planificado conserva su borde discontinuo
      expect((_deco(tester, DateTime(2026, 3, 10)).borderRadius! as BorderRadius).topLeft, const Radius.circular(8));
      expect(find.byKey(const Key('planned-2026-03-16')), findsOneWidget);
      expect(find.byKey(const Key('planned-2026-03-10')), findsNothing);
    });

    testWidgets('al tocar un día se avisa y la cella salta con borde', (tester) async {
      final taps = <DateTime>[];
      // Como en Plan: la pantalla guarda el día elegido y reconstruye el calendario con selected
      await tester.pumpWidget(_host(_SelectedHost(onSelect: taps.add)));
      await tester.pumpAndSettle();

      expect(find.byWidgetPredicate((w) => w is AnimatedScale && w.scale == 1.06), findsNothing);

      await tester.tap(find.byKey(const Key('month-2026-03-10')));
      await tester.pumpAndSettle();

      expect(taps, [DateTime(2026, 3, 10)]);
      // El elegido lleva borde y el pequeño salto de escala
      expect(_deco(tester, DateTime(2026, 3, 10)).border, isNotNull);
      expect(find.byWidgetPredicate((w) => w is AnimatedScale && w.scale == 1.06), findsOneWidget);
    });

    testWidgets('la entrada en onda enciende las cellas por diagonal y acaba visibles', (tester) async {
      await tester.pumpWidget(_host(TrainedMonth(month: _month, trainedDays: _trained, workouts: _workouts, today: _today, onPrevious: () {}, onNext: () {})));
      await tester.pump(); // primer fotograma de la onda: las últimas filas aún están apagadas

      expect(_anyDimmed(tester), isTrue);

      await tester.pumpAndSettle();
      expect(_anyDimmed(tester), isFalse);
    });

    testWidgets('al cambiar de mes ambas parrillas coexisten durante la transición', (tester) async {
      final calendar = TrainedMonth(month: _month, trainedDays: _trained, workouts: _workouts, today: _today, onPrevious: () {}, onNext: () {});
      await _pump(tester, calendar);
      expect(find.byType(AnimatedSwitcher), findsOneWidget);

      await tester.pumpWidget(_host(TrainedMonth(month: DateTime(2026, 4), trainedDays: const {}, today: _today, onPrevious: () {}, onNext: () {})));
      await tester.pump(); // mitad de la transición: la vieja sale y la nueva entra

      expect(find.byKey(const Key('month-2026-03-10')), findsOneWidget);
      expect(find.byKey(const Key('month-2026-04-10')), findsOneWidget);

      await tester.pumpAndSettle();
      expect(find.byKey(const Key('month-2026-03-10')), findsNothing);
      expect(find.byKey(const Key('month-2026-04-10')), findsOneWidget);
    });

    testWidgets('con desactivar animaciones la rejilla se pinta estática y el cambio de mes es inmediato', (tester) async {
      // La misma instancia de tema en las dos pasadas: si no, AnimatedTheme anima el «cambio de tema»
      final theme = AppTheme.dark();
      await _pump(
        tester,
        TrainedMonth(month: _month, trainedDays: _trained, workouts: _workouts, today: _today, onPrevious: () {}, onNext: () {}),
        theme: theme,
        disableAnimations: true,
      );

      expect(_anyDimmed(tester), isFalse);
      expect(tester.binding.transientCallbackCount, 0);

      await tester.pumpWidget(_host(TrainedMonth(month: DateTime(2026, 4), trainedDays: const {}, today: _today, onPrevious: () {}, onNext: () {}), theme: theme, disableAnimations: true));
      await tester.pump();

      // Sin animación: la vieja ya no está y no queda nada en vuelo
      expect(find.byKey(const Key('month-2026-03-10')), findsNothing);
      expect(find.byKey(const Key('month-2026-04-10')), findsOneWidget);
      expect(tester.binding.transientCallbackCount, 0);
    });

    testWidgets('en claro y oscuro el hoy se lee con tinta oscura sobre el amarillo Spotter', (tester) async {
      for (final theme in [AppTheme.light(), AppTheme.dark()]) {
        await _pump(
          tester,
          TrainedMonth(month: _month, trainedDays: _trained, workouts: _workouts, today: _today, onPrevious: () {}, onNext: () {}),
          theme: theme,
        );

        final text = tester.widget<Text>(find.descendant(of: find.byKey(const Key('month-2026-03-15')), matching: find.text('15')));
        expect(text.style?.color, AppColors.onSpot);
        expect(_deco(tester, _today).color, AppColors.spot);
        expect(tester.takeException(), isNull);
      }
    });

    testWidgets('los días siguen anunciándose con sus estados a quien usa un lector de pantalla', (tester) async {
      final semantics = tester.ensureSemantics();
      final taps = <DateTime>[];
      await _pump(
        tester,
        TrainedMonth(
          month: _month,
          trainedDays: _trained,
          workouts: _workouts,
          today: _today,
          onSelect: taps.add,
          onPrevious: () {},
          onNext: () {},
        ),
      );

      expect(find.bySemanticsLabel('Día 15, hoy, entrenado'), findsOneWidget);
      expect(find.bySemanticsLabel('Día 16, planificado'), findsOneWidget);
      expect(find.bySemanticsLabel('Día 4'), findsOneWidget);

      final trainedDay = find.bySemanticsLabel('Día 10, entrenado');
      expect(tester.getSemantics(trainedDay), containsSemantics(isButton: true, hasTapAction: true));
      tester.semantics.tap(find.semantics.byLabel('Día 10, entrenado'));
      expect(taps, [DateTime(2026, 3, 10)]);
      semantics.dispose();
    });
  });
}