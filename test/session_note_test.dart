// Este archivo usa widgets de material.dart, que Flutter 3.50 marca como obsoleto (el mismo aviso que
// tiene el resto de la app). Se silencia aquí para que este test no sume incidencias nuevas.
// ignore_for_file: deprecated_member_use

import 'package:app_spotter/models/progress.dart';
import 'package:app_spotter/models/workout.dart';
import 'package:app_spotter/providers/auth_provider.dart';
import 'package:app_spotter/screens/session_detail_screen.dart';
import 'package:app_spotter/screens/training_session_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_rating_bar/flutter_rating_bar.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

// La nota y las estrellas de un entrenamiento: el modelo, el resumen al finalizar y el detalle.
// La API se sustituye por una función que apunta lo que le mandan.
void main() {
  test('un entrenamiento de la API trae la nota y la valoración, y si no las tiene quedan en null', () {
    final json = {'_id': 's1', 'startedAt': '2026-11-20T18:00:00.000Z', 'exercises': <dynamic>[]};

    final con = TrainingSession.fromJson({...json, 'note': 'Me dolió el hombro', 'rating': 4});
    final sin = TrainingSession.fromJson(json);

    expect(con.note, 'Me dolió el hombro');
    expect(con.rating, 4);
    expect(sin.note, isNull);
    expect(sin.rating, isNull);
  });

  group('detalle', () {
    Widget detail(TrainingSession session) => MaterialApp(home: SessionDetailScreen(session: session, routineName: 'Pierna'));

    TrainingSession session({String? note, int? rating}) => TrainingSession(
          id: 's1',
          workoutId: null,
          startedAt: DateTime(2026, 11, 20),
          exercises: [],
          note: note,
          rating: rating,
        );

    testWidgets('si tiene nota y valoración, se ven', (tester) async {
      await tester.pumpWidget(detail(session(note: 'Me dolió el hombro', rating: 4)));

      expect(find.text('Me dolió el hombro'), findsOneWidget);
      expect(find.byType(RatingBarIndicator), findsOneWidget);
      expect(tester.widget<RatingBarIndicator>(find.byType(RatingBarIndicator)).rating, 4);
    });

    testWidgets('un entrenamiento antiguo no enseña ni nota ni estrellas, sin errores', (tester) async {
      await tester.pumpWidget(detail(session()));

      expect(find.byType(RatingBarIndicator), findsNothing);
      expect(tester.takeException(), isNull);
    });
  });

  group('resumen al finalizar', () {
    late List<Map<String, dynamic>> saved;

    setUp(() {
      SharedPreferences.setMockInitialValues({});
      FlutterSecureStorage.setMockInitialValues({});
      saved = [];
    });

    // Abre el entrenamiento de una rutina y apunta una serie, para poder pulsar Finalizar
    Future<void> openAndDoOneSet(WidgetTester tester) async {
      // Pantalla alta para que el botón Finalizar se vea sin hacer scroll
      tester.view.physicalSize = const Size(800, 3000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      final auth = AuthProvider(
        httpRequest: (path, {method = 'GET', body, token}) async {
          if (method == 'POST') saved.add(body!);
          return {'sessions': <dynamic>[]};
        },
      );
      auth.token = 'token';
      auth.refreshToken = 'refresh';

      final workout = Workout(
        id: 'w1',
        name: 'Pierna',
        days: [],
        exercises: [WorkoutExercise(exercise: Exercise(id: 'e1', name: 'Sentadilla'), sets: 3, reps: 10)],
      );

      await tester.pumpWidget(
        ChangeNotifierProvider<AuthProvider>.value(
          value: auth,
          child: MaterialApp(home: TrainingSessionScreen(workout: workout)),
        ),
      );
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField).last, '60');
      await tester.tap(find.byTooltip('Añadir serie'));
      await tester.pump();

      await tester.tap(find.text('Finalizar'));
      await tester.pumpAndSettle();
    }

    testWidgets('al pulsar Finalizar sale el resumen y se guarda con la nota y las estrellas', (tester) async {
      await openAndDoOneSet(tester);

      expect(find.text('Resumen'), findsOneWidget);

      // La cuarta estrella: el RatingBar reparte las 5 estrellas a lo ancho
      final bar = tester.getRect(find.byType(RatingBar));
      await tester.tapAt(Offset(bar.left + bar.width * 0.7, bar.center.dy));
      await tester.enterText(find.byType(TextField).last, '  Me dolió el hombro  ');
      await tester.tap(find.text('Guardar'));
      await tester.pumpAndSettle();

      expect(saved.length, 1);
      expect(saved.first['note'], 'Me dolió el hombro');
      expect(saved.first['rating'], 4);
    });

    testWidgets('si no escribe nada, se guarda igual que antes: sin nota y sin valoración', (tester) async {
      await openAndDoOneSet(tester);

      await tester.tap(find.text('Guardar'));
      await tester.pumpAndSettle();

      expect(saved.length, 1);
      expect(saved.first.containsKey('note'), isFalse);
      expect(saved.first.containsKey('rating'), isFalse);
    });

    testWidgets('si vuelve atrás desde el resumen, no se guarda nada', (tester) async {
      await openAndDoOneSet(tester);

      await tester.tap(find.text('Volver'));
      await tester.pumpAndSettle();

      expect(saved, isEmpty);
      expect(find.text('Finalizar'), findsOneWidget);
    });
  });
}
