import 'package:app_spotter/models/progress.dart';
import 'package:app_spotter/theme/app_theme.dart';
import 'package:app_spotter/widgets/progress_summary_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

// La sección Récords de ProgressSummaryCard: cabecera con recuento, búsqueda por nombre (sin
// acentos ni mayúsculas), chips de orden y de periodo, tarjetas con rango y peso, lista plegable
// (top 5 con "Ver todos"), estado vacío con "Limpiar filtros" y que nada se desborde en 360 px.
void main() {
  final now = DateTime.now();

  ProgressRecord rec(String name, num weight, DateTime date) =>
      ProgressRecord(exerciseId: name, name: name, weight: weight, date: date);

  DateTime daysAgo(int days) => now.subtract(Duration(days: days));

  ProgressSummary summaryWith(List<ProgressRecord> records) => ProgressSummary(
        streak: 3,
        weeklyStreak: 3,
        weekSessions: 2,
        weeklyGoal: 3,
        records: records,
        weeks: [WeekVolume(weekStart: DateTime(2026, 11, 23), volume: 1800)],
      );

  Future<void> pump(WidgetTester tester, ProgressSummary summary, {Size size = const Size(360, 2400)}) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light(),
      home: Scaffold(body: SingleChildScrollView(child: ProgressSummaryCard(refreshKey: 'a', loader: () async => summary))),
    ));
    await tester.pumpAndSettle();
  }

  // La y del texto: sirve para comprobar el orden de la lista
  double topOf(WidgetTester tester, String text) => tester.getTopLeft(find.text(text)).dy;

  Future<void> tapChip(WidgetTester tester, String label) async {
    final chip = find.text(label);
    await tester.ensureVisible(chip);
    await tester.pumpAndSettle();
    await tester.tap(chip);
    await tester.pumpAndSettle();
  }

  testWidgets('veo la cabecera Récords con el recuento y los pesos ordenados de mayor a menor', (tester) async {
    await pump(
        tester,
        summaryWith([
          rec('Press banca', 62.5, daysAgo(45)),
          rec('Sentadilla', 100, daysAgo(5)),
          rec('Peso muerto', 85, daysAgo(20)),
          rec('Remo', 40, daysAgo(30)),
        ]));

    expect(find.text('Récords'), findsOneWidget);
    // Recuento filtrado/total cuando no hay ningún filtro
    expect(find.text('4/4'), findsOneWidget);
    // Orden por peso de mayor a menor
    expect(topOf(tester, 'Sentadilla') < topOf(tester, 'Peso muerto'), isTrue);
    expect(topOf(tester, 'Peso muerto') < topOf(tester, 'Press banca'), isTrue);
    expect(topOf(tester, 'Press banca') < topOf(tester, 'Remo'), isTrue);
    // Cada récord lleva su peso y su fecha
    expect(find.text('100 kg'), findsOneWidget);
    expect(find.text('85 kg'), findsOneWidget);
    expect(find.text('62.5 kg'), findsOneWidget);
    // El rango va a la izquierda del nombre
    expect(find.text('1'), findsOneWidget);
  });

  testWidgets('busco por nombre sin distinguir mayúsculas ni acentos y puedo borrar la búsqueda', (tester) async {
    await pump(
        tester,
        summaryWith([
          rec('Press banca', 62.5, daysAgo(45)),
          rec('Estocada búlgara', 40, daysAgo(10)),
          rec('Sentadilla', 100, daysAgo(5)),
          rec('Remo', 55, daysAgo(2)),
        ]));

    await tester.enterText(find.byType(TextField), 'BANCA');
    await tester.pumpAndSettle();
    expect(find.text('Press banca'), findsOneWidget);
    expect(find.text('Sentadilla'), findsNothing);
    expect(find.text('1/4'), findsOneWidget); // recuento filtrado/total

    // Sin acentos: "bulgara" encuentra "búlgara"
    await tester.enterText(find.byType(TextField), 'bulgara');
    await tester.pumpAndSettle();
    expect(find.text('Estocada búlgara'), findsOneWidget);
    expect(find.text('Press banca'), findsNothing);

    // El botón de borrar deja la lista completa otra vez
    await tester.tap(find.byIcon(Icons.close));
    await tester.pumpAndSettle();
    expect(find.text('Press banca'), findsOneWidget);
    expect(find.text('Sentadilla'), findsOneWidget);
    expect(find.text('4/4'), findsOneWidget); // recuento de nuevo total
  });

  testWidgets('cambio el orden entre Mayor peso, Más recientes y A-Z', (tester) async {
    // Prensa: más pesada pero más antigua; Press banca: ligera pero la más reciente
    await pump(
        tester,
        summaryWith([
          rec('Prensa', 90, daysAgo(60)),
          rec('Press banca', 70, daysAgo(2)),
          rec('Sentadilla', 80, daysAgo(30)),
        ]));

    // Por defecto, Mayor peso: Prensa (90), Sentadilla (80), Press banca (70)
    final mayorPeso = tester.widget<FilterChip>(find.ancestor(of: find.text('Mayor peso'), matching: find.byType(FilterChip)));
    expect(mayorPeso.selected, isTrue);
    expect(topOf(tester, 'Prensa') < topOf(tester, 'Sentadilla'), isTrue);
    expect(topOf(tester, 'Sentadilla') < topOf(tester, 'Press banca'), isTrue);

    // Más recientes: Press banca (2 días), Sentadilla (30), Prensa (60)
    await tapChip(tester, 'Más recientes');
    expect(topOf(tester, 'Press banca') < topOf(tester, 'Sentadilla'), isTrue);
    expect(topOf(tester, 'Sentadilla') < topOf(tester, 'Prensa'), isTrue);

    // A-Z: Prensa, Press banca, Sentadilla
    await tapChip(tester, 'A-Z');
    expect(topOf(tester, 'Prensa') < topOf(tester, 'Press banca'), isTrue);
    expect(topOf(tester, 'Press banca') < topOf(tester, 'Sentadilla'), isTrue);
  });

  testWidgets('filtro por periodo: Último mes y Este año', (tester) async {
    await pump(
        tester,
        summaryWith([
          rec('Dentro', 100, daysAgo(5)),
          rec('Fuera', 90, daysAgo(45)),
        ]));

    await tapChip(tester, 'Último mes');
    expect(find.text('Dentro'), findsOneWidget);
    expect(find.text('Fuera'), findsNothing);
    expect(find.text('1/2'), findsOneWidget);

    // Este año: el récord del año pasado se queda fuera
    await pump(
        tester,
        summaryWith([
          rec('Este año', 100, DateTime(now.year, 1, 10)),
          rec('Del año pasado', 90, DateTime(now.year - 1, 6, 15)),
        ]));
    await tapChip(tester, 'Este año');
    expect(find.text('Este año'), findsOneWidget);
    expect(find.text('Del año pasado'), findsNothing);
  });

  testWidgets('muestro 5 récords y puedo ver todos o mostrar menos', (tester) async {
    final records = [for (var i = 1; i <= 7; i++) rec('Ejercicio $i', i * 10, daysAgo(i))];
    await pump(tester, summaryWith(records));

    // De mayor a menor salen del 7 al 3: los cinco primeros
    expect(find.text('Ejercicio 7'), findsOneWidget);
    expect(find.text('Ejercicio 3'), findsOneWidget);
    expect(find.text('Ejercicio 2'), findsNothing);
    expect(find.text('Ver todos (7)'), findsOneWidget);

    await tester.tap(find.text('Ver todos (7)'));
    await tester.pumpAndSettle();
    expect(find.text('Ejercicio 2'), findsOneWidget);
    expect(find.text('Mostrar menos'), findsOneWidget);

    await tester.tap(find.text('Mostrar menos'));
    await tester.pumpAndSettle();
    expect(find.text('Ejercicio 2'), findsNothing);
    expect(find.text('Ver todos (7)'), findsOneWidget);
  });

  testWidgets('con la búsqueda activa se muestran todos los coincidencias sin desplegar', (tester) async {
    final records = [
      for (var i = 1; i <= 6; i++) rec('Banca $i', i * 10, daysAgo(i)),
      rec('Sentadilla', 100, daysAgo(1)),
    ];
    await pump(tester, summaryWith(records));

    await tester.enterText(find.byType(TextField), 'banca');
    await tester.pumpAndSettle();

    // Las 6 coincidencias se ven todas sin botón de desplegar
    expect(find.text('Banca 6'), findsOneWidget);
    expect(find.text('Banca 1'), findsOneWidget);
    expect(find.text('Sentadilla'), findsNothing);
    expect(find.text('Ver todos (6)'), findsNothing);
  });

  testWidgets('si el filtro no deja récords veo el mensaje y puedo limpiar los filtros', (tester) async {
    await pump(
        tester,
        summaryWith([
          rec('Sentadilla', 100, daysAgo(5)),
          rec('Press banca', 62.5, daysAgo(45)),
        ]));

    await tester.enterText(find.byType(TextField), 'zzz');
    await tester.pumpAndSettle();

    expect(find.text('No hay récords con este filtro'), findsOneWidget);
    expect(find.text('Limpiar filtros'), findsOneWidget);

    await tester.tap(find.text('Limpiar filtros'));
    await tester.pumpAndSettle();

    expect(find.text('Sentadilla'), findsOneWidget);
    expect(find.text('Press banca'), findsOneWidget);
    expect(tester.widget<TextField>(find.byType(TextField)).controller?.text, '');
  });

  testWidgets('un nombre muy largo no desborda la tarjeta en 360 px', (tester) async {
    await pump(
        tester,
        summaryWith([
          rec('Prensa de piernas a 45° en trineo (Sled 45 Leg Press Back Pov)', 140, daysAgo(3)),
        ]));

    expect(tester.takeException(), isNull);
    expect(find.text('Prensa de piernas a 45° en trineo (Sled 45 Leg Press Back Pov)'), findsOneWidget);
    expect(find.text('140 kg'), findsOneWidget);
  });
}