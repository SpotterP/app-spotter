import 'package:app_spotter/models/progress.dart';
import 'package:app_spotter/models/training.dart';
import 'package:app_spotter/models/training_draft.dart';
import 'package:app_spotter/models/user.dart';
import 'package:app_spotter/models/workout.dart';
import 'package:app_spotter/providers/auth_provider.dart';
import 'package:app_spotter/screens/session_detail_screen.dart';
import 'package:app_spotter/services/http_client.dart';
import 'package:app_spotter/services/training_draft_store.dart';
import 'package:app_spotter/services/workout_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'set_helpers.dart';

// Repetir un entrenamiento pasado: los mismos ejercicios y series, vacíos para apuntar (issue #373)
void main() {
  useAvailableRestAlert();

  // El catálogo, por id. Los que no están, la API contesta 404
  const catalog = {'e1': 'Sentadilla', 'e2': 'Prensa'};

  AuthProvider auth({Set<String>? available}) => AuthProvider(
        httpRequest: (path, {method = 'GET', body, token}) async {
          final keep = available ?? catalog.keys.toSet();
          if (path.startsWith('/exercises/')) {
            final id = path.split('/').last;
            if (!keep.contains(id)) throw ApiException('not found', 404);
            return {
              'exercise': {'_id': id, 'name': catalog[id], 'category': 'LEGS', 'equipment': 'barbell'},
            };
          }
          return <String, dynamic>{'sessions': <dynamic>[]};
        },
      );

  // Ayer: Pierna con sentadilla 4×10 (y su calentamiento) y prensa 3×8
  TrainingSession yesterday() => TrainingSession(
        id: 's1',
        workoutId: 'w1',
        startedAt: DateTime(2026, 12, 30, 18),
        finishedAt: DateTime(2026, 12, 30, 19),
        exercises: [
          SessionExercise(id: 'e1', name: 'Sentadilla', category: 'LEGS', sets: [
            SessionSet(reps: 10, weight: 40, type: 'WARMUP'),
            SessionSet(reps: 10, weight: 80),
            SessionSet(reps: 10, weight: 80),
            SessionSet(reps: 10, weight: 80),
            SessionSet(reps: 10, weight: 80),
          ]),
          SessionExercise(id: 'e2', name: 'Prensa', category: 'LEGS', sets: [
            SessionSet(reps: 8, weight: 100),
            SessionSet(reps: 8, weight: 100),
            SessionSet(reps: 8, weight: 100),
          ]),
        ],
      );

  group('lo que se repite', () {
    test('los mismos ejercicios, con sus series de trabajo previstas y vacíos de series hechas', () async {
      final repeat = await WorkoutService.repeatSession(auth(), yesterday());

      expect(repeat.missing, isEmpty);
      expect(repeat.exercises.map((e) => e.exercise.name), ['Sentadilla', 'Prensa']);
      // El calentamiento no se repite: 4 series de sentadilla y no 5
      expect(repeat.exercises.map((e) => e.plannedSets), [4, 3]);
      expect(repeat.exercises.map((e) => e.plannedReps), [10, 8]);
      expect(repeat.exercises.expand((e) => e.sets), isEmpty);
      // El ejercicio sale del catálogo, con su material
      expect(repeat.exercises.first.exercise.equipment, 'barbell');
    });

    test('un ejercicio que ya no está en el catálogo no se repite y se avisa por su nombre', () async {
      final repeat = await WorkoutService.repeatSession(auth(available: {'e2'}), yesterday());

      expect(repeat.exercises.map((e) => e.exercise.name), ['Prensa']);
      expect(repeat.missing, ['Sentadilla']);
    });

    test('sin conexión no se empieza a medias: el fallo se lanza', () async {
      final offline = AuthProvider(httpRequest: (path, {method = 'GET', body, token}) async => throw ApiException('sin conexión', 0));

      expect(() => WorkoutService.repeatSession(offline, yesterday()), throwsA(isA<ApiException>()));
    });
  });

  group('el entreno repetido', () {
    setUp(() {
      SharedPreferences.setMockInitialValues({});
      FlutterSecureStorage.setMockInitialValues({});
      TrainingDraftStore.current.value = null;
    });

    Future<void> open(WidgetTester tester, {AuthProvider? provider, TrainingSession? session}) async {
      tester.view.physicalSize = const Size(400, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      final authProvider = provider ?? auth();
      authProvider.token = 't';
      authProvider.refreshToken = 'r';

      await tester.pumpWidget(ChangeNotifierProvider<AuthProvider>.value(
        value: authProvider,
        child: MaterialApp(home: SessionDetailScreen(session: session ?? yesterday(), routineName: 'Pierna')),
      ));
      await tester.pumpAndSettle();
    }

    Future<void> chooseRepeat(WidgetTester tester) async {
      await tester.tap(find.byTooltip('Opciones del entreno'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Repetir este entreno'));
      await tester.pumpAndSettle();
    }

    testWidgets('empieza en blanco, con las series previstas de ayer', (tester) async {
      await open(tester);
      await chooseRepeat(tester);

      // Se abre el entreno, en el primer ejercicio de ayer
      expect(viewedExercise(tester), 'SENTADILLA');
      // Sus 4 series de trabajo, ninguna hecha (y sin la de calentamiento)
      expect(find.byTooltip('Serie hecha'), findsNWidgets(4));
      expect(tableRows(tester), ['–x10', '–x10', '–x10', '–x10']);
    });

    testWidgets('un ejercicio que ya no existe se queda fuera y se avisa', (tester) async {
      await open(tester, provider: auth(available: {'e2'}));
      await chooseRepeat(tester);

      expect(find.textContaining('No se ha podido añadir Sentadilla'), findsOneWidget);
      expect(viewedExercise(tester), 'PRENSA');
    });

    testWidgets('con un entreno a medias pregunta: seguir con el que había', (tester) async {
      final halfway = TrainingDraft(
        userId: 'u1',
        workoutId: null,
        workoutName: null,
        startedAt: DateTime(2027, 1, 2, 17),
        exercises: [ActiveExercise(exercise: Exercise(id: 'e9', name: 'Remo'), plannedSets: 3, plannedReps: 10)],
      );
      final provider = auth();
      provider.user = User(id: 'u1', name: 'Marta', email: 'marta@example.com', role: 'USER');
      await tester.runAsync(() => TrainingDraftStore.save(halfway));

      await open(tester, provider: provider);
      await chooseRepeat(tester);

      expect(find.text('Ya tienes un entrenamiento en curso'), findsOneWidget);
      await tester.tap(find.text('Continuar'));
      await tester.pumpAndSettle();

      // Se sigue con el que estaba a medias, no con el repetido
      expect(viewedExercise(tester), 'REMO');
      expect(await tester.runAsync(() => TrainingDraftStore.load('u1')), isNotNull);
    });

    testWidgets('con un entreno a medias pregunta: descartarlo y empezar el repetido', (tester) async {
      final halfway = TrainingDraft(
        userId: 'u1',
        workoutId: null,
        workoutName: null,
        startedAt: DateTime(2027, 1, 2, 17),
        exercises: [ActiveExercise(exercise: Exercise(id: 'e9', name: 'Remo'), plannedSets: 3, plannedReps: 10)],
      );
      final provider = auth();
      provider.user = User(id: 'u1', name: 'Marta', email: 'marta@example.com', role: 'USER');
      await tester.runAsync(() => TrainingDraftStore.save(halfway));

      await open(tester, provider: provider);
      await chooseRepeat(tester);

      await tester.tap(find.text('Descartar y empezar otro'));
      await tester.pumpAndSettle();

      expect(viewedExercise(tester), 'SENTADILLA');
      expect(await tester.runAsync(() => TrainingDraftStore.load('u1')), isNull);
    });
  });
}
