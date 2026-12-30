// Este archivo usa widgets de material.dart, que Flutter marca como obsoleto (el mismo aviso que
// tiene el resto de la app). Se silencia aquí para que este test no sume incidencias nuevas.
// ignore_for_file: deprecated_member_use

import 'dart:async';

import 'package:app_spotter/models/user.dart';
import 'package:app_spotter/models/workout.dart';
import 'package:app_spotter/providers/auth_provider.dart';
import 'package:app_spotter/screens/plan_screen.dart';
import 'package:app_spotter/services/http_client.dart';
import 'package:app_spotter/services/reminder_service.dart';
import 'package:app_spotter/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helper/fake_reminder_notifier.dart';

// Tarjeta app-spotter#295 «Marcar el día de una rutina en Plan sin demora»: al tocar el círculo de
// un día, la selección se refleja en el acto, sin esperar a que el PUT responda. Si el PUT falla,
// el día vuelve atrás y se enseña el error.
void main() {
  late List<Map<String, dynamic>> workouts;
  late List<String> called;
  late List<List<String>> puts;
  // La respuesta del PUT se queda retenida aquí hasta que el test la libere. Se crea dentro de
  // open (en la zona del test) para que completerla desde el test libere también la continuación.
  late Completer<void> gate;
  late bool putFails;

  Map<String, dynamic> workout(String id, String name) => {
        '_id': id,
        'name': name,
        'days': <String>[],
        'exercises': [
          {'exercise': {'_id': 'e-$id', 'name': 'Ejercicio $name', 'category': 'LEGS'}, 'sets': 4, 'reps': 10},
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
    putFails = false;
    workouts = [workout('1', 'Pierna'), workout('2', 'Torso')];
  });

  Future<void> open(WidgetTester tester) async {
    // El gate se crea aquí (dentro de la zona del test) para que completerlo desde el test
    // libere la continuación del PUT dentro del mismo reloj falso que usan los pumps
    gate = Completer<void>();

    tester.view.physicalSize = const Size(360, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final auth = AuthProvider(httpRequest: (path, {method = 'GET', body, token}) async {
      called.add('$method $path');
      if (method == 'PUT') {
        puts.add(List<String>.from(body!['days'] as List));
        // El test decide cuándo responde el PUT (y si lo hace con error)
        await gate.future;
        if (putFails) throw ApiException('No se pudo conectar', 500);
        final id = path.split('/').last;
        final w = workouts.firstWhere((w) => w['_id'] == id);
        w['days'] = List<String>.from(body['days'] as List);
      }
      return {'workouts': workouts, 'workout': workouts.isEmpty ? null : workouts.first, 'days': <dynamic>[], 'sessions': <dynamic>[]};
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

  // El círculo de un día de la tarjeta: su decoración (fondo y borde del día marcado)
  BoxDecoration circleDeco(WidgetTester tester, String workout, String day) {
    final tile = find
        .descendant(
          of: find.byKey(Key('$workout-$day')),
          matching: find.byWidgetPredicate((w) => w is Container || w is AnimatedContainer),
        )
        .first;
    final w = tester.widget(tile);
    final deco = w is AnimatedContainer ? w.decoration : (w as Container).decoration;
    return deco as BoxDecoration;
  }

  testWidgets('el círculo de un día se marca al instante, sin esperar a que responda el PUT', (tester) async {
    await open(tester);

    const day = 'WEDNESDAY';
    expect(inStrip(day, find.text('Torso')), findsNothing);
    expect(circleDeco(tester, 'Torso', day).border!.top.color, isNot(AppTheme.dark().colorScheme.primary));

    await tester.tap(find.byKey(const Key('Torso-WEDNESDAY')));
    await tester.pump(); // un fotograma; el PUT sigue retenido

    // El PUT ya ha salido pero no ha respondido: el día ya está marcado
    expect(called, contains('PUT /users/me/workouts/2'));
    expect(inStrip(day, find.text('Torso')), findsOneWidget);
    expect(circleDeco(tester, 'Torso', day).border!.top.color, AppTheme.dark().colorScheme.primary);

    // Cuando el PUT responde bien, la marca se mantiene
    gate.complete();
    await tester.pumpAndSettle();
    expect(inStrip(day, find.text('Torso')), findsOneWidget);
    expect(puts.single, [day]);
  });

  testWidgets('si el PUT falla el día vuelve atrás y se enseña el error', (tester) async {
    putFails = true;
    await open(tester);

    const day = 'WEDNESDAY';
    await tester.tap(find.byKey(const Key('Torso-WEDNESDAY')));
    await tester.pump();

    // Mientras el PUT va en camino, el día se marca (se refleja en el acto)
    expect(inStrip(day, find.text('Torso')), findsOneWidget);

    // El PUT responde con error: se revierte la marca y sale el error
    gate.complete();
    await tester.pump(); // la cadena de la petición termina (reversión + aviso)
    await tester.pump(); // la UI se reconstruye con la reversión y el aviso
    expect(inStrip(day, find.text('Torso')), findsNothing);
    expect(circleDeco(tester, 'Torso', day).border!.top.color, isNot(AppTheme.dark().colorScheme.primary));
    expect(find.text('No se pudo conectar'), findsOneWidget);

    await tester.pumpAndSettle();
    expect(inStrip(day, find.text('Torso')), findsNothing);
  });

  testWidgets('asignar una rutina a un día desde el Mes la refleja sin esperar al PUT', (tester) async {
    await open(tester);

    await tester.tap(find.text('Mes'));
    await tester.pumpAndSettle();

    // El día elegido (hoy) no tiene rutina todavía
    expect(find.text('Sin rutina este día'), findsOneWidget);

    await tester.tap(find.text('Asignar rutina'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Torso'));
    await tester.pumpAndSettle(); // la hoja cierra; el PUT sigue retenido

    // El PUT ya ha salido pero no ha respondido: el día ya enseña la rutina
    expect(called, contains('PUT /users/me/workouts/2'));
    expect(puts.single, [weekDays[DateTime.now().weekday - 1].$1]);
    expect(find.text('Sin rutina este día'), findsNothing);
    expect(find.text('Torso'), findsOneWidget);

    // Y cuando el PUT responde, la asignación se mantiene
    gate.complete();
    await tester.pumpAndSettle();
    expect(find.text('Torso'), findsOneWidget);
  });
}
