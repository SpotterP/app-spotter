// Este archivo usa widgets de material.dart, que Flutter 3.50 marca como obsoleto (el mismo aviso que
// tiene el resto de la app). Se silencia aquí para que este test no sume incidencias nuevas.
// ignore_for_file: deprecated_member_use

import 'package:app_spotter/models/training.dart';
import 'package:app_spotter/models/training_draft.dart';
import 'package:app_spotter/models/user.dart';
import 'package:app_spotter/models/workout.dart';
import 'package:app_spotter/providers/auth_provider.dart';
import 'package:app_spotter/screens/training_screen.dart';
import 'package:app_spotter/services/training_draft_store.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

// La pestaña Entrenar ofrece continuar o descartar un entrenamiento que quedó a medias en el móvil
void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  TrainingDraft draft({String userId = 'u1'}) {
    final exercise = ActiveExercise(exercise: Exercise(id: 'e1', name: 'Sentadilla'), plannedSets: 4, plannedReps: 10);
    exercise.sets.addAll([ActiveSet(reps: 10, weight: 60), ActiveSet(reps: 10, weight: 60)]);
    return TrainingDraft(userId: userId, workoutId: 'w1', workoutName: 'Pierna', startedAt: DateTime(2026, 12, 5, 18, 30), exercises: [exercise]);
  }

  Future<void> open(WidgetTester tester, {TrainingDraft? saved}) async {
    tester.view.physicalSize = const Size(800, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    if (saved != null) await tester.runAsync(() => TrainingDraftStore.save(saved));

    final auth = AuthProvider(httpRequest: (path, {method = 'GET', body, token}) async => {'sessions': <dynamic>[]});
    auth.user = User(id: 'u1', name: 'Marta', email: 'marta@example.com', role: 'USER');
    auth.token = 't';
    auth.refreshToken = 'r';

    await tester.pumpWidget(ChangeNotifierProvider<AuthProvider>.value(value: auth, child: const MaterialApp(home: TrainingScreen())));
    // El borrador se lee de SharedPreferences, fuera del reloj falso del test
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await tester.pumpAndSettle();
  }

  testWidgets('con un entreno a medias se ofrece continuarlo, con su rutina y sus series', (tester) async {
    await open(tester, saved: draft());

    expect(find.text('Tienes un entrenamiento sin terminar'), findsOneWidget);
    expect(find.textContaining('Pierna'), findsOneWidget);
    expect(find.textContaining('2 series'), findsOneWidget);
    expect(find.text('Continuar'), findsOneWidget);
  });

  testWidgets('sin entreno a medias no sale ningún aviso', (tester) async {
    await open(tester);

    expect(find.text('Tienes un entrenamiento sin terminar'), findsNothing);
    expect(find.text('Empezar entrenamiento'), findsOneWidget);
  });

  testWidgets('el entreno a medias de otra persona no se ofrece', (tester) async {
    await open(tester, saved: draft(userId: 'u2'));

    expect(find.text('Tienes un entrenamiento sin terminar'), findsNothing);
  });

  testWidgets('Continuar abre el entreno con sus series', (tester) async {
    await open(tester, saved: draft());

    await tester.tap(find.text('Continuar'));
    await tester.pumpAndSettle();

    expect(find.textContaining('Serie 1: 10 repeticiones con 60 kg'), findsOneWidget);
    expect(find.textContaining('Serie 2: 10 repeticiones con 60 kg'), findsOneWidget);
  });

  testWidgets('Descartar pide confirmación y borra el borrador', (tester) async {
    await open(tester, saved: draft());

    await tester.tap(find.text('Descartar'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Descartar').last);
    await tester.pumpAndSettle();

    expect(find.text('Tienes un entrenamiento sin terminar'), findsNothing);
    expect(await tester.runAsync(() => TrainingDraftStore.load('u1')), isNull);
  });

  testWidgets('si Marta se arrepiente al descartar, el aviso sigue', (tester) async {
    await open(tester, saved: draft());

    await tester.tap(find.text('Descartar'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Volver'));
    await tester.pumpAndSettle();

    expect(find.text('Tienes un entrenamiento sin terminar'), findsOneWidget);
  });
}
