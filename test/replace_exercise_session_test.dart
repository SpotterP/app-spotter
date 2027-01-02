// ignore_for_file: deprecated_member_use

import 'package:app_spotter/models/user.dart';
import 'package:app_spotter/models/workout.dart';
import 'package:app_spotter/providers/auth_provider.dart';
import 'package:app_spotter/screens/training_session_screen.dart';
import 'package:app_spotter/services/training_draft_store.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'set_helpers.dart';

// Escenarios de la tarjeta #369: sustituir un ejercicio por otro durante el entreno en curso
void main() {
  useAvailableRestAlert();

  Workout pierna() => Workout(
        id: 'w1',
        name: 'Pierna',
        days: [],
        exercises: [
          WorkoutExercise(exercise: Exercise(id: 'e1', name: 'Sentadilla', category: 'LEGS'), sets: 3, reps: 10),
          WorkoutExercise(exercise: Exercise(id: 'e2', name: 'Peso muerto', category: 'BACK'), sets: 3, reps: 8),
          WorkoutExercise(exercise: Exercise(id: 'e3', name: 'Zancadas', category: 'LEGS'), sets: 2, reps: 12),
        ],
      );

  // El catálogo falso: lo que devuelve GET /exercises
  final catalog = [
    {'_id': 'e9', 'name': 'Prensa', 'category': 'LEGS'},
  ];

  AuthProvider loggedIn() {
    final auth = AuthProvider(httpRequest: (path, {method = 'GET', body, token}) async {
      if (path.startsWith('/exercises')) {
        return {
          'exercises': catalog,
          'pagination': {'page': 1, 'limit': 20, 'total': catalog.length, 'hasNextPage': false},
        };
      }
      return {'sessions': <dynamic>[], 'workouts': <dynamic>[]};
    });
    auth.user = User(id: 'u1', name: 'Marta', email: 'marta@example.com', role: 'USER');
    auth.token = 't';
    auth.refreshToken = 'r';
    return auth;
  }

  Future<void> open(WidgetTester tester, {Workout? workout, AuthProvider? auth, dynamic draft}) async {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
    tester.view.physicalSize = const Size(800, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      ChangeNotifierProvider<AuthProvider>.value(
        value: auth ?? loggedIn(),
        child: MaterialApp(home: TrainingSessionScreen(workout: workout, draft: draft)),
      ),
    );
    await tester.pumpAndSettle();
  }

  // Abre las opciones del ejercicio, elige «Sustituir ejercicio» y, si se pide, toca el ejercicio del selector
  Future<void> replace(WidgetTester tester, String name, {String? pick}) async {
    await showExercise(tester, name);
    await tapShown(tester, find.byTooltip('Opciones del ejercicio'));
    await tapShown(tester, inSheet('Sustituir ejercicio'));
    if (pick != null) await tapShown(tester, find.byKey(Key('exercise-$pick')));
  }

  Future<void> close(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump();
  }

  testWidgets('sustituir el ejercicio del medio lo cambia en su sitio sin tocar los demás', (tester) async {
    await open(tester, workout: pierna());
    await tickSet(tester, weight: '60');

    await replace(tester, 'Peso muerto', pick: 'e9');

    expect(find.text('Peso muerto sustituido por Prensa'), findsOneWidget);
    expect(viewedExercise(tester), 'PRENSA');

    await tapShown(tester, find.byTooltip('Todos los ejercicios'));
    final names = ['Sentadilla', 'Prensa', 'Zancadas'];
    final tops = [for (final n in names) tester.getTopLeft(inSheet(n)).dy];
    expect(tops[0] < tops[1] && tops[1] < tops[2], isTrue);
    expect(inSheet('Peso muerto'), findsNothing);
    // Mantiene las series previstas y la serie ya hecha de Sentadilla
    expect(find.bySemanticsLabel('Sentadilla, 1 de 3 series'), findsOneWidget);
    expect(find.bySemanticsLabel('Prensa, 0 de 3 series'), findsOneWidget);

    await close(tester);
  });

  testWidgets('«Deshacer» devuelve el ejercicio original a su sitio', (tester) async {
    await open(tester, workout: pierna());

    await replace(tester, 'Peso muerto', pick: 'e9');
    await tapShown(tester, find.text('Deshacer'));

    expect(viewedExercise(tester), 'PESO MUERTO');
    await tapShown(tester, find.byTooltip('Todos los ejercicios'));
    final tops = [for (final n in ['Sentadilla', 'Peso muerto', 'Zancadas']) tester.getTopLeft(inSheet(n)).dy];
    expect(tops[0] < tops[1] && tops[1] < tops[2], isTrue);
    expect(inSheet('Prensa'), findsNothing);

    await close(tester);
  });

  testWidgets('cancelar el selector deja el ejercicio como estaba', (tester) async {
    await open(tester, workout: pierna());

    await replace(tester, 'Peso muerto');
    expect(find.text('Añadir ejercicio'), findsWidgets);
    await tester.pageBack();
    await tester.pumpAndSettle();

    expect(viewedExercise(tester), 'PESO MUERTO');
    expect(find.textContaining('sustituido'), findsNothing);
    expect(find.bySemanticsLabel('Prensa, 0 de 3 series'), findsNothing);

    await close(tester);
  });

  testWidgets('el entreno guarda el ejercicio nuevo y al volver a abrirlo sale en su sitio', (tester) async {
    await open(tester, workout: pierna());
    await replace(tester, 'Peso muerto', pick: 'e9');

    final draft = await tester.runAsync(() => TrainingDraftStore.load('u1'));
    expect(draft, isNotNull);
    expect(draft!.exercises.map((e) => e.exercise.name), ['Sentadilla', 'Prensa', 'Zancadas']);
    expect(draft.exercises[1].plannedSets, 3);

    await close(tester);
    await open(tester, draft: draft);
    await tapShown(tester, find.byTooltip('Todos los ejercicios'));
    final tops = [for (final n in ['Sentadilla', 'Prensa', 'Zancadas']) tester.getTopLeft(inSheet(n)).dy];
    expect(tops[0] < tops[1] && tops[1] < tops[2], isTrue);
    expect(inSheet('Peso muerto'), findsNothing);

    await close(tester);
  });

  testWidgets('mantiene la superserie y no arrastra la altura de máquina del ejercicio anterior', (tester) async {
    final conSuperserie = Workout(
      id: 'w2',
      name: 'Brazos',
      days: [],
      exercises: [
        WorkoutExercise(exercise: Exercise(id: 'e1', name: 'Sentadilla', category: 'LEGS'), sets: 3, reps: 10, supersetGroup: 1),
        WorkoutExercise(exercise: Exercise(id: 'e2', name: 'Peso muerto', category: 'BACK'), sets: 3, reps: 8, supersetGroup: 1),
      ],
    );
    await open(tester, workout: conSuperserie);

    // Anotamos una altura en Peso muerto antes de sustituirlo
    await showExercise(tester, 'Peso muerto');
    await tapShown(tester, find.byTooltip('Opciones del ejercicio'));
    await tapShown(tester, find.byKey(const ValueKey('machine-height-e2')));
    await tester.enterText(find.byType(TextField).last, '7');
    await tapShown(tester, find.text('Guardar'));
    await tester.pumpAndSettle();
    // La hoja de opciones sigue abierta tras guardar la altura: sustituimos desde ahí
    await tapShown(tester, inSheet('Sustituir ejercicio'));
    await tapShown(tester, find.byKey(const Key('exercise-e9')));

    final draft = await tester.runAsync(() => TrainingDraftStore.load('u1'));
    expect(draft, isNotNull);
    expect(draft!.exercises[1].exercise.name, 'Prensa');
    expect(draft.exercises[1].supersetGroup, 1);
    expect(draft.exercises[1].height, isNull);

    await close(tester);
  });
}
