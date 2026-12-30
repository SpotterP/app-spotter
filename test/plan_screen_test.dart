// Este archivo usa widgets de material.dart, que Flutter marca como obsoleto (el mismo aviso que
// tiene el resto de la app). Se silencia aquí para que este test no sume incidencias nuevas.
// ignore_for_file: deprecated_member_use

import 'package:app_spotter/models/user.dart';
import 'package:app_spotter/models/workout.dart';
import 'package:app_spotter/providers/auth_provider.dart';
import 'package:app_spotter/screens/plan_screen.dart';
import 'package:app_spotter/services/http_client.dart';
import 'package:app_spotter/services/reminder_service.dart';
import 'package:app_spotter/theme/app_colors.dart';
import 'package:app_spotter/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helper/fake_reminder_notifier.dart';

// Plan, vista Semana: la tira de los siete días y las rutinas con sus días asignados
void main() {
  late List<Map<String, dynamic>> workouts;
  late Set<String> trained;
  late List<String> called;
  late List<Object?> puts;
  late bool failing;

  Map<String, dynamic> workout(String id, String name, String category) => {
        '_id': id,
        'name': name,
        'days': <String>[],
        'exercises': [
          {'exercise': {'_id': 'e-$id', 'name': 'Ejercicio $name', 'category': category}, 'sets': 4, 'reps': 10},
          {'exercise': {'_id': 'f-$id', 'name': 'Otro $name', 'category': category}, 'sets': 3, 'reps': 12},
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
    failing = false;
    trained = {};
    workouts = [workout('1', 'Pierna', 'LEGS'), workout('2', 'Torso', 'CHEST')];
  });

  // El lunes de esta semana y la fecha AAAA-MM-DD de un día
  DateTime monday() {
    final now = DateTime.now();
    return DateTime(now.year, now.month, now.day - (now.weekday - 1));
  }

  String dateKey(DateTime d) => '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  Future<void> open(WidgetTester tester) async {
    tester.view.physicalSize = const Size(360, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final auth = AuthProvider(httpRequest: (path, {method = 'GET', body, token}) async {
      called.add('$method $path');
      if (failing && path == '/users/me/workouts') throw ApiException('No se pudo conectar', 500);
      if (method == 'PUT') {
        puts.add(body!['days']);
        final id = path.split('/').last;
        final w = workouts.firstWhere((w) => w['_id'] == id);
        w['days'] = List<String>.from(body['days'] as List);
      }
      return {'workouts': workouts, 'workout': workouts.isEmpty ? null : workouts.first, 'days': trained.toList(), 'sessions': <dynamic>[]};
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

  Finder inStrip(String day, Finder what) => find.descendant(of: find.byKey(Key('strip-$day')), matching: what);

  testWidgets('la tira enseña los siete días, la rutina de cada uno, los hechos con check y hoy destacado', (tester) async {
    final today = weekDays[DateTime.now().weekday - 1].$1;
    final doneIndex = DateTime.now().weekday == 1 ? 1 : 0;
    final done = weekDays[doneIndex].$1;
    workouts[0]['days'] = [done];
    trained = {dateKey(monday().add(Duration(days: doneIndex)))};

    await open(tester);

    expect(find.text('PLAN'), findsOneWidget);
    for (final (key, _) in weekDays) {
      expect(find.byKey(Key('strip-$key')), findsOneWidget);
    }
    // El día hecho enseña su rutina y un check; los demás, Descanso
    expect(inStrip(done, find.text('Pierna')), findsOneWidget);
    expect(inStrip(done, find.byIcon(Icons.check)), findsOneWidget);
    expect(inStrip(today, find.text('Descanso')), findsOneWidget);
    expect(find.byIcon(Icons.check), findsOneWidget);
    expect(find.text('1 de 1 hechos'), findsOneWidget);

    // Hoy lleva el borde amarillo (la ficha es un AnimatedContainer, no un Container plano)
    final box = tester.widget<AnimatedContainer>(find.byKey(Key('strip-$today'))).decoration as BoxDecoration;
    expect(box.border!.top.color, AppColors.spot);
    expect(tester.takeException(), isNull);
  });

  testWidgets('sin rutinas sale el estado vacío con Nueva rutina y Desde plantilla, sin el botón de abajo repetido', (tester) async {
    workouts = [];
    await open(tester);

    expect(find.text('Aún no tienes rutinas'), findsOneWidget);
    expect(find.text('Crea la primera o copia una plantilla.'), findsOneWidget);
    expect(find.text('Desde plantilla'), findsOneWidget);
    expect(find.text('Nueva rutina'), findsOneWidget);

    await tester.tap(find.text('Nueva rutina'));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsOneWidget);
  });

  testWidgets('si fallan las rutinas sale el error con Reintentar, y reintentar las carga', (tester) async {
    failing = true;
    await open(tester);

    expect(find.text('No se ha podido cargar'), findsOneWidget);
    expect(find.text('No se pudo conectar'), findsOneWidget);

    failing = false;
    await tester.tap(find.text('Reintentar'));
    await tester.pumpAndSettle();

    expect(find.text('No se ha podido cargar'), findsNothing);
    expect(find.text('PIERNA'), findsWidgets);
  });

  testWidgets('cada rutina sale en su tarjeta con sus ejercicios, series y músculos', (tester) async {
    await open(tester);

    expect(find.text('TUS RUTINAS'), findsOneWidget);
    expect(find.text('PIERNA'), findsOneWidget);
    expect(find.text('TORSO'), findsOneWidget);
    expect(find.text('2 ejercicios · 7 series · ~20 min'), findsNWidgets(2));
    expect(find.text('Pecho'), findsOneWidget);
  });

  testWidgets('tocar una letra de la tarjeta asigna el día y la tira enseña la rutina; tocarla otra vez la quita', (tester) async {
    await open(tester);
    expect(inStrip('MONDAY', find.text('Torso')), findsNothing);

    await tester.tap(find.byKey(const Key('Torso-MONDAY')));
    await tester.pumpAndSettle();

    expect(puts, [
      ['MONDAY']
    ]);
    expect(called, contains('PUT /users/me/workouts/2'));
    expect(inStrip('MONDAY', find.text('Torso')), findsOneWidget);

    await tester.tap(find.byKey(const Key('Torso-MONDAY')));
    await tester.pumpAndSettle();

    expect(puts.last, <String>[]);
    expect(inStrip('MONDAY', find.text('Torso')), findsNothing);
    expect(inStrip('MONDAY', find.text('Descanso')), findsOneWidget);
  });

  testWidgets('el selector Mes enseña el calendario dentro de Plan, sin otra cabecera, y Semana vuelve a las rutinas', (tester) async {
    await open(tester);

    await tester.tap(find.text('Mes'));
    await tester.pumpAndSettle();

    expect(find.text('ENTRENOS'), findsOneWidget);
    expect(find.text('Calendario'), findsNothing);
    expect(find.text('PLAN'), findsOneWidget);
    expect(find.text('TUS RUTINAS'), findsNothing);

    await tester.tap(find.text('Semana'));
    await tester.pumpAndSettle();

    expect(find.text('TUS RUTINAS'), findsOneWidget);
  });
}
