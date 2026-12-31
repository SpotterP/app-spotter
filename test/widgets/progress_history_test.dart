import 'package:app_spotter/models/progress.dart';
import 'package:app_spotter/theme/app_theme.dart';
import 'package:app_spotter/widgets/progress/history_tab.dart';
import 'package:app_spotter/widgets/session_tile.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

// El historial enseña un mes cada vez y pide la página siguiente solo si el mes no está cargado
void main() {
  TrainingSession session(String id, DateTime date) => TrainingSession(
        id: id,
        workoutId: null,
        startedAt: date,
        exercises: [SessionExercise(name: 'Remo', sets: [SessionSet(reps: 10, weight: 40)])],
      );

  var asked = 0;
  setUp(() => asked = 0);

  Future<void> pump(WidgetTester tester, {bool hasMore = false, String? error, List<TrainingSession>? sessions, double scale = 1}) async {
    tester.view.physicalSize = const Size(320, 2000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.dark(),
      builder: (context, child) => MediaQuery(data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(scale)), child: child!),
      home: Scaffold(
        body: SingleChildScrollView(
          child: HistoryTab(
            sessions: sessions ?? [session('1', DateTime(2026, 12, 29, 10)), session('2', DateTime(2026, 12, 22, 10))],
            workoutNames: const {},
            hasMore: hasMore,
            loadingMore: false,
            loadError: error,
            onLoadMore: () => asked++,
            onStart: () {},
            now: DateTime(2026, 12, 31),
          ),
        ),
      ),
    ));
    await tester.pump();
  }

  testWidgets('abre la última semana con entrenos, con sus kilos, sin salirse a 320 px', (tester) async {
    await pump(tester);

    expect(find.text('Diciembre'), findsOneWidget);
    expect(find.text('2 entrenos'), findsOneWidget);
    expect(find.text('Esta semana'), findsOneWidget);
    expect(find.byType(SessionTile), findsOneWidget);
    expect(find.text('400'), findsNWidgets(2));
    expect(asked, 0);
    expect(tester.takeException(), isNull);
  });

  testWidgets('tocar otra semana enseña sus entrenos', (tester) async {
    await pump(tester);

    await tester.tap(find.byKey(const Key('week-2026-12-21')));
    await tester.pump();

    expect(find.text('Del 21 al 27 de diciembre'), findsOneWidget);
    expect(find.byType(SessionTile), findsOneWidget);
  });

  testWidgets('si el mes no está cargado, se pide', (tester) async {
    await pump(tester, hasMore: true);

    expect(asked, 1);
  });

  testWidgets('si falla la página, sale el error con Reintentar y no se insiste solo', (tester) async {
    await pump(tester, hasMore: true, error: 'Sin conexión');

    expect(find.text('Sin conexión'), findsOneWidget);
    expect(asked, 0);
    await tester.tap(find.text('Reintentar'));
    expect(asked, 1);
  });

  testWidgets('un día entrenado, uno sin entrenar y hoy se ven distintos', (tester) async {
    await pump(tester);

    expect(find.byKey(const Key('trained-2026-12-29')), findsOneWidget);
    expect(find.byKey(const Key('day-2026-12-28')), findsOneWidget);
    BoxDecoration? fill(String key) => tester.widget<Container>(find.byKey(Key(key))).decoration as BoxDecoration?;
    Decoration? ring(String key) => tester.widget<Container>(find.byKey(Key(key))).foregroundDecoration;
    expect(fill('trained-2026-12-29'), isNotNull);
    expect(fill('day-2026-12-28'), isNull);
    expect(ring('day-2026-12-31'), isNotNull);
    expect(ring('day-2026-12-28'), isNull);
  });

  testWidgets('al pasar al mes anterior se piden sus entrenos y luego se ven sus días', (tester) async {
    final loaded = [session('1', DateTime(2026, 12, 29, 10)), session('2', DateTime(2026, 11, 10, 10))];
    await pump(tester, hasMore: true, sessions: loaded);
    expect(asked, 0);

    await tester.tap(find.byTooltip('Mes anterior'));
    await tester.pump();

    expect(asked, 1);
    // Mientras no estén, no se pinta un calendario sin marcas
    expect(find.byKey(const Key('day-2026-11-02')), findsNothing);

    await pump(tester, hasMore: true, sessions: [...loaded, session('3', DateTime(2026, 10, 1, 10))]);

    expect(find.text('Noviembre'), findsOneWidget);
    expect(find.byKey(const Key('trained-2026-11-10')), findsOneWidget);
  });

  testWidgets('si no se puede cargar el mes anterior, sale el mensaje y no un calendario sin marcas', (tester) async {
    final loaded = [session('1', DateTime(2026, 12, 29, 10)), session('2', DateTime(2026, 11, 10, 10))];
    await pump(tester, hasMore: true, sessions: loaded, error: 'No se pudo cargar');

    await tester.tap(find.byTooltip('Mes anterior'));
    await tester.pump();

    expect(find.text('No se pudo cargar'), findsOneWidget);
    expect(find.text('Reintentar'), findsOneWidget);
    expect(find.byKey(const Key('trained-2026-11-10')), findsNothing);
  });

  testWidgets('con la letra al 150 % el mes no se sale a 320 px', (tester) async {
    await pump(tester, scale: 1.5);

    expect(find.byKey(const Key('trained-2026-12-29')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
