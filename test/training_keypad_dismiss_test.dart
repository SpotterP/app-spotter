// ignore_for_file: deprecated_member_use

import 'package:app_spotter/models/workout.dart';
import 'package:app_spotter/providers/auth_provider.dart';
import 'package:app_spotter/screens/training_session_screen.dart';
import 'package:app_spotter/widgets/numeric_keypad.dart';
import 'package:app_spotter/widgets/rest_timer_panel.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

// Escenarios de la tarjeta #277: al marcar una serie con el tick durante el entreno
// (también con el temporizador en marcha), el teclado se cierra para liberar espacio
// y dejar visible el temporizador, y no vuelve a abrirse al marcar series seguidas.
void main() {
  Workout pierna() => Workout(
        id: 'w1',
        name: 'Pierna',
        days: [],
        exercises: [
          WorkoutExercise(exercise: Exercise(id: 'e1', name: 'Sentadilla', category: 'LEGS'), sets: 4, reps: 10),
        ],
      );

  Future<void> open(WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(412, 892);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      ChangeNotifierProvider(
        create: (_) => AuthProvider(),
        child: MaterialApp(home: TrainingSessionScreen(workout: pierna())),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('al marcar una serie con el temporizador en marcha cierra el teclado, libera espacio y no reaparece', (tester) async {
    await open(tester);

    // Primera serie: escribe el peso con el teclado abierto y marca el tick -> teclado se cierra y arranca el descanso
    await tester.tap(find.byKey(const ValueKey('kg')).first);
    await tester.pumpAndSettle();
    expect(find.byType(NumericKeypad), findsOneWidget);

    Finder key(String label) => find.descendant(of: find.byType(NumericKeypad), matching: find.text(label));
    await tester.tap(key('6'));
    await tester.tap(key('0'));
    await tester.pump();

    await tester.tap(find.byTooltip('Serie hecha').first);
    await tester.pumpAndSettle();
    expect(find.byType(NumericKeypad), findsNothing);
    expect(find.byType(RestTimerPanel), findsOneWidget);
    expect(find.text('Pausa'), findsOneWidget);

    // Escenario 1 y 2: con el temporizador en marcha, abre el teclado en la serie 2, escribe 65 y toca el tick
    final secondKg = find.byKey(const ValueKey('kg')).at(1);
    await tester.ensureVisible(secondKg);
    await tester.pumpAndSettle();
    await tester.tap(secondKg);
    await tester.pumpAndSettle();
    expect(find.byType(NumericKeypad), findsOneWidget);

    await tester.tap(key('6'));
    await tester.tap(key('5'));
    await tester.pump();

    final listHeightWithKeypad = tester.getSize(find.byType(ListView)).height;

    final secondTick = find.byTooltip('Serie hecha').first;
    await tester.ensureVisible(secondTick);
    await tester.pumpAndSettle();
    await tester.tap(secondTick);
    await tester.pumpAndSettle();

    // El teclado se cierra, el área de series recupera su espacio y el temporizador sigue visible completo
    expect(find.byType(NumericKeypad), findsNothing);
    expect(tester.getSize(find.byType(ListView)).height, greaterThan(listHeightWithKeypad));
    expect(find.byType(RestTimerPanel), findsOneWidget);
    expect(find.text('Pausa'), findsOneWidget);
    expect(find.text('-15 s'), findsOneWidget);
    expect(find.text('+15 s'), findsOneWidget);

    // Escenario 3: marca la tercera serie con el teclado ya cerrado y no vuelve a abrirse
    final thirdTick = find.byTooltip('Serie hecha').first;
    await tester.ensureVisible(thirdTick);
    await tester.pumpAndSettle();
    await tester.tap(thirdTick);
    await tester.pumpAndSettle();

    expect(find.byType(NumericKeypad), findsNothing);
    expect(find.byTooltip('Desmarcar serie'), findsNWidgets(3));

    // Limpia el árbol para liberar el temporizador antes de cerrar el test
    await tester.pumpWidget(const SizedBox());
    await tester.pump();
  });
}
