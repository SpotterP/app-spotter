// QA #361 (S15): en Progreso → Fuerza, con una sola semana de datos la gráfica no se pinta como
// un bloque de color lleno: enseña un aviso de «sin histórico suficiente» en vez de la barra llena.
// ignore_for_file: deprecated_member_use

import 'package:app_spotter/models/progress.dart';
import 'package:app_spotter/widgets/progress/volume_bars.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Future<void> pump(WidgetTester tester, List<WeekVolume> weeks) async {
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: SingleChildScrollView(child: VolumeBars(weeks: weeks)))));
    await tester.pumpAndSettle();
  }

  testWidgets('una sola semana no pinta una barra llena: enseña el aviso de sin histórico', (tester) async {
    await pump(tester, [WeekVolume(weekStart: DateTime(2026, 11, 16), volume: 2550)]);

    // Mensaje en vez de barras
    expect(find.textContaining('todavía no hay'), findsOneWidget);
    expect(find.byKey(const ValueKey('volume-bar-0')), findsNothing);
    // Y el kiloje de la semana se sigue leyendo
    expect(find.text('2.550'), findsWidgets);
  });

  testWidgets('con dos semanas las barras se pintan como siempre', (tester) async {
    await pump(tester, [
      WeekVolume(weekStart: DateTime(2026, 11, 9), volume: 1200),
      WeekVolume(weekStart: DateTime(2026, 11, 16), volume: 2550),
    ]);

    expect(find.textContaining('todavía no hay'), findsNothing);
    expect(find.byKey(const ValueKey('volume-bar-0')), findsOneWidget);
    expect(find.byKey(const ValueKey('volume-bar-1')), findsOneWidget);
    expect(find.text('Esta'), findsOneWidget);
  });

  testWidgets('sin semanas no se pinta nada (como antes)', (tester) async {
    await pump(tester, []);

    expect(find.byKey(const ValueKey('volume-bar-0')), findsNothing);
    expect(find.textContaining('todavía no hay'), findsNothing);
  });
}