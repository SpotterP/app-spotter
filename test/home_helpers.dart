import 'package:flutter_test/flutter_test.dart';

// Empieza un entreno vacío desde Entrenar, por donde esté según el día
Future<void> startEmptyWorkout(WidgetTester tester) async {
  final direct = find.text('Entrenar sin rutina');
  if (direct.evaluate().isEmpty) {
    for (final label in ['Entrenar otra cosa', 'Entrenar otra vez', 'Entrenar igualmente']) {
      if (find.text(label).evaluate().isEmpty) continue;
      await tester.ensureVisible(find.text(label));
      await tester.tap(find.text(label));
      break;
    }
    await tester.pumpAndSettle();
  }
  final empty = direct.evaluate().isEmpty ? find.text('Entreno vacío') : direct;
  await tester.ensureVisible(empty);
  await tester.tap(empty);
}
