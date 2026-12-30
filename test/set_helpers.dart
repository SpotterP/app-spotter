import 'package:app_spotter/services/rest_alert.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

// Ayudas para manejar la tabla de series en los tests

// El plugin de notificaciones no está registrado en los tests: si se llamara al plugin real
// saldría un LateInitializationError en el log. Esto simula un aviso disponible para que
// los tests se concentren en lo que prueban. Se llama al empezar el main() de cada test
void useAvailableRestAlert() {
  setUp(() => RestAlert.availabilityOverride = () async => true);
  tearDown(() => RestAlert.availabilityOverride = null);
}

// Marca la primera serie sin tick (escribiendo antes el peso). Si no queda ninguna, agrega una fila
Future<void> tickSet(WidgetTester tester, {String? weight, Finder? within}) async {
  Finder inside(Finder finder) => within == null ? finder : find.descendant(of: within, matching: finder);

  if (inside(find.byTooltip('Serie hecha')).evaluate().isEmpty) {
    await tester.tap(inside(find.text('Agregar serie')));
    await tester.pump();
  }
  final done = inside(find.byTooltip('Desmarcar serie')).evaluate().length;
  if (weight != null) await tester.enterText(inside(find.byKey(const ValueKey('kg'))).at(done), weight);
  await tester.tap(inside(find.byTooltip('Serie hecha')).first);
  await tester.pump();
}

// Lo que hay escrito en cada fila, como "60x10"
List<String> tableRows(WidgetTester tester) {
  String text(Element e) => (e.widget as TextField).controller!.text;
  final weights = find.byKey(const ValueKey('kg')).evaluate().map(text).toList();
  final reps = find.byKey(const ValueKey('reps')).evaluate().map(text).toList();
  return [for (var i = 0; i < weights.length; i++) '${weights[i]}x${reps[i]}'];
}

// Elige una opción en el menú de la casilla de una serie (un tipo o "Quitar serie")
Future<void> chooseInSetMenu(WidgetTester tester, int row, String option) async {
  await tester.tap(find.byTooltip('Opciones de la serie').at(row));
  await tester.pumpAndSettle();
  await tester.tap(find.text(option));
  await tester.pumpAndSettle();
}
