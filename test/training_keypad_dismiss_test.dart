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

import 'set_helpers.dart';

// Escenarios de la tarjeta #277: al marcar una serie con el tick durante el entreno
// (también con el temporizador en marcha), el teclado se cierra para liberar espacio
// y dejar visible el temporizador, y no vuelve a abrirse al marcar series seguidas.
void main() {
  // En los tests no hay plugin de avisos: se simula uno disponible
  useAvailableRestAlert();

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

    double listHeight() => tester.getSize(find.byKey(const ValueKey('session-body'))).height;

    // Primera serie: escribe el peso con el teclado abierto y marca el tick -> teclado se cierra y arranca el descanso
    await tapShown(tester, find.byKey(const ValueKey('kg')));
    expect(find.byType(NumericKeypad), findsOneWidget);

    await tapShown(tester, key('6'));
    await tapShown(tester, key('0'));

    await tapShown(tester, find.byTooltip('Serie hecha').first);
    expect(find.byType(NumericKeypad), findsNothing);
    expect(find.byType(RestTimerPanel), findsOneWidget);
    expect(find.byTooltip('Pausar el descanso'), findsOneWidget);

    // Escenario 1 y 2: con el temporizador en marcha, abre el teclado en la serie 2, escribe 65 y toca el tick
    await showFigures(tester);
    await tapShown(tester, find.byKey(const ValueKey('kg')));
    expect(find.byType(NumericKeypad), findsOneWidget);

    await tapShown(tester, key('6'));
    await tapShown(tester, key('5'));

    final listHeightWithKeypad = listHeight();

    await tapShown(tester, find.byTooltip('Serie hecha').first);

    // El teclado se cierra, el área de series recupera su espacio y el temporizador sigue visible completo
    expect(find.byType(NumericKeypad), findsNothing);
    expect(listHeight(), greaterThan(listHeightWithKeypad));
    expect(find.byType(RestTimerPanel), findsOneWidget);
    expect(find.byTooltip('Pausar el descanso'), findsOneWidget);
    expect(find.text('−15'), findsOneWidget);
    expect(find.text('+15'), findsOneWidget);
    expect(tableRows(tester).take(2), ['60x10', '65x10']);

    // Escenario 3: marca la tercera serie con el teclado ya cerrado y no vuelve a abrirse
    await tapShown(tester, find.byTooltip('Serie hecha').first);

    expect(find.byType(NumericKeypad), findsNothing);
    expect(find.byTooltip('Desmarcar serie'), findsNWidgets(3));

    // Limpia el árbol para liberar el temporizador antes de cerrar el test
    await tester.pumpWidget(const SizedBox());
    await tester.pump();
  });
}
