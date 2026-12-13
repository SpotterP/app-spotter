import 'package:app_spotter/models/training.dart';
import 'package:app_spotter/models/training_draft.dart';
import 'package:app_spotter/models/user.dart';
import 'package:app_spotter/models/workout.dart';
import 'package:app_spotter/providers/auth_provider.dart';
import 'package:app_spotter/screens/training_screen.dart';
import 'package:app_spotter/services/training_draft_store.dart';
import 'package:app_spotter/widgets/elapsed_time.dart';
import 'package:app_spotter/widgets/training_bar.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'set_helpers.dart';

// El entreno minimizado: la barra de abajo, volver a él, descartarlo y no machacarlo
void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    TrainingDraftStore.current.value = null;
  });

  TrainingDraft draft({String userId = 'u1'}) {
    final exercise = ActiveExercise(exercise: Exercise(id: 'e1', name: 'Sentadilla'), plannedSets: 4, plannedReps: 10);
    exercise.sets.addAll([ActiveSet(reps: 10, weight: 60), ActiveSet(reps: 10, weight: 60)]);
    final startedAt = DateTime.now().subtract(const Duration(minutes: 5));
    return TrainingDraft(userId: userId, workoutId: 'w1', workoutName: 'Pierna', startedAt: startedAt, exercises: [exercise]);
  }

  Future<void> open(WidgetTester tester, {TrainingDraft? saved}) async {
    tester.view.physicalSize = const Size(360, 2000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    if (saved != null) {
      await tester.runAsync(() => TrainingDraftStore.save(saved));
      // Como al volver a abrir la app: solo queda lo del móvil
      TrainingDraftStore.current.value = null;
    }

    final auth = AuthProvider(httpRequest: (path, {method = 'GET', body, token}) async => {'sessions': <dynamic>[], 'workouts': <dynamic>[]});
    auth.user = User(id: 'u1', name: 'Marta', email: 'marta@example.com', role: 'USER');
    auth.token = 't';
    auth.refreshToken = 'r';

    await tester.pumpWidget(ChangeNotifierProvider<AuthProvider>.value(
      value: auth,
      child: const MaterialApp(home: Scaffold(body: TrainingScreen(), bottomNavigationBar: TrainingBar())),
    ));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await tester.pumpAndSettle();
  }

  Future<void> expand(WidgetTester tester) async {
    await tester.tap(find.byTooltip('Abrir entrenamiento'));
    await tester.pumpAndSettle();
  }

  Future<void> minimize(WidgetTester tester) async {
    await tester.tap(find.byTooltip('Minimizar'));
    await tester.pumpAndSettle();
  }

  test('el rato se escribe en segundos, minutos u horas', () {
    expect(formatElapsed(const Duration(seconds: 3)), '3s');
    expect(formatElapsed(const Duration(minutes: 5, seconds: 3)), '5min 03s');
    expect(formatElapsed(const Duration(hours: 1, minutes: 5)), '1h 05min');
  });

  testWidgets('la barra enseña cuánto lleva y el ejercicio que toca', (tester) async {
    await open(tester, saved: draft());

    expect(find.text('Entrenamiento '), findsOneWidget);
    expect(find.textContaining('5min'), findsOneWidget);
    expect(find.text('Sentadilla'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('sin entreno a medias, o si es de otra persona, no hay barra', (tester) async {
    await open(tester, saved: draft(userId: 'u2'));

    expect(find.byTooltip('Abrir entrenamiento'), findsNothing);
  });

  testWidgets('dentro del entreno también se ve cuánto lleva', (tester) async {
    await open(tester, saved: draft());

    await expand(tester);

    expect(find.descendant(of: find.byType(AppBar), matching: find.textContaining('5min')), findsOneWidget);
  });

  testWidgets('con la cruz se minimiza y al volver está igual, también lo escrito sin tick', (tester) async {
    await open(tester, saved: draft());
    await expand(tester);
    await tester.enterText(find.byKey(const ValueKey('kg')).at(2), '70');
    await tester.pump();

    await minimize(tester);
    expect(find.text('Empezar entrenamiento vacío'), findsOneWidget);
    await expand(tester);

    expect(tableRows(tester).take(3), ['60x10', '60x10', '70x']);
  });

  testWidgets('el descanso sigue en marcha después de minimizar', (tester) async {
    await open(tester, saved: draft());
    await expand(tester);
    await tickSet(tester);
    expect(find.text('Descansando'), findsOneWidget);

    await minimize(tester);
    await expand(tester);

    expect(find.text('Descansando'), findsOneWidget);
    await tester.tap(find.text('Cancelar'));
    await tester.pump();
  });

  testWidgets('la papelera pide confirmación y borra el entreno', (tester) async {
    await open(tester, saved: draft());

    await tester.tap(find.byTooltip('Descartar entrenamiento'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Descartar'));
    await tester.pumpAndSettle();

    expect(find.byTooltip('Abrir entrenamiento'), findsNothing);
    expect(await tester.runAsync(() => TrainingDraftStore.load('u1')), isNull);
  });

  testWidgets('con uno en curso, empezar otro avisa y Continuar abre el que había', (tester) async {
    await open(tester, saved: draft());

    await tester.tap(find.text('Empezar entrenamiento vacío'));
    await tester.pumpAndSettle();
    expect(find.text('Ya tienes un entrenamiento en curso'), findsOneWidget);

    await tester.tap(find.text('Continuar'));
    await tester.pumpAndSettle();

    expect(tableRows(tester).take(2), ['60x10', '60x10']);
  });

  testWidgets('también se puede descartar y empezar otro', (tester) async {
    await open(tester, saved: draft());

    await tester.tap(find.text('Empezar entrenamiento vacío'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Descartar y empezar otro'));
    await tester.pumpAndSettle();

    expect(find.text('Entrenamiento libre'), findsOneWidget);
    expect(await tester.runAsync(() => TrainingDraftStore.load('u1')), isNull);
  });
}
