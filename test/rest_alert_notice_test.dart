import 'package:app_spotter/models/workout.dart';
import 'package:app_spotter/providers/auth_provider.dart';
import 'package:app_spotter/screens/training_session_screen.dart';
import 'package:app_spotter/services/rest_alert.dart';
import 'package:app_spotter/widgets/rest_timer_panel.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'set_helpers.dart';

// Tests del aviso en pantalla cuando el aviso del descanso no se puede programar:
// en vez de callarse, se enseña en el panel del descanso para que se pueda poner otra alarma.
// No se usa un SnackBar: queda tapado por el teclado numérico al apuntar una serie.
void main() {
  // Cada test decide él si el aviso está disponible o no
  tearDown(() => RestAlert.availabilityOverride = null);

  Workout workout() => Workout(
        id: 'w1',
        name: 'Pierna',
        days: [],
        exercises: [WorkoutExercise(exercise: Exercise(id: 'e1', name: 'Sentadilla'), sets: 3, reps: 10)],
      );

  Future<void> open(WidgetTester tester) async {
    // Pantalla alta, para que quepan los ajustes, el ejercicio y la cuenta atrás
    tester.view.physicalSize = const Size(800, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({});

    await tester.pumpWidget(
      ChangeNotifierProvider<AuthProvider>(
        create: (_) => AuthProvider(),
        child: MaterialApp(home: TrainingSessionScreen(workout: workout())),
      ),
    );
    await tester.pumpAndSettle();
  }

  // El aviso dentro del panel del descanso
  Finder noticeInPanel() => find.descendant(of: find.byType(RestTimerPanel), matching: find.textContaining('no puede sonar'));

  testWidgets('si el aviso no se puede programar, al empezar el descanso se ve el aviso en el panel y el descanso sigue', (tester) async {
    RestAlert.availabilityOverride = () async => false;
    await open(tester);

    await tickSet(tester, weight: '60');
    // Se deja resolver la comprobación y entrar el aviso
    await tester.pump();
    await tester.pump();

    // El descanso no se para ni se rompe
    expect(find.text('Descansando'), findsOneWidget);
    // Y en el panel del descanso se ve que no sonará
    expect(noticeInPanel(), findsOneWidget);
    // No se usa un SnackBar
    expect(find.byType(SnackBar), findsNothing);

    // Sigue visible un rato después
    await tester.pump(const Duration(seconds: 1));
    expect(noticeInPanel(), findsOneWidget);

    // Sale una sola vez, no se repite
    await tester.pump();
    expect(noticeInPanel(), findsOneWidget);

    // Desaparece al cancelar el descanso
    await tester.tap(find.text('Cancelar'));
    await tester.pump();
    expect(find.textContaining('no puede sonar'), findsNothing);
    await tester.pumpAndSettle();
  });

  testWidgets('si el aviso se puede programar, no sale ningún aviso en pantalla', (tester) async {
    RestAlert.availabilityOverride = () async => true;
    await open(tester);

    await tickSet(tester, weight: '60');
    await tester.pump();
    await tester.pump();

    expect(find.text('Descansando'), findsOneWidget);
    expect(find.textContaining('no puede sonar'), findsNothing);
    expect(find.byType(SnackBar), findsNothing);

    await tester.tap(find.text('Cancelar'));
    await tester.pump();
    await tester.pumpAndSettle();
  });
}
