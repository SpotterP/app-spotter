// Este archivo usa widgets de material.dart, que Flutter 3.50 marca como obsoleto (el mismo aviso que
// tiene el resto de la app). Se silencia aquí para que este test no sume incidencias nuevas.
// ignore_for_file: deprecated_member_use

import 'package:app_spotter/models/training.dart';
import 'package:app_spotter/models/training_draft.dart';
import 'package:app_spotter/models/user.dart';
import 'package:app_spotter/models/workout.dart';
import 'package:app_spotter/providers/auth_provider.dart';
import 'package:app_spotter/screens/training_session_screen.dart';
import 'package:app_spotter/services/http_client.dart';
import 'package:app_spotter/services/pending_session_store.dart';
import 'package:app_spotter/services/training_draft_store.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'set_helpers.dart';

// El entrenamiento en curso se guarda en el móvil: sin red no se pierde y se puede continuar
void main() {
  // En los tests no hay plugin de avisos: se simula uno disponible
  useAvailableRestAlert();

  late bool offline;
  // true si el servidor contesta con un error (422) en vez de no tener red
  late bool rejected;
  // Lo que se manda al servidor al guardar el entreno
  late Map<String, dynamic>? sentBody;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    offline = false;
    rejected = false;
    sentBody = null;
  });

  Workout pecho() => Workout(
        id: 'w1',
        name: 'Pecho',
        days: [],
        exercises: [WorkoutExercise(exercise: Exercise(id: 'e1', name: 'Press de banca'), sets: 3, reps: 10)],
      );

  // Abre el entreno con una API falsa que, si offline es true, falla como si no hubiera red
  Future<void> open(WidgetTester tester, {Workout? workout, TrainingDraft? draft}) async {
    tester.view.physicalSize = const Size(800, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final auth = AuthProvider(
      httpRequest: (path, {method = 'GET', body, token}) async {
        if (offline) throw ApiException('Sin conexión', 0);
        if (rejected && method == 'POST') throw ApiException('dato incorrecto', 422);
        if (method == 'POST') sentBody = body;
        return {'sessions': <dynamic>[]};
      },
    );
    auth.user = User(id: 'u1', name: 'Marta', email: 'marta@example.com', role: 'USER');
    auth.token = 't';
    auth.refreshToken = 'r';

    await tester.pumpWidget(
      ChangeNotifierProvider<AuthProvider>.value(value: auth, child: MaterialApp(home: TrainingSessionScreen(workout: workout, draft: draft))),
    );
    await tester.pumpAndSettle();
  }

  Future<void> addSet(WidgetTester tester, String weight) async {
    await tickSet(tester, weight: weight);
  }

  Future<TrainingDraft?> saved(WidgetTester tester) async => await tester.runAsync<TrainingDraft?>(() => TrainingDraftStore.load('u1'));

  testWidgets('cada serie apuntada se guarda en el móvil', (tester) async {
    await open(tester, workout: pecho());

    await addSet(tester, '60');
    final draft = await saved(tester);

    expect(draft!.workoutName, 'Pecho');
    expect(draft.exercises.single.sets.single.weight, 60);
  });

  testWidgets('sin elegir tipo la serie es normal y no lleva etiqueta', (tester) async {
    await open(tester, workout: pecho());

    await addSet(tester, '60');
    final draft = await saved(tester);

    expect(draft!.exercises.single.sets.single.type, 'NORMAL');
    expect(tableRows(tester).first, '60x10');
  });

  testWidgets('Marta elige Calentamiento: la serie se guarda como calentamiento y se ve con su letra', (tester) async {
    await open(tester, workout: pecho());

    await chooseInSetMenu(tester, 0, 'Calentamiento');
    await addSet(tester, '40');
    final draft = await saved(tester);

    expect(draft!.exercises.single.sets.single.type, 'WARMUP');
    expect(find.descendant(of: find.byTooltip('Opciones de la serie').first, matching: find.text('C')), findsOneWidget);
  });

  testWidgets('después de apuntar un calentamiento, la siguiente serie vuelve a ser normal', (tester) async {
    await open(tester, workout: pecho());

    await chooseInSetMenu(tester, 0, 'Calentamiento');
    await addSet(tester, '40');
    await addSet(tester, '80');
    final draft = await saved(tester);

    expect(draft!.exercises.single.sets.map((s) => s.type), ['WARMUP', 'NORMAL']);
  });

  testWidgets('al guardar el entreno se manda el tipo de cada serie', (tester) async {
    await open(tester, workout: pecho());

    await chooseInSetMenu(tester, 0, 'Calentamiento');
    await addSet(tester, '40');
    await chooseInSetMenu(tester, 1, 'Al fallo');
    await addSet(tester, '85');

    await tester.tap(find.text('Finalizar'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ver el resumen'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Guardar entreno'));
    await tester.pumpAndSettle();

    final sets = (sentBody!['exercises'] as List).single['sets'] as List;
    expect(sets.map((s) => s['type']), ['WARMUP', 'FAILURE']);
  });

  testWidgets('sin red sigo entrenando: la serie queda en pantalla y guardada', (tester) async {
    await open(tester, workout: pecho());
    offline = true;

    await addSet(tester, '60');

    expect(tableRows(tester).first, '60x10');
    expect((await saved(tester))!.doneSets, 1);
  });

  testWidgets('al continuar un borrador salen sus series y su rutina', (tester) async {
    final exercise = ActiveExercise(exercise: Exercise(id: 'e1', name: 'Press de banca'), plannedSets: 3, plannedReps: 10);
    exercise.sets.add(ActiveSet(reps: 10, weight: 60));
    final draft = TrainingDraft(userId: 'u1', workoutId: 'w1', workoutName: 'Pecho', startedAt: DateTime(2026, 12, 5, 18), exercises: [exercise]);

    await open(tester, draft: draft);

    expect(find.text('Pecho'), findsWidgets);
    expect(tableRows(tester).first, '60x10');
  });

  testWidgets('al descartar el entreno se borra el borrador', (tester) async {
    await open(tester, workout: pecho());
    await addSet(tester, '60');

    await tester.tap(find.text('Descartar entrenamiento'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Descartar'));
    await tester.pumpAndSettle();

    expect(await saved(tester), isNull);
  });

  testWidgets('al guardar el entreno se borra el borrador', (tester) async {
    await open(tester, workout: pecho());
    await addSet(tester, '60');

    await tester.tap(find.text('Finalizar'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ver el resumen'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Guardar entreno'));
    await tester.pumpAndSettle();

    expect(await saved(tester), isNull);
  });

  testWidgets('si el servidor rechaza el guardado, el borrador sigue en el móvil', (tester) async {
    await open(tester, workout: pecho());
    await addSet(tester, '60');
    rejected = true;

    await tester.tap(find.text('Finalizar'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ver el resumen'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Guardar entreno'));
    await tester.pumpAndSettle();

    expect((await saved(tester))!.doneSets, 1);
  });

  testWidgets('termino sin red: el entreno queda pendiente de subir, con sus series y sin borrador', (tester) async {
    await open(tester, workout: pecho());
    await addSet(tester, '60');
    offline = true;

    await tester.tap(find.text('Finalizar'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ver el resumen'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Guardar entreno'));
    await tester.pumpAndSettle();

    final pending = await tester.runAsync(() => PendingSessionStore.list('u1'));
    expect(pending!.length, 1);
    expect(pending.single.workoutName, 'Pecho');
    expect(pending.single.exercises.single.sets.single.weight, 60);
    expect(pending.single.error, isNull);
    expect(await saved(tester), isNull);
  });

  testWidgets('con un rechazo del servidor no se deja pendiente: se avisa y se puede corregir', (tester) async {
    await open(tester, workout: pecho());
    await addSet(tester, '60');
    rejected = true;

    await tester.tap(find.text('Finalizar'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ver el resumen'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Guardar entreno'));
    await tester.pumpAndSettle();

    expect(find.text('dato incorrecto'), findsOneWidget);
    expect(await tester.runAsync(() => PendingSessionStore.list('u1')), isEmpty);
  });
}
