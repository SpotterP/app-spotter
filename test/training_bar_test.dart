import 'package:app_spotter/models/training.dart';
import 'package:app_spotter/models/training_draft.dart';
import 'package:app_spotter/models/user.dart';
import 'package:app_spotter/models/workout.dart';
import 'package:app_spotter/providers/auth_provider.dart';
import 'package:app_spotter/providers/theme_provider.dart';
import 'package:app_spotter/providers/usage_provider.dart';
import 'package:app_spotter/screens/home_screen.dart';
import 'package:app_spotter/screens/training_screen.dart';
import 'package:app_spotter/services/training_draft_store.dart';
import 'package:app_spotter/widgets/elapsed_time.dart';
import 'package:app_spotter/widgets/session/session_header.dart';
import 'package:app_spotter/theme/app_theme.dart';
import 'package:app_spotter/widgets/training_bar.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'set_helpers.dart';
import 'nav_bar_helpers.dart';
import 'home_helpers.dart';

// El entreno minimizado: la barra de abajo, volver a él, descartarlo y no machacarlo
void main() {
  // En los tests no hay plugin de avisos: se simula uno disponible
  useAvailableRestAlert();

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
    expect(find.descendant(of: find.byType(TrainingBar), matching: find.textContaining('5min')), findsOneWidget);
    expect(find.text('Sentadilla'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('la barra es un botón en vivo, con Volver a la vista y al menos 48 de alto', (tester) async {
    final handle = tester.ensureSemantics();
    await open(tester, saved: draft());

    final node = find.bySemanticsLabel(RegExp('^Entrenamiento en curso'));
    expect(node, findsOneWidget);
    expect(
      tester.getSemantics(node),
      isSemantics(label: 'Entrenamiento en curso. Sentadilla. Volver al entrenamiento', isButton: true, isLiveRegion: true, hasTapAction: true),
    );
    expect(tester.getSize(node).height, greaterThanOrEqualTo(48));

    await tester.tap(find.widgetWithText(FilledButton, 'Volver'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Minimizar'), findsOneWidget);
    handle.dispose();
  });

  testWidgets('en la pantalla principal la barra flota separada de las pestañas, que se anuncian, también con letra 1.5x', (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    tester.platformDispatcher.textScaleFactorTestValue = 1.5;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

    await tester.runAsync(() => TrainingDraftStore.save(draft()));
    // Lo justo para que las cinco pestañas carguen sin datos
    final auth = AuthProvider(httpRequest: (path, {method = 'GET', body, token}) async {
      return switch (path.split('?').first) {
        '/users/me' => {'user': {'_id': 'u1', 'name': 'Marta', 'email': 'marta@example.com', 'role': 'USER'}},
        '/users/me/progress' => {'progress': {'totalSessions': 0, 'trainedDays': <dynamic>[], 'exercises': <dynamic>[]}},
        '/users/me/progress/summary' => {'summary': {'streak': 0, 'records': <dynamic>[], 'weeks': <dynamic>[]}},
        '/users/me/meals' => {'date': '2026-12-05', 'meals': <dynamic>[], 'totalCalories': 0},
        _ => {'sessions': <dynamic>[], 'workouts': <dynamic>[]},
      };
    });
    auth.user = User(id: 'u1', name: 'Marta', email: 'marta@example.com', role: 'USER');
    auth.token = 't';
    auth.refreshToken = 'r';

    await tester.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider<AuthProvider>.value(value: auth),
        ChangeNotifierProvider(create: (_) => ThemeProvider()),
        ChangeNotifierProvider(create: (_) => UsageProvider()),
      ],
      child: MaterialApp(theme: AppTheme.light(), home: const HomeScreen()),
    ));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await tester.pump(const Duration(milliseconds: 500));

    // En Entrenar no sale (ya está "Seguir"): se mira desde Plan
    expect(find.byTooltip('Abrir entrenamiento'), findsNothing);
    await tester.tap(find.byTooltip('Plan: rutinas y calendario'));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(milliseconds: 500));

    final card = find.descendant(of: find.byType(TrainingBar), matching: find.byType(Material)).first;
    final bar = find.byKey(navBarKey);
    expect(tester.getRect(card).bottom, lessThanOrEqualTo(tester.getRect(bar).top - 8));
    expect(tester.getRect(card).left, greaterThanOrEqualTo(12));
    for (final tooltip in [
      'Entrenar: lo que toca hoy',
      'Plan: rutinas y calendario',
      'Progreso: tu evolución y logros',
      'Comidas: calorías y macros del día',
      'Perfil: tu cuenta y ajustes',
    ]) {
      expect(find.byTooltip(tooltip), findsOneWidget, reason: tooltip);
    }
  });

  testWidgets('sin entreno a medias, o si es de otra persona, no hay barra', (tester) async {
    await open(tester, saved: draft(userId: 'u2'));

    expect(find.byTooltip('Abrir entrenamiento'), findsNothing);
  });

  testWidgets('dentro del entreno también se ve cuánto lleva', (tester) async {
    await open(tester, saved: draft());

    await expand(tester);

    expect(find.descendant(of: find.byType(SessionHeader), matching: find.textContaining('5min')), findsOneWidget);
  });

  testWidgets('con la cruz se minimiza y al volver está igual, también lo escrito sin tick', (tester) async {
    await open(tester, saved: draft());
    await expand(tester);
    // Las casillas del panel son las de la serie que toca: la tercera
    await tester.enterText(find.byKey(const ValueKey('kg')), '70');
    await tester.pump();

    await minimize(tester);
    expect(find.text('Tu semana', skipOffstage: false), findsOneWidget);
    await expand(tester);

    expect(tableRows(tester).take(3), ['60x10', '60x10', '70x10']);
    // Lo escrito sigue escrito y las repeticiones siguen en gris, sin escribir
    expect(fieldText(tester, 'kg'), '70');
    expect(fieldText(tester, 'reps'), '');
    expect(find.byTooltip('Serie hecha'), findsNWidgets(2));
  });

  testWidgets('el descanso sigue en marcha después de minimizar', (tester) async {
    await open(tester, saved: draft());
    await expand(tester);
    await tickSet(tester);
    expect(find.text('DESCANSA'), findsOneWidget);

    await minimize(tester);
    await expand(tester);

    expect(find.text('DESCANSA'), findsOneWidget);
    await tester.tap(find.text('Saltar'));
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

    await startEmptyWorkout(tester);
    await tester.pumpAndSettle();
    expect(find.text('Ya tienes un entrenamiento en curso'), findsOneWidget);

    await tester.tap(find.text('Continuar'));
    await tester.pumpAndSettle();

    expect(tableRows(tester).take(2), ['60x10', '60x10']);
  });

  testWidgets('también se puede descartar y empezar otro', (tester) async {
    await open(tester, saved: draft());

    await startEmptyWorkout(tester);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Descartar y empezar otro'));
    await tester.pumpAndSettle();

    expect(find.text('Entrenamiento libre'), findsOneWidget);
    expect(await tester.runAsync(() => TrainingDraftStore.load('u1')), isNull);
  });
}
