import 'package:app_spotter/widgets/state_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

// El componente de vacíos, carga y error: icono, frase y una acción
void main() {
  Future<void> show(WidgetTester tester, Widget child) =>
      tester.pumpWidget(MaterialApp(home: Scaffold(body: SingleChildScrollView(child: child))));

  testWidgets('vacío: icono, frase, ayuda y las dos acciones, cada una con su botón', (tester) async {
    var created = 0, template = 0;
    await show(
      tester,
      StateView.empty(
        icon: Icons.fitness_center,
        title: 'Aún no tienes rutinas',
        message: 'Crea la primera o copia una plantilla.',
        actionLabel: 'Nueva rutina',
        onAction: () => created++,
        secondaryLabel: 'Desde plantilla',
        onSecondary: () => template++,
      ),
    );

    expect(find.byIcon(Icons.fitness_center), findsOneWidget);
    expect(find.text('Aún no tienes rutinas'), findsOneWidget);
    expect(find.text('Crea la primera o copia una plantilla.'), findsOneWidget);

    await tester.tap(find.widgetWithText(FilledButton, 'Nueva rutina'));
    await tester.tap(find.widgetWithText(OutlinedButton, 'Desde plantilla'));
    expect([created, template], [1, 1]);
  });

  testWidgets('vacío sin acción no pinta botones', (tester) async {
    await show(tester, const StateView.empty(title: 'Nada', message: 'Aún no hay nada'));

    expect(find.byType(FilledButton), findsNothing);
    expect(find.byType(OutlinedButton), findsNothing);
  });

  testWidgets('carga: la rueda y "Cargando", sin acciones', (tester) async {
    await show(tester, const StateView.loading());

    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.text('Cargando'), findsOneWidget);
    expect(find.byType(FilledButton), findsNothing);
  });

  testWidgets('error: título, el motivo y Reintentar llama a onRetry', (tester) async {
    var retried = 0;
    await show(tester, StateView.error(message: 'Sin conexión', onRetry: () => retried++));

    expect(find.text('No se ha podido cargar'), findsOneWidget);
    expect(find.text('Sin conexión'), findsOneWidget);

    await tester.tap(find.text('Reintentar'));
    expect(retried, 1);
  });

  testWidgets('error sin motivo usa la frase del mockup', (tester) async {
    await show(tester, StateView.error(onRetry: () {}));

    expect(find.text('Revisa la conexión. Tus entrenos no se pierden.'), findsOneWidget);
  });
}
