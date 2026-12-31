import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

// Abre todas las filas de ejercicios del detalle, que ahora van plegadas
Future<void> openExerciseRows(WidgetTester tester) async {
  tester.view.physicalSize = const Size(800, 3000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpAndSettle();

  final closed = find.byIcon(Icons.chevron_right);
  while (closed.evaluate().isNotEmpty) {
    await tester.tap(closed.first);
    await tester.pumpAndSettle();
  }
}
