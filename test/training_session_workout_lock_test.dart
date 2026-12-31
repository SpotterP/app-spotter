// Este archivo usa widgets de material.dart, que Flutter 3.50 marca como obsoleto (el mismo aviso que
// tiene el resto de la app). Se silencia aquí para que este test no sume incidencias nuevas.
// ignore_for_file: deprecated_member_use

import 'package:app_spotter/models/user.dart';
import 'package:app_spotter/models/workout.dart';
import 'package:app_spotter/providers/auth_provider.dart';
import 'package:app_spotter/screens/training_session_screen.dart';
import 'package:app_spotter/services/training_draft_store.dart';
import 'package:app_spotter/services/workout_lock_screen.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'set_helpers.dart';

// Tests de la tarjeta #273: el entreno en curso en la pantalla de bloqueo.
// Se publica el ejercicio, la serie y el descanso; se quita al guardar o descartar y sigue al minimizar.
void main() {
  useAvailableRestAlert();

  late List<WorkoutLockState?> published;

  setUp(() {
    published = [];
    WorkoutLockScreen.override = (state) async => published.add(state);
  });
  tearDown(() => WorkoutLockScreen.override = null);

  // La rutina Pierna: sentadilla 4×10 y peso muerto 3×8
  Workout pierna() => Workout(
        id: 'w1',
        name: 'Pierna',
        days: [],
        exercises: [
          WorkoutExercise(exercise: Exercise(id: 'e1', name: 'Sentadilla', category: 'LEGS'), sets: 4, reps: 10),
          WorkoutExercise(exercise: Exercise(id: 'e2', name: 'Peso muerto', category: 'BACK'), sets: 3, reps: 8),
        ],
      );

  // La API falsa: historial vacío, guardado correcto y catálogo para añadir ejercicios
  AuthProvider fakeAuth() {
    final auth = AuthProvider(httpRequest: (path, {method = 'GET', body, token}) async {
      if (path.startsWith('/exercises?')) {
        return {
          'exercises': [
            {'_id': 'e9', 'name': 'Aperturas', 'category': 'CHEST'},
          ],
          'pagination': {'page': 1, 'limit': 20, 'total': 1, 'hasNextPage': false},
        };
      }
      return {'sessions': <dynamic>[]};
    });
    auth.user = User(id: 'u1', name: 'Marta', email: 'marta@example.com', role: 'USER');
    auth.token = 't';
    auth.refreshToken = 'r';
    return auth;
  }

  Future<AuthProvider> open(WidgetTester tester, Workout? workout, {Map<String, Object> prefs = const {}}) async {
    SharedPreferences.setMockInitialValues(prefs);
    tester.view.physicalSize = const Size(800, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final auth = fakeAuth();
    await tester.pumpWidget(
      ChangeNotifierProvider<AuthProvider>.value(value: auth, child: MaterialApp(home: TrainingSessionScreen(workout: workout))),
    );
    await tester.pumpAndSettle();
    return auth;
  }

  // Abre el entreno desde una pantalla anterior: así minimizar vuelve atrás de verdad
  Future<void> openFromHome(WidgetTester tester, Workout workout) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(800, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final auth = fakeAuth();
    await tester.pumpWidget(
      ChangeNotifierProvider<AuthProvider>.value(
        value: auth,
        child: MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: ElevatedButton(
                  onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => TrainingSessionScreen(workout: workout))),
                  child: const Text('Empezar'),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Empezar'));
    await tester.pumpAndSettle();
  }

  Finder card(String name) => find.ancestor(of: find.text(name), matching: find.byType(Card)).first;

  testWidgets('al empezar se publica el ejercicio que toca y la primera serie', (tester) async {
    await open(tester, pierna());

    expect(published, isNotEmpty);
    final state = published.last!;
    expect(state.exercise, 'Sentadilla');
    expect(state.setNumber, 1);
    expect(state.setTotal, 4);
    expect(state.routineName, 'Pierna');
    expect(state.restState, RestLockState.none);
  });

  testWidgets('S1: al apuntar la primera serie se publica la segunda de Sentadilla', (tester) async {
    await open(tester, pierna());

    await tickSet(tester, weight: '60', within: card('Sentadilla'));
    await tester.pump();

    final state = published.last!;
    expect(state.exercise, 'Sentadilla');
    expect(state.setNumber, 2);
    expect(state.setTotal, 4);
    expect(WorkoutLockScreen.titleFor(state), 'Sentadilla');
    expect(WorkoutLockScreen.bodyFor(state), contains('Serie 2 de 4'));

    // Para no dejar el descanso corriendo
    await tester.tap(find.text('Cancelar'));
    await tester.pump();
  });

  testWidgets('S2: al apuntar una serie arranca el descanso y se publica con su hora de fin y cronómetro', (tester) async {
    await open(tester, pierna());

    await tickSet(tester, weight: '60', within: card('Sentadilla'));
    await tester.pump();

    final state = published.last!;
    expect(state.restState, RestLockState.running);
    expect(state.restEndsAt, isNotNull);
    expect(state.restTotalSeconds, 180);

    final details = WorkoutLockScreen.androidDetailsFor(state);
    expect(details.usesChronometer, isTrue);
    expect(details.chronometerCountDown, isTrue);
    expect(details.when, state.restEndsAt!.millisecondsSinceEpoch);
    expect(WorkoutLockScreen.bodyFor(state), 'Serie 2 de 4 · Descanso 3:00');

    await tester.tap(find.text('Cancelar'));
    await tester.pump();
  });

  testWidgets('el tick de cada cuarto de segundo del descanso no vuelve a publicar lo mismo', (tester) async {
    await open(tester, pierna());
    await tickSet(tester, weight: '60', within: card('Sentadilla'));
    await tester.pump();

    final count = published.length;
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    expect(published.length, count);

    await tester.tap(find.text('Cancelar'));
    await tester.pump();
  });

  testWidgets('al pausar, seguir, ajustar y cancelar el descanso se vuelve a publicar cada cambio', (tester) async {
    await open(tester, pierna());
    await tickSet(tester, weight: '60', within: card('Sentadilla'));
    await tester.pump();
    final running = published.last!;

    // Pausa: queda lo que faltaba y no hay cronómetro
    await tester.tap(find.text('Pausa'));
    await tester.pump();
    final paused = published.last!;
    expect(paused.restState, RestLockState.paused);
    expect(paused.restRemainingSeconds, greaterThan(0));
    expect(paused.restEndsAt, isNull);
    expect(WorkoutLockScreen.bodyFor(paused), 'Serie 2 de 4 · Descanso en pausa');
    expect(WorkoutLockScreen.androidDetailsFor(paused).usesChronometer, isFalse);

    // Seguir: vuelve a correr con una hora de fin nueva
    await tester.tap(find.text('Seguir'));
    await tester.pump();
    final resumed = published.last!;
    expect(resumed.restState, RestLockState.running);
    expect(resumed.restEndsAt, isNotNull);

    // +15 s: la hora de fin se alarga quince segundos
    await tester.tap(find.text('+15 s'));
    await tester.pump();
    final adjusted = published.last!;
    expect(adjusted.restState, RestLockState.running);
    expect(adjusted.restEndsAt!.difference(resumed.restEndsAt!), const Duration(seconds: 15));
    expect(adjusted.restTotalSeconds, running.restTotalSeconds);

    // Cancelar: se queda sin descanso en la pantalla de bloqueo
    await tester.tap(find.text('Cancelar'));
    await tester.pump();
    final cancelled = published.last!;
    expect(cancelled.restState, RestLockState.none);
    expect(WorkoutLockScreen.androidDetailsFor(cancelled).usesChronometer, isFalse);
  });

  testWidgets('al acabar el descanso se publica el estado sin descanso', (tester) async {
    // Descanso de 15 s: al acortarlo con -15 s se acaba al momento
    await open(tester, pierna(), prefs: {'rest_seconds': 15});
    await tickSet(tester, weight: '60', within: card('Sentadilla'));
    await tester.pump();
    expect(published.last!.restState, RestLockState.running);
    expect(published.last!.restTotalSeconds, 15);

    await tester.tap(find.text('-15 s'));
    await tester.pump();

    final state = published.last!;
    expect(state.restState, RestLockState.none);
    expect(state.restEndsAt, isNull);
    expect(state.setNumber, 2);

    // Se quita el aviso de fin de descanso si quedó algo
    await tester.pumpAndSettle();
  });

  testWidgets('S3: al acabar Press de banca se publica Dominadas como ejercicio en curso', (tester) async {
    final workout = Workout(
      id: 'w2',
      name: 'Espalda',
      days: [],
      exercises: [
        WorkoutExercise(exercise: Exercise(id: 'e1', name: 'Press de banca', category: 'CHEST'), sets: 1, reps: 10),
        WorkoutExercise(exercise: Exercise(id: 'e2', name: 'Dominadas', category: 'BACK'), sets: 3, reps: 8),
      ],
    );
    await open(tester, workout);

    await tickSet(tester, weight: '60', within: card('Press de banca'));
    await tester.pump();

    final state = published.last!;
    expect(state.exercise, 'Dominadas');
    expect(state.setNumber, 1);
    expect(WorkoutLockScreen.titleFor(state), 'Dominadas');

    await tester.tap(find.text('Cancelar'));
    await tester.pump();
  });

  testWidgets('al quitar el ejercicio en curso se publica el siguiente', (tester) async {
    await open(tester, pierna());

    await tester.tap(find.descendant(of: card('Sentadilla'), matching: find.byTooltip('Quitar ejercicio')));
    await tester.pumpAndSettle();

    expect(published.last!.exercise, 'Peso muerto');
  });

  testWidgets('al quitar el último ejercicio se limpia la pantalla de bloqueo', (tester) async {
    await open(
      tester,
      Workout(
        id: 'w3',
        name: 'Corto',
        days: [],
        exercises: [WorkoutExercise(exercise: Exercise(id: 'e1', name: 'Sentadilla', category: 'LEGS'), sets: 2, reps: 10)],
      ),
    );

    await tester.tap(find.byTooltip('Quitar ejercicio'));
    await tester.pumpAndSettle();

    expect(published.last, isNull);
  });

  testWidgets('al añadir un ejercicio se publica el nuevo estado', (tester) async {
    // Un entreno libre vacío: al añadir Aperturas se publica como ejercicio en curso
    await open(tester, null);

    await tester.tap(find.text('Añadir ejercicio'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Aperturas'));
    await tester.pumpAndSettle();

    final state = published.last!;
    expect(state.exercise, 'Aperturas');
    expect(state.setNumber, 1);
    expect(state.setTotal, isNull);
  });

  testWidgets('al guardar el entreno se limpia la pantalla de bloqueo', (tester) async {
    await open(tester, pierna());
    await tickSet(tester, weight: '60', within: card('Sentadilla'));

    await tester.tap(find.text('Finalizar'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ver el resumen'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Guardar entreno'));
    await tester.pumpAndSettle();

    expect(published.last, isNull);
  });

  testWidgets('al descartar el entreno se limpia la pantalla de bloqueo', (tester) async {
    await open(tester, pierna());

    await tester.tap(find.text('Descartar entrenamiento'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Descartar'));
    await tester.pumpAndSettle();

    expect(published.last, isNull);
  });

  testWidgets('minimizar no limpia la pantalla de bloqueo', (tester) async {
    await openFromHome(tester, pierna());
    await tickSet(tester, weight: '60', within: card('Sentadilla'));
    await tester.pump();
    final count = published.length;

    await tester.tap(find.byTooltip('Minimizar'));
    await tester.pumpAndSettle();

    // No se ha publicado ningún clear y el estado del entreno sigue en la pantalla de bloqueo
    expect(published.length, count);
    expect(published.where((s) => s == null), isEmpty);
    // El temporizador sigue vivo para cuando se vuelva a abrir el entreno: se recoge al acabar el test
    TrainingDraftStore.takeRestTimer()?.dispose();
  });

  testWidgets('en iOS se manda el estado por el canal spotter/workout_lock y clear al descartar', (tester) async {
    WorkoutLockScreen.override = null;
    const channel = MethodChannel('spotter/workout_lock');
    final calls = <MethodCall>[];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      return null;
    });
    addTearDown(() => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(channel, null));

    // En el test el móvil es Android: para probar el canal de iOS se fuerza la plataforma
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);

    await open(tester, pierna());
    await tickSet(tester, weight: '60', within: card('Sentadilla'));
    await tester.pump();

    expect(calls.first.method, 'update');
    expect(calls.first.arguments, containsPair('exercise', 'Sentadilla'));
    expect(calls.first.arguments, containsPair('setNumber', 1));
    expect((calls.last.arguments as Map)['setNumber'], 2);
    expect((calls.last.arguments as Map)['restState'], 'running');
    expect((calls.last.arguments as Map)['restEndsAtMs'], isA<int>());

    await tester.tap(find.text('Descartar entrenamiento'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Descartar'));
    await tester.pumpAndSettle();

    expect(calls.last.method, 'clear');
  });
}
