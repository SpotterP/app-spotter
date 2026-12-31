// Este archivo usa widgets de material.dart, que Flutter marca como obsoleto (el mismo aviso que
// tiene el resto de la app). Se silencia aquí para que este test no sume incidencias nuevas.
// ignore_for_file: deprecated_member_use

import 'package:app_spotter/models/user.dart';
import 'package:app_spotter/providers/auth_provider.dart';
import 'package:app_spotter/screens/plan_screen.dart';
import 'package:app_spotter/screens/routine_edit_screen.dart';
import 'package:app_spotter/services/reminder_service.dart';
import 'package:app_spotter/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helper/fake_reminder_notifier.dart';

// Tarjeta #271: tocar una rutina de la lista de Plan abre su edición en un solo clic,
// y lo editado se queda en la rutina.
void main() {
  late List<Map<String, dynamic>> workouts;
  late List<String> called;
  late List<Map<String, dynamic>> puts;

  Map<String, dynamic> workout(String id, String name, String category) => {
        '_id': id,
        'name': name,
        'days': <String>[],
        'exercises': [
          {'exercise': {'_id': 'e-$id', 'name': 'Ejercicio $name', 'category': category}, 'sets': 4, 'reps': 10},
        ],
      };

  // La tipografía de verdad de la app: con la de los tests (Ahem) las letras miden otra cosa
  setUpAll(() async {
    final loader = FontLoader('Hanken Grotesk')..addFont(rootBundle.load('assets/fonts/HankenGrotesk-Regular.ttf'));
    await loader.load();
  });

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    called = [];
    puts = [];
    workouts = [workout('1', 'Pierna', 'LEGS'), workout('2', 'Torso', 'CHEST')];
  });

  Future<void> open(WidgetTester tester) async {
    tester.view.physicalSize = const Size(360, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final auth = AuthProvider(httpRequest: (path, {method = 'GET', body, token}) async {
      called.add('$method $path');
      if (method == 'PUT') {
        puts.add(Map<String, dynamic>.from(body! as Map));
        final id = path.split('/').last;
        final w = workouts.firstWhere((w) => w['_id'] == id);
        // La edición manda el nombre y los ejercicios; asignar un día manda solo los días
        if (body.containsKey('name')) w['name'] = body['name'];
        if (body.containsKey('days')) w['days'] = List<String>.from(body['days'] as List);
        return <String, dynamic>{};
      }
      // GET de una rutina suelta (la pide la pantalla de edición)
      final one = RegExp(r'^/users/me/workouts/([^/]+)$').firstMatch(path);
      if (one != null) {
        return {'workout': workouts.firstWhere((w) => w['_id'] == one.group(1))};
      }
      return {
        'workouts': workouts,
        'workout': workouts.isEmpty ? null : workouts.first,
        'days': <String>[],
        'sessions': <dynamic>[],
      };
    });
    auth.user = User(id: 'u1', name: 'Marta', email: 'marta@example.com', role: 'USER');
    auth.token = 't';
    auth.refreshToken = 'r';

    await tester.pumpWidget(ChangeNotifierProvider<AuthProvider>.value(
      value: auth,
      child: MaterialApp(
        theme: AppTheme.dark(),
        home: Scaffold(body: PlanScreen(reminders: ReminderService(FakeNotifier()))),
      ),
    ));
    await tester.pumpAndSettle();
  }

  testWidgets('tocar una rutina de la lista entra directo en su edición, sin segundo clic', (tester) async {
    await open(tester);

    await tester.tap(find.text('PIERNA'));
    await tester.pumpAndSettle();

    // Con un solo toque ya se está dentro de la edición de esa rutina
    expect(find.byType(RoutineEditScreen), findsOneWidget);
    expect(find.text('Editar rutina'), findsOneWidget);
    expect(find.widgetWithText(TextFormField, 'Pierna'), findsOneWidget);
    expect(called, contains('GET /users/me/workouts/1'));
  });

  testWidgets('desde la lista con varias rutinas, tocar una abre la edición de esa rutina', (tester) async {
    await open(tester);
    expect(find.text('TUS RUTINAS'), findsOneWidget);

    await tester.tap(find.text('TORSO'));
    await tester.pumpAndSettle();

    expect(find.byType(RoutineEditScreen), findsOneWidget);
    expect(find.widgetWithText(TextFormField, 'Torso'), findsOneWidget);
    expect(called, contains('GET /users/me/workouts/2'));
  });

  testWidgets('guardar actualiza la rutina y al tocarla de nuevo se vuelve a abrir su edición', (tester) async {
    await open(tester);

    await tester.tap(find.text('PIERNA'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextFormField), 'Pierna nueva');
    await tester.tap(find.text('Guardar cambios'));
    await tester.pumpAndSettle();

    // La rutina se actualiza con lo editado
    expect(puts.single['name'], 'Pierna nueva');
    expect(called, contains('PUT /users/me/workouts/1'));

    // Volver a la lista
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('PIERNA NUEVA'), findsOneWidget);

    // Al tocarla de nuevo entra otra vez en su edición, con lo guardado
    await tester.tap(find.text('PIERNA NUEVA'));
    await tester.pumpAndSettle();
    expect(find.byType(RoutineEditScreen), findsOneWidget);
    expect(find.widgetWithText(TextFormField, 'Pierna nueva'), findsOneWidget);
  });

  // PRESERVE: el cambio toca la tarjeta de la lista; empezar, editar y borrar siguen accesibles
  testWidgets('siguen accesibles empezar, editar y borrar desde la tarjeta', (tester) async {
    await open(tester);

    // El botón de empezar sigue ahí en cada tarjeta y activo
    expect(find.byTooltip('Empezar rutina'), findsNWidgets(2));
    expect(
      tester.widget<IconButton>(find.ancestor(of: find.byTooltip('Empezar rutina'), matching: find.bySubtype<IconButton>()).first).onPressed,
      isNotNull,
    );

    // El lápiz sigue abriendo el menú con Editar y Borrar
    await tester.tap(find.byTooltip('Opciones de la rutina').first);
    await tester.pumpAndSettle();
    expect(find.text('Editar'), findsOneWidget);
    expect(find.text('Borrar'), findsOneWidget);

    // Y Borrar sigue pidiendo confirmación
    await tester.tap(find.text('Borrar'));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsOneWidget);
  });
}