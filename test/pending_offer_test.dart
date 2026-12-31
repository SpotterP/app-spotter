// Este archivo usa widgets de material.dart, que Flutter 3.50 marca como obsoleto (el mismo aviso que
// tiene el resto de la app). Se silencia aquí para que este test no sume incidencias nuevas.
// ignore_for_file: deprecated_member_use

import 'package:app_spotter/models/pending_session.dart';
import 'package:app_spotter/models/training.dart';
import 'package:app_spotter/models/user.dart';
import 'package:app_spotter/models/workout.dart';
import 'package:app_spotter/providers/auth_provider.dart';
import 'package:app_spotter/screens/training_screen.dart';
import 'package:app_spotter/services/http_client.dart';
import 'package:app_spotter/services/pending_session_store.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

// La pestaña Entrenar sube sola los entrenos que quedaron pendientes por no tener red, y enseña cómo van
void main() {
  late List<String> posted;
  // Qué pasa con las peticiones: null va bien; si no, el error que lanzan
  ApiException? failure;
  // El error que da solo el guardado (POST), como un 422: la consulta previa de los entrenos va bien
  ApiException? postFailure;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    posted = [];
    failure = null;
    postFailure = null;
  });

  PendingSession pending({String? error}) {
    final squat = ActiveExercise(exercise: Exercise(id: 'e1', name: 'Sentadilla'), plannedSets: 4, plannedReps: 10);
    squat.sets.add(ActiveSet(reps: 10, weight: 60));
    return PendingSession(
      userId: 'u1',
      workoutId: 'w1',
      workoutName: 'Pierna',
      startedAt: DateTime(2026, 12, 5, 17),
      finishedAt: DateTime(2026, 12, 5, 18),
      exercises: [squat],
      error: error,
    );
  }

  // Deja correr lo que se lee del disco (fuera del reloj falso del test) y repinta
  Future<void> settle(WidgetTester tester) async {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await tester.pumpAndSettle();
  }

  Future<void> open(WidgetTester tester, {PendingSession? saved}) async {
    tester.view.physicalSize = const Size(800, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    if (saved != null) await tester.runAsync(() => PendingSessionStore.add(saved));

    final auth = AuthProvider(
      httpRequest: (path, {method = 'GET', body, token}) async {
        if (failure != null) throw failure!;
        if (method == 'POST' && postFailure != null) throw postFailure!;
        if (method == 'POST') posted.add(body!['startedAt'] as String);
        return {'workouts': <dynamic>[], 'sessions': <dynamic>[], 'pagination': {'page': 1, 'limit': 100, 'total': 0, 'totalPages': 1, 'hasNextPage': false}};
      },
    );
    auth.user = User(id: 'u1', name: 'Marta', email: 'marta@example.com', role: 'USER');
    auth.token = 't';
    auth.refreshToken = 'r';

    await tester.pumpWidget(ChangeNotifierProvider<AuthProvider>.value(value: auth, child: const MaterialApp(home: Scaffold(body: TrainingScreen()))));
    await settle(tester);
  }

  // Quita la pantalla para que el temporizador de reintento se cancele antes de acabar el test
  Future<void> close(WidgetTester tester) => tester.pumpWidget(const SizedBox());

  testWidgets('vuelve la red: al abrir Entrenar el pendiente se sube y desaparece', (tester) async {
    await open(tester, saved: pending());

    expect(posted.length, 1);
    expect(find.text('Entrenamiento subido'), findsOneWidget);
    expect(find.text('Entrenamiento pendiente de subir'), findsNothing);
    expect(await tester.runAsync(() => PendingSessionStore.list('u1')), isEmpty);
    await close(tester);
  });

  testWidgets('sin red sale como pendiente de subir, con su rutina y su hora', (tester) async {
    failure = ApiException('No se puede conectar', 0);
    await open(tester, saved: pending());

    expect(find.text('Entrenamiento pendiente de subir'), findsOneWidget);
    expect(find.textContaining('Pierna'), findsOneWidget);
    expect(find.text('Se subirá cuando vuelva la red'), findsOneWidget);
    expect(posted, isEmpty);
    await close(tester);
  });

  testWidgets('sin red, a los 30 segundos lo reintenta y cuando hay red se sube', (tester) async {
    failure = ApiException('No se puede conectar', 0);
    await open(tester, saved: pending());
    expect(find.text('Entrenamiento pendiente de subir'), findsOneWidget);

    failure = null;
    await tester.pump(const Duration(seconds: 30));
    await settle(tester);

    expect(posted.length, 1);
    expect(find.text('Entrenamiento pendiente de subir'), findsNothing);
    await close(tester);
  });

  testWidgets('Subir ahora lo intenta sin esperar', (tester) async {
    failure = ApiException('No se puede conectar', 0);
    await open(tester, saved: pending());

    failure = null;
    await tester.tap(find.text('Subir ahora'));
    await settle(tester);

    expect(posted.length, 1);
    await close(tester);
  });

  testWidgets('el servidor lo rechaza: sale el motivo, no se reintenta solo y se puede descartar', (tester) async {
    postFailure = ApiException('level debe ser menor o igual a 5', 422);
    await open(tester, saved: pending());

    expect(find.text('Entrenamiento rechazado por el servidor'), findsOneWidget);
    expect(find.text('level debe ser menor o igual a 5'), findsOneWidget);

    await tester.tap(find.text('Descartar'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Descartar').last);
    await settle(tester);

    expect(find.text('Entrenamiento rechazado por el servidor'), findsNothing);
    expect(await tester.runAsync(() => PendingSessionStore.list('u1')), isEmpty);
    await close(tester);
  });

  testWidgets('un rechazado se puede reintentar y, si ya vale, se sube', (tester) async {
    postFailure = ApiException('dato incorrecto', 422);
    await open(tester, saved: pending());

    postFailure = null;
    await tester.tap(find.text('Reintentar'));
    await settle(tester);

    expect(posted.length, 1);
    expect(find.text('Entrenamiento rechazado por el servidor'), findsNothing);
    await close(tester);
  });

  testWidgets('sin pendientes no sale ningún aviso', (tester) async {
    await open(tester);

    expect(find.textContaining('pendiente'), findsNothing);
    expect(find.text('Tu semana', skipOffstage: false), findsOneWidget);
    await close(tester);
  });
}
