import 'package:app_spotter/models/user.dart';
import 'package:app_spotter/models/workout.dart';
import 'package:app_spotter/providers/auth_provider.dart';
import 'package:app_spotter/screens/template_picker_screen.dart';
import 'package:app_spotter/screens/training_screen.dart';
import 'package:app_spotter/services/http_client.dart';
import 'package:app_spotter/services/training_draft_store.dart';
import 'package:app_spotter/theme/app_theme.dart';
import 'package:app_spotter/widgets/access_field.dart';
import 'package:app_spotter/widgets/plan_week_strip.dart';
import 'package:app_spotter/widgets/home/mood_card.dart';
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'home_helpers.dart';

// La pestaña Entrenar: la tarjeta "Hoy toca", el objetivo de la semana y los próximos entrenos
void main() {
  late List<Map<String, dynamic>> workouts;
  late List<String> trainedDays;
  late int planOpened;
  // Si no es null, la petición de rutinas espera a que se complete
  Completer<void>? gate;
  // true: la petición de rutinas falla
  late bool failWorkouts;

  setUpAll(() async {
    final loader = FontLoader('Hanken Grotesk')..addFont(rootBundle.load('assets/fonts/HankenGrotesk-Regular.ttf'));
    await loader.load();
  });

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    TrainingDraftStore.current.value = null;
    workouts = [];
    trainedDays = [];
    planOpened = 0;
    gate = null;
    failWorkouts = false;
  });

  final now = DateTime.now();
  final todayKey = weekDays[now.weekday - 1].$1;
  final tomorrow = DateTime(now.year, now.month, now.day + 1);
  final tomorrowKey = weekDays[tomorrow.weekday - 1].$1;

  Map<String, dynamic> workout(String id, String name, {List<String> days = const [], int exercises = 1}) => {
        '_id': id,
        'name': name,
        'days': days,
        'exercises': [
          for (var i = 1; i <= exercises; i++)
            {'exercise': {'_id': 'e-$id-$i', 'name': 'Ejercicio $i $name'}, 'sets': 3, 'reps': 10},
        ],
      };

  Future<void> open(WidgetTester tester, {int? weeklyGoal, bool settle = true}) async {
    tester.view.physicalSize = const Size(360, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final auth = AuthProvider(httpRequest: (path, {method = 'GET', body, token}) async {
      if (path.startsWith('/users/me/sessions/days')) return {'days': trainedDays};
      if (gate != null) await gate!.future;
      if (failWorkouts) throw ApiException('No se pudo conectar', 500);
      if (path.startsWith('/users/me/readiness')) return {'readiness': <String, dynamic>{}};
      return {'workouts': workouts, 'sessions': <dynamic>[], 'templates': <dynamic>[]};
    });
    auth.user = User(id: 'u1', name: 'Marta Ruiz', email: 'marta@example.com', role: 'USER', weeklyGoal: weeklyGoal);
    auth.token = 't';
    auth.refreshToken = 'r';

    await tester.pumpWidget(ChangeNotifierProvider<AuthProvider>.value(
      value: auth,
      child: MaterialApp(theme: AppTheme.dark(), home: TrainingScreen(onOpenPlan: () => planOpened++)),
    ));
    if (settle) {
      await tester.pumpAndSettle();
    } else {
      await tester.pump();
    }
  }

  testWidgets('mientras llegan las rutinas no se dice que hoy no toca nada', (tester) async {
    workouts = [workout('2', 'Pierna', days: [todayKey])];
    gate = Completer<void>();

    await open(tester, settle: false);
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text('HOY DESCANSAS'), findsNothing);
    expect(find.text('TU PRIMERA RUTINA'), findsNothing);
    expect(find.byType(CircularProgressIndicator), findsWidgets);
    expect(find.text('Cargando'), findsOneWidget);

    gate!.complete();
    await tester.pumpAndSettle();
    expect(find.text('PIERNA'), findsOneWidget);
  });

  testWidgets('si fallan las rutinas sale el error con Reintentar, y reintentar carga la tarjeta', (tester) async {
    workouts = [workout('2', 'Pierna', days: [todayKey])];
    failWorkouts = true;

    await open(tester);

    expect(find.text('No se pudo conectar'), findsWidgets);
    expect(find.text('No se ha podido cargar'), findsOneWidget);
    expect(find.text('Reintentar'), findsOneWidget);
    expect(find.byType(MoodCard), findsNothing);
    expect(find.text('HOY DESCANSAS'), findsNothing);
    expect(find.text('TU PRIMERA RUTINA'), findsNothing);

    failWorkouts = false;
    await tester.tap(find.text('Reintentar').first);
    await tester.pumpAndSettle();

    expect(find.text('PIERNA'), findsOneWidget);
    expect(find.text('Empezar'), findsOneWidget);
    expect(find.text('Reintentar'), findsNothing);
  });

  testWidgets('con Pierna asignada a hoy sale la tarjeta Hoy toca con un único botón de empezar', (tester) async {
    workouts = [workout('1', 'Pecho'), workout('2', 'Pierna', days: [todayKey], exercises: 5)];

    await open(tester);

    expect(find.text('Hoy toca'), findsOneWidget);
    expect(find.text('PIERNA'), findsOneWidget);
    expect(find.text('15 series, unos 45 min'), findsOneWidget);
    // Los ejercicios con series × repeticiones
    expect(find.text('Ejercicio 5 Pierna'), findsOneWidget);
    expect(find.text('3 × 10'), findsNWidgets(5));
    // Un solo botón para empezar, y la lista de rutinas ya no está aquí
    expect(find.text('Empezar'), findsOneWidget);
    expect(find.text('Nueva rutina'), findsNothing);
    expect(find.text('Pecho'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Empezar Pierna abre el entrenamiento con sus ejercicios', (tester) async {
    workouts = [workout('2', 'Pierna', days: [todayKey])];
    await open(tester);

    await tester.tap(find.text('Empezar'));
    await tester.pumpAndSettle();

    expect(find.byTooltip('Minimizar'), findsOneWidget);
    expect(find.text('EJERCICIO 1 PIERNA'), findsOneWidget);
  });

  testWidgets('sin rutina hoy la tarjeta dice que descansa y deja entrenar igualmente', (tester) async {
    workouts = [workout('1', 'Pecho', days: [tomorrowKey])];

    await open(tester);

    expect(find.text('HOY DESCANSAS'), findsOneWidget);
    expect(find.text('Mañana toca Pecho.'), findsOneWidget);

    await startEmptyWorkout(tester);
    await tester.pumpAndSettle();
    expect(find.byTooltip('Minimizar'), findsOneWidget);
  });

  testWidgets('la cabecera saluda y enseña la fecha, sin repetir el perfil', (tester) async {
    await open(tester);

    expect(find.text('HOLA, MARTA'), findsOneWidget);
    expect(find.text('MR'), findsNothing);
  });

  testWidgets('el objetivo de la semana sale del weeklyGoal y de lo entrenado esta semana', (tester) async {
    trainedDays = [dayKey(now)];

    await open(tester, weeklyGoal: 4);

    expect(find.text('1 de 4 entrenos'), findsOneWidget);
  });

  testWidgets('Cambiar abre dónde se edita el objetivo semanal', (tester) async {
    await open(tester);
    await tester.ensureVisible(find.text('0 de 3 entrenos'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('0 de 3 entrenos'));
    await tester.pumpAndSettle();

    expect(find.widgetWithText(AccessField, 'Entrenos por semana'), findsOneWidget);
  });

  testWidgets('sin rutinas invita a la primera: plantillas, crearla o entrenar sin ella', (tester) async {
    await open(tester);

    expect(find.text('TU PRIMERA RUTINA'), findsOneWidget);
    expect(find.text('Ver rutinas hechas'), findsOneWidget);
    expect(find.text('Entrenar sin rutina'), findsOneWidget);
    expect(find.text('Hoy toca'), findsNothing);

    await tester.tap(find.text('Crear la mía'));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsOneWidget);
  });

  testWidgets('sin días asignados el día de descanso manda a Plan', (tester) async {
    workouts = [workout('1', 'Pecho')];
    await open(tester);

    expect(find.text('No tienes entrenos asignados. Asígnalos en Plan.'), findsOneWidget);
  });

  testWidgets('las secciones son cabeceras y van de lo de hoy a la semana', (tester) async {
    final semantics = tester.ensureSemantics();
    workouts = [workout('2', 'Pierna', days: [todayKey])];
    await open(tester);

    var previous = tester.getTopLeft(find.text('Empezar')).dy;
    for (final title in ['¿Cómo vienes hoy?', 'Tu semana']) {
      await tester.scrollUntilVisible(find.text(title), 100, scrollable: find.byType(Scrollable).first);
      expect(tester.getSemantics(find.text(title)), isSemantics(isHeader: true), reason: title);
      final top = tester.getTopLeft(find.text(title)).dy;
      expect(top, greaterThan(previous - 600), reason: title);
      previous = top;
    }
    semantics.dispose();
  });

  testWidgets('Entrenar otra cosa deja elegir cualquier rutina y la empieza', (tester) async {
    workouts = [workout('1', 'Pecho'), workout('3', 'Vacia', exercises: 0), workout('2', 'Pierna', days: [todayKey])];
    await open(tester);

    await tester.ensureVisible(find.text('Entrenar otra cosa'));
    await tester.tap(find.text('Entrenar otra cosa'));
    await tester.pumpAndSettle();
    // Una rutina sin ejercicios no se puede empezar
    expect(find.text('Sin ejercicios todavía'), findsOneWidget);
    await tester.tap(find.text('Vacia'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Minimizar'), findsNothing);

    await tester.tap(find.text('Pecho'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Minimizar'), findsOneWidget);
    expect(find.text('EJERCICIO 1 PECHO'), findsOneWidget);
  });

  testWidgets('Entrenar otra cosa lleva también a las plantillas', (tester) async {
    workouts = [workout('1', 'Pecho')];
    await open(tester);

    await tester.tap(find.text('Entrenar igualmente'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Una rutina hecha'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byType(TemplatePickerScreen), findsOneWidget);
  });

  for (final empty in [false, true]) {
    testWidgets('con el texto a 1.5x Entrenar no desborda (${empty ? 'sin' : 'con'} rutinas)', (tester) async {
      tester.platformDispatcher.textScaleFactorTestValue = 1.5;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      if (!empty) workouts = [workout('1', 'Día de hombro y brazos', days: [todayKey], exercises: 5), workout('2', 'Pecho', days: [tomorrowKey])];

      await open(tester);

      expect(find.text('HOLA, MARTA'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}
