// QA #353 (S7): crear una rutina nueva abre el editor de esa rutina (para añadirle ejercicios y días),
// tanto desde Entrenar («Crear la mía») como desde Plan → Rutinas («Nueva rutina» → «Empezar de cero»).
// ignore_for_file: deprecated_member_use

import 'package:app_spotter/models/user.dart';
import 'package:app_spotter/providers/auth_provider.dart';
import 'package:app_spotter/screens/plan_screen.dart';
import 'package:app_spotter/screens/routine_edit_screen.dart';
import 'package:app_spotter/screens/template_picker_screen.dart';
import 'package:app_spotter/screens/training_screen.dart';
import 'package:app_spotter/services/reminder_service.dart';
import 'package:app_spotter/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helper/fake_reminder_notifier.dart';

void main() {
  late List<Map<String, dynamic>> workouts;
  late List<String> posts;

  Map<String, dynamic> workout(String id, String name, {List<String> days = const []}) => {
        '_id': id,
        'name': name,
        'days': days,
        'exercises': [
          {'exercise': {'_id': 'e-$id', 'name': 'Ejercicio $name', 'category': 'LEGS'}, 'sets': 4, 'reps': 10},
        ],
      };

  setUpAll(() async {
    final loader = FontLoader('Hanken Grotesk')..addFont(rootBundle.load('assets/fonts/HankenGrotesk-Regular.ttf'));
    await loader.load();
  });

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    workouts = [];
    posts = [];
  });

  // El nombre que se escriba en el diálogo se crea de verdad (POST /users/me/workouts)
  Map<String, dynamic> http(String path, {String method = 'GET', Map<String, dynamic>? body}) {
    if (method == 'POST' && path == '/users/me/workouts') {
      final name = body!['name'] as String;
      posts.add(name);
      final creada = workout('nuevo', name);
      workouts.add(creada);
      return {'workout': creada};
    }
    if (path.endsWith('/history')) return {'sessions': <dynamic>[]};
    if (path.startsWith('/users/me/sessions/days')) return {'days': <String>[]};
    if (path.startsWith('/users/me/sessions')) return {'sessions': <dynamic>[]};
    if (path.startsWith('/users/me/readiness')) return {'readiness': <String, dynamic>{}};
    final una = RegExp(r'^/users/me/workouts/([^/]+)$').firstMatch(path);
    if (una != null) return {'workout': workouts.firstWhere((w) => w['_id'] == una.group(1))};
    return {'workouts': workouts, 'templates': <dynamic>[]};
  }

  AuthProvider auth() {
    final a = AuthProvider(httpRequest: (path, {method = 'GET', body, token}) async => http(path, method: method, body: body));
    a.user = User(id: 'u1', name: 'Marta', email: 'marta@example.com', role: 'USER');
    a.token = 't';
    a.refreshToken = 'r';
    return a;
  }

  Future<void> openEntrenar(WidgetTester tester) async {
    tester.view.physicalSize = const Size(390, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(ChangeNotifierProvider<AuthProvider>.value(
      value: auth(),
      child: MaterialApp(theme: AppTheme.dark(), home: const TrainingScreen()),
    ));
    await tester.pumpAndSettle();
  }

  Future<void> openPlan(WidgetTester tester) async {
    tester.view.physicalSize = const Size(390, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(ChangeNotifierProvider<AuthProvider>.value(
      value: auth(),
      child: MaterialApp(
        theme: AppTheme.dark(),
        home: Scaffold(body: PlanScreen(reminders: ReminderService(FakeNotifier()))),
      ),
    ));
    await tester.pumpAndSettle();
  }

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  // Escribe el nombre en el diálogo y pulsa «Crear»
  Future<void> crearConNombre(WidgetTester tester, String nombre) async {
    expect(find.byType(AlertDialog), findsOneWidget);
    await tester.enterText(find.descendant(of: find.byType(AlertDialog), matching: find.byType(TextField)), nombre);
    await tester.tap(find.widgetWithText(FilledButton, 'Crear'));
    await tester.pumpAndSettle();
  }

  testWidgets('desde Entrenar, «Crear la mía» abre el editor de la rutina nueva', (tester) async {
    await openEntrenar(tester);

    await tap(tester, find.text('Crear la mía'));
    await crearConNombre(tester, 'Pierna QA');

    expect(posts, ['Pierna QA']);
    expect(find.byType(RoutineEditScreen), findsOneWidget);
    expect(find.widgetWithText(TextFormField, 'Pierna QA'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('desde Plan → Rutinas, «Empezar de cero» abre el editor de la rutina nueva', (tester) async {
    await openPlan(tester);
    await tap(tester, find.byKey(const Key('plan-routines')));
    await tap(tester, find.byKey(const Key('new-routine')));
    await tap(tester, find.text('Empezar de cero'));
    await crearConNombre(tester, 'Pecho QA');

    expect(posts, ['Pecho QA']);
    expect(find.byType(RoutineEditScreen), findsOneWidget);
    expect(find.widgetWithText(TextFormField, 'Pecho QA'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('al volver del editor la rutina nueva se queda en la lista de rutinas', (tester) async {
    await openPlan(tester);
    await tap(tester, find.byKey(const Key('plan-routines')));
    await tap(tester, find.byKey(const Key('new-routine')));
    await tap(tester, find.text('Empezar de cero'));
    await crearConNombre(tester, 'Pecho QA');
    expect(find.byType(RoutineEditScreen), findsOneWidget);

    await tester.pageBack();
    await tester.pumpAndSettle();

    // La rutina está en la rejilla, no se ha perdido al volver
    expect(find.byKey(const Key('routine-Pecho QA')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('partir de una plantilla sigue sin abrir el editor (se avisa y se recarga)', (tester) async {
    await openPlan(tester);
    await tap(tester, find.byKey(const Key('plan-routines')));
    await tap(tester, find.byKey(const Key('new-routine')));
    await tap(tester, find.text('Partir de una plantilla'));

    expect(find.byType(TemplatePickerScreen), findsOneWidget);
    expect(find.byType(RoutineEditScreen), findsNothing);
  });

  testWidgets('en Entrenar, «Ver rutinas hechas» sigue llevando a las plantillas', (tester) async {
    await openEntrenar(tester);

    await tap(tester, find.text('Ver rutinas hechas'));

    expect(find.byType(TemplatePickerScreen), findsOneWidget);
    expect(find.byType(RoutineEditScreen), findsNothing);
  });
}
