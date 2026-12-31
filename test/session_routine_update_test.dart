// Este archivo usa widgets de material.dart, que Flutter 3.50 marca como obsoleto (el mismo aviso que
// tiene el resto de la app). Se silencia aquí para que este test no sume incidencias nuevas.
// ignore_for_file: deprecated_member_use

import 'package:app_spotter/models/training.dart';
import 'package:app_spotter/models/training_draft.dart';
import 'package:app_spotter/models/user.dart';
import 'package:app_spotter/models/workout.dart';
import 'package:app_spotter/providers/auth_provider.dart';
import 'package:app_spotter/screens/training_session_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'set_helpers.dart';

// Al terminar un entreno que venía de una rutina, se pregunta qué pasa con ella (tarjeta #281):
// mantenerla como estaba o guardar en ella los ejercicios que se hicieron.
// La API se sustituye por una falsa que apunta las llamadas y los cuerpos que le mandan.
void main() {
  // La rutina Pierna de la tarjeta: press de banca, sentadilla y peso muerto
  Workout pierna() => Workout(
        id: 'w1',
        name: 'Pierna',
        days: [],
        exercises: [
          WorkoutExercise(exercise: Exercise(id: 'e1', name: 'Press de banca', category: 'CHEST'), sets: 3, reps: 10),
          WorkoutExercise(exercise: Exercise(id: 'e2', name: 'Sentadilla', category: 'LEGS'), sets: 4, reps: 10),
          WorkoutExercise(exercise: Exercise(id: 'e3', name: 'Peso muerto', category: 'BACK'), sets: 3, reps: 8),
        ],
      );

  late List<String> calls;
  late List<Map<String, dynamic>> putBodies;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
    calls = [];
    putBodies = [];
  });

  // La API falsa: guarda cada llamada; el guardado del entreno funciona y el historial viene vacío
  AuthProvider fakeAuth() {
    final auth = AuthProvider(httpRequest: (path, {method = 'GET', body, token}) async {
      calls.add('$method $path');
      if (method == 'PUT') putBodies.add(body!);
      if (path.endsWith('/history')) return {'sessions': <dynamic>[]};
      if (path == '/users/me/sessions' && method == 'POST') return {'session': {'exercises': <dynamic>[]}};
      // El catálogo para el selector de ejercicios del entreno libre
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
    auth.user = User(id: 'u1', name: 'Marta Ruiz', email: 'marta@example.com', role: 'USER');
    auth.token = 'token';
    auth.refreshToken = 'refresh';
    return auth;
  }

  // Abre el entreno desde una pantalla anterior, para que al finalizar pueda volver atrás
  Future<void> open(WidgetTester tester, {Workout? workout, TrainingDraft? draft}) async {
    tester.view.physicalSize = const Size(800, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(ChangeNotifierProvider<AuthProvider>.value(
      value: fakeAuth(),
      child: MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: TextButton(
                onPressed: () => Navigator.of(context).push(MaterialPageRoute(
                  builder: (_) => TrainingSessionScreen(workout: workout, draft: draft),
                )),
                child: const Text('Abrir'),
              ),
            ),
          ),
        ),
      ),
    ));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Abrir'));
    await tester.pumpAndSettle();
  }

  // La tarjeta de un ejercicio
  Finder card(String name) => find.ancestor(of: find.text(name), matching: find.byType(Card)).first;

  // Despliega un ejercicio plegado (solo el que toca se muestra abierto)
  Future<void> expand(WidgetTester tester, String name) async {
    await tester.tap(find.text(name));
    await tester.pumpAndSettle();
  }

  // Finaliza: pulsa Finalizar y guarda desde el resumen
  Future<void> finish(WidgetTester tester) async {
    await tester.tap(find.text('Finalizar'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ver el resumen'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Guardar entreno'));
    await tester.pumpAndSettle();
  }

  testWidgets('al finalizar un entreno de rutina se ve la opción de mantener o guardar la rutina', (tester) async {
    await open(tester, workout: pierna());
    // El press de banca es el que toca y se muestra abierto; basta una serie para poder finalizar
    await tickSet(tester, weight: '60', within: card('Press de banca'));

    await finish(tester);

    expect(find.byType(AlertDialog), findsOneWidget);
    expect(find.text('Mantener la rutina original'), findsOneWidget);
    expect(find.text('Guardar los ejercicios que hice en la rutina'), findsOneWidget);
    // La rutina todavía no se ha tocado: la elección está pendiente
    expect(calls.where((c) => c.startsWith('PUT')), isEmpty);
  });

  testWidgets('al mantener la rutina original no se llama a la API de actualizarla', (tester) async {
    await open(tester, workout: pierna());
    await tickSet(tester, weight: '60', within: card('Press de banca'));

    await finish(tester);
    await tester.tap(find.text('Mantener la rutina original'));
    await tester.pumpAndSettle();

    expect(calls.where((c) => c.startsWith('PUT')), isEmpty);
    // El entreno se guardó igual y la pantalla se cerró
    expect(calls, contains('POST /users/me/sessions'));
    expect(find.byType(TrainingSessionScreen), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('al guardar se mandan a la rutina los ejercicios hechos, en orden y con sus series', (tester) async {
    await open(tester, workout: pierna());
    // Press de banca ×2 y sentadilla ×3; el peso muerto se queda sin hacer
    await tickSet(tester, weight: '60', within: card('Press de banca'));
    await tickSet(tester, weight: '60', within: card('Press de banca'));
    // La sentadilla está plegada: se despliega para poder apuntar sus series
    await expand(tester, 'Sentadilla');
    await tickSet(tester, weight: '80', within: card('Sentadilla'));
    await tickSet(tester, weight: '80', within: card('Sentadilla'));
    await tickSet(tester, weight: '80', within: card('Sentadilla'));

    await finish(tester);
    await tester.tap(find.text('Guardar los ejercicios que hice en la rutina'));
    await tester.pumpAndSettle();

    expect(putBodies, hasLength(1));
    expect(putBodies.single['name'], 'Pierna');
    // Solo los hechos, en el orden del entreno, con las series marcadas y sus repeticiones
    expect(putBodies.single['exercises'], [
      {'exercise': 'e1', 'sets': 2, 'reps': 10},
      {'exercise': 'e2', 'sets': 3, 'reps': 10},
    ]);
    // El entreno no se pierde: primero se guardó y la pantalla se cerró sin errores
    expect(calls, contains('POST /users/me/sessions'));
    expect(find.byType(TrainingSessionScreen), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('si las series llevan distinto número de repeticiones, la rutina guarda las de la última', (tester) async {
    await open(tester, workout: pierna());
    // Sentadilla: se despliega y la primera serie se apunta con 8 repeticiones y la segunda con las 10 previstas
    await expand(tester, 'Sentadilla');
    await tester.enterText(find.descendant(of: card('Sentadilla'), matching: find.byKey(const ValueKey('reps'))).at(0), '8');
    await tickSet(tester, weight: '80', within: card('Sentadilla'));
    await tickSet(tester, weight: '80', within: card('Sentadilla'));

    await finish(tester);
    await tester.tap(find.text('Guardar los ejercicios que hice en la rutina'));
    await tester.pumpAndSettle();

    expect(putBodies.single['exercises'], [
      {'exercise': 'e2', 'sets': 2, 'reps': 10},
    ]);
  });

  testWidgets('guardar deja la rutina con los ejercicios que hizo aunque haya sustituido uno', (tester) async {
    // Un borrador que continúa Pierna: el press de banca se sustituyó por aperturas y el peso muerto no se hizo
    final draft = TrainingDraft(
      userId: 'u1',
      workoutId: 'w1',
      workoutName: 'Pierna',
      startedAt: DateTime.now().subtract(const Duration(minutes: 40)),
      exercises: [
        ActiveExercise(exercise: Exercise(id: 'e9', name: 'Aperturas', category: 'CHEST'), plannedSets: 3, plannedReps: 10)
          ..sets.addAll([ActiveSet(reps: 10, weight: 20), ActiveSet(reps: 10, weight: 20)]),
        ActiveExercise(exercise: Exercise(id: 'e2', name: 'Sentadilla', category: 'LEGS'), plannedSets: 4, plannedReps: 10)
          ..sets.addAll([for (var i = 0; i < 3; i++) ActiveSet(reps: 10, weight: 80)]),
        ActiveExercise(exercise: Exercise(id: 'e3', name: 'Peso muerto', category: 'BACK'), plannedSets: 3, plannedReps: 8),
      ],
    );

    await open(tester, draft: draft);
    await finish(tester);
    await tester.tap(find.text('Guardar los ejercicios que hice en la rutina'));
    await tester.pumpAndSettle();

    expect(putBodies, hasLength(1));
    // Las aperturas ocupan el sitio del press de banca; el peso muerto, que no se hizo, no aparece
    expect(putBodies.single['name'], 'Pierna');
    expect(putBodies.single['exercises'], [
      {'exercise': 'e9', 'sets': 2, 'reps': 10},
      {'exercise': 'e2', 'sets': 3, 'reps': 10},
    ]);
    expect(tester.takeException(), isNull);
  });

  testWidgets('sin rutina (entreno libre) no se pregunta nada al guardar', (tester) async {
    await open(tester);
    // Se añade un ejercicio del catálogo y se apunta una serie
    await tester.tap(find.text('Añadir ejercicio'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Aperturas'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey('reps')).first, '10');
    await tickSet(tester, weight: '20');

    await finish(tester);

    expect(find.byType(AlertDialog), findsNothing);
    expect(calls.where((c) => c.startsWith('PUT')), isEmpty);
    expect(calls, contains('POST /users/me/sessions'));
    expect(find.byType(TrainingSessionScreen), findsNothing);
    expect(tester.takeException(), isNull);
  });
}