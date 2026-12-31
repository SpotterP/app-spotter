// Este archivo usa widgets de material.dart, que Flutter 3.50 marca como obsoleto (el mismo aviso que
// tiene el resto de la app). Se silencia aquí para que este test no sume incidencias nuevas.
// ignore_for_file: deprecated_member_use

import 'dart:convert';
import 'dart:io';

import 'package:app_spotter/config/environment.dart';
import 'package:app_spotter/main.dart';
import 'package:app_spotter/models/workout.dart';
import 'package:app_spotter/providers/auth_provider.dart';
import 'package:app_spotter/services/http_client.dart';
import 'package:app_spotter/screens/session_detail_screen.dart';
import 'package:app_spotter/widgets/access_field.dart';
import 'package:app_spotter/widgets/kit/kit.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'nav_bar_helpers.dart';
import 'set_helpers.dart';

// El recorrido de Marta por la app entera, tocando las pantallas como ella: entra, empieza la rutina Pierna,
// apunta una serie, termina, vuelve a abrir la app y ve el entreno en Progreso y su detalle.
//
// Por defecto el test usa una API en memoria, así que corre siempre con `flutter test`. Con --dart-define=E2E=true
// usa la API de verdad (el backend con el seed): ver "Probar el recorrido completo" en el README.
const _e2e = bool.fromEnvironment('E2E');

void main() {
  // En los tests no hay plugin de avisos: se simula uno disponible
  useAvailableRestAlert();

  // ---- La API en memoria: lo justo del backend con el seed (user@example.com y su rutina Pierna) ----
  // Pierna toca hoy, así que sale en la tarjeta "Hoy toca" de Entrenar
  final pierna = {
    '_id': 'w-pierna',
    'name': 'Pierna',
    'days': [weekDays[DateTime.now().weekday - 1].$1],
    'exercises': [
      {
        'exercise': {
          '_id': 'e-sentadilla',
          'name': 'Sentadilla',
          'category': 'LEGS'
        },
        'sets': 4,
        'reps': 10
      },
      {
        'exercise': {
          '_id': 'e-prensa',
          'name': 'Prensa de piernas',
          'category': 'LEGS'
        },
        'sets': 3,
        'reps': 12
      },
    ],
  };
  const marta = {
    '_id': 'u1',
    'name': 'Usuario',
    'email': 'user@example.com',
    'role': 'USER'
  };

  late List<Map<String, dynamic>> sessions;

  Future<dynamic> fakeApi(String path,
      {String method = 'GET',
      Map<String, dynamic>? body,
      String? token}) async {
    final route = path.split('?').first;

    if (route == '/auth/login') {
      if (body!['email'] == 'user@example.com' &&
          body['password'] == 'seminari7') {
        return {'token': 't', 'refreshToken': 'r', 'user': marta};
      }
      throw ApiException('Email o contraseña incorrectos', 401);
    }
    if (route == '/users/me') return {'user': marta};
    if (route == '/users/me/workouts') {
      return {
        'workouts': [pierna]
      };
    }
    if (route == '/users/me/workouts/w-pierna/history') {
      return {'sessions': sessions};
    }
    if (route == '/users/me/sessions' && method == 'POST') {
      final exercises = [
        for (final item in body!['exercises'] as List)
          {
            'exercise': (pierna['exercises'] as List)
                .map((e) => e['exercise'])
                .firstWhere((e) => e['_id'] == item['exercise']),
            'sets': item['sets'],
          },
      ];
      sessions.insert(0, {
        '_id': 's${sessions.length + 1}',
        'workout': body['workout'],
        'startedAt': body['startedAt'],
        'finishedAt': body['finishedAt'],
        'exercises': exercises
      });
      return {'session': sessions.first};
    }
    if (route == '/users/me/sessions') {
      return {
        'sessions': sessions,
        'pagination': {
          'page': 1,
          'limit': 100,
          'total': sessions.length,
          'totalPages': 1,
          'hasNextPage': false
        }
      };
    }
    if (route == '/users/me/progress') {
      return {
        'progress': {
          'totalSessions': sessions.length,
          'trainedDays': [
            for (final s in sessions)
              (s['startedAt'] as String).substring(0, 10)
          ],
          'exercises': sessions.isEmpty
              ? []
              : [
                  {
                    'exercise': {'_id': 'e-sentadilla', 'name': 'Sentadilla'},
                    'timesDone': sessions.length
                  }
                ],
        },
      };
    }
    if (route == '/users/me/progress/summary') {
      return {
        'summary': {
          'streak': sessions.isEmpty ? 0 : 1,
          'records': [],
          'weeks': []
        }
      };
    }
    if (route == '/users/me/progress/muscles') {
      return {
        'muscles': {
          'from': '2026-12-01T00:00:00.000Z',
          'to': '2026-12-08T00:00:00.000Z',
          'totalSessions': sessions.length,
          'groups': []
        }
      };
    }
    if (route == '/users/me/meals') {
      return {'date': '2026-12-05', 'meals': [], 'totalCalories': 0};
    }

    throw ApiException('La API en memoria no conoce $method $path', 404);
  }

  // Una sesión nueva, como cuando se abre la app: con la API en memoria o con la de verdad
  AuthProvider newAuth() =>
      _e2e ? AuthProvider() : AuthProvider(httpRequest: fakeApi);

  // Con la API de verdad, Pierna solo sale en "Hoy toca" los días que dice el seed: se añade el de hoy
  Future<void> setPiernaToday() async {
    final client = HttpClient();

    Future<dynamic> send(String method, String path, {Object? body, String? token}) async {
      final request = await client.openUrl(method, Uri.parse('${Environment.apiUrl}$path'));
      request.headers.contentType = ContentType.json;
      request.headers.set('X-Client', 'mobile');
      if (token != null) request.headers.set('Authorization', 'Bearer $token');
      if (body != null) request.write(jsonEncode(body));
      final response = await request.close();
      final text = await utf8.decodeStream(response);
      if (response.statusCode >= 400) throw StateError('$method $path: ${response.statusCode} $text');
      return jsonDecode(text);
    }

    final token = (await send('POST', '/auth/login', body: {'email': 'user@example.com', 'password': 'seminari7'}))['token'] as String;
    final today = weekDays[DateTime.now().weekday - 1].$1;
    final workouts = (await send('GET', '/users/me/workouts', token: token))['workouts'] as List;

    for (final workout in workouts) {
      // Hoy solo tiene que tocar Pierna
      final days = [
        for (final day in workout['days'] as List)
          if (day != today) day,
        if (workout['name'] == 'Pierna') today,
      ];
      await send('PUT', '/users/me/workouts/${workout['_id']}', token: token, body: {'name': workout['name'], 'days': days});
    }
    client.close();
  }

  setUpAll(() async {
    if (!_e2e) return;
    HttpOverrides.global = null;
    await setPiernaToday();
  });

  setUp(() {
    // Ya ha contestado si comparte sus datos de uso: aquí no se prueba esa pregunta
    SharedPreferences.setMockInitialValues({'shareUsage': false});
    FlutterSecureStorage.setMockInitialValues({});
    sessions = [];
    // Con la API de verdad hace falta red: flutter test la bloquea por defecto
    if (_e2e) HttpOverrides.global = null;
  });

  // Deja correr el reloj del test hasta que aparezca lo que se busca. Con la API de verdad también da tiempo a la red
  Future<void> waitFor(WidgetTester tester, Finder finder,
      {int tries = 200}) async {
    for (var i = 0; i < tries; i++) {
      if (finder.evaluate().isNotEmpty) return;
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 50)));
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(finder, findsWidgets, reason: 'la pantalla no llegó a enseñar esto');
  }

  Future<void> openApp(WidgetTester tester) async {
    tester.view.physicalSize = const Size(800, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(MyApp(auth: newAuth()));
  }

  // Cierra la app: se quitan las pantallas, y con ellas sus conexiones y temporizadores
  Future<void> closeApp(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    // El socket de la API de verdad tarda hasta 5 segundos en cerrarse
    if (_e2e) await tester.pump(const Duration(seconds: 6));
  }

  Future<void> logIn(WidgetTester tester, String password) async {
    await waitFor(tester, find.widgetWithText(MetalButton, 'Entrar'));
    // La etiqueta va encima del cuadro (AccessField): se busca el campo que va debajo de ella
    Finder field(String label) => find.descendant(of: find.widgetWithText(AccessField, label), matching: find.byType(TextField));
    await tester.enterText(field('Email'), 'user@example.com');
    await tester.enterText(field('Contraseña'), password);
    await tester.tap(find.widgetWithText(MetalButton, 'Entrar'));
    await tester.pump();
  }

  // Toca una pestaña de la barra de abajo (cada destino se toca por la clave de su hueco)
  Future<void> goToTab(WidgetTester tester, String label) async {
    await tester.tap(find.byKey(navSlotKey(label.toLowerCase())));
    await tester.pump();
  }

  testWidgets(
      'el recorrido de Marta: entra, entrena Pierna, termina y ve su entreno en Progreso y en su detalle',
      (tester) async {
    await openApp(tester);

    // Entra con su cuenta
    await logIn(tester, 'seminari7');
    await waitFor(tester, find.text('Tu semana', skipOffstage: false));

    // Empieza la rutina Pierna
    await waitFor(tester, find.text('PIERNA'));
    await tester.pump(const Duration(seconds: 1));
    final empezar = find.text('Empezar');
    await tester.ensureVisible(empezar);
    await tester.tap(empezar);
    // "Sentadilla" también sale en la tarjeta Hoy toca: se espera a que se abra el entrenamiento
    await waitFor(tester, find.byTooltip('Minimizar'));
    await tester.pump(const Duration(
        seconds: 1)); // acaba la animación de entrada de la pantalla

    // Apunta una serie de la sentadilla: 10 repeticiones (las previstas) con 60 kg
    await tester.enterText(find.byKey(const ValueKey('kg')).first, '60');
    await tester.tap(find.byTooltip('Serie hecha').first);
    await waitFor(tester, find.byTooltip('Desmarcar serie'));

    // Termina: el resumen y Guardar entreno
    await tester.tap(find.text('Acabar'));
    await waitFor(tester, find.text('Sí, acabar'));
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.text('Sí, acabar'));
    await waitFor(tester, find.text('Ver el resumen'));
    await tester.tap(find.text('Ver el resumen'));
    await waitFor(tester, find.text('Guardar entreno'));
    await tester.tap(find.text('Guardar entreno'));
    // Al venir de una rutina se pregunta qué hacer con ella: se mantiene la original
    await waitFor(tester, find.text('Mantener la rutina original'));
    await tester.tap(find.text('Mantener la rutina original'));
    // La API de verdad avisa del récord y de la medalla por levantar 60 kg: se cierran los dos avisos
    if (_e2e) {
      for (final aviso in ['¡Nuevo récord!', '¡Nuevo logro!']) {
        await waitFor(tester, find.text(aviso));
        await tester.pump(const Duration(seconds: 1));
        await tester.tap(find.text('Genial'));
        await tester.pump(const Duration(seconds: 1));
      }
    }
    await waitFor(tester, find.text('Tu semana', skipOffstage: false));

    // Cierra la app y la vuelve a abrir: la sesión sigue y el entreno está guardado
    await closeApp(tester);
    await openApp(tester);
    await waitFor(tester, find.text('Tu semana', skipOffstage: false));

    // En Progreso sale su entreno de Pierna
    await goToTab(tester, 'Progreso');
    await waitFor(tester, find.text('Historial'));
    await tester.tap(find.text('Historial'));
    final entrenos = find.widgetWithText(KitRow, 'Pierna');
    await waitFor(tester, entrenos);
    // El más reciente: contra la API de verdad puede haber otros de antes
    final entreno = entrenos.first;

    // Y abre su detalle: el ejercicio y la serie que apuntó
    await tester.ensureVisible(entreno);
    await tester.tap(entreno);
    final detalle = find.byType(SessionDetailScreen);
    await waitFor(tester, detalle);
    expect(find.descendant(of: detalle, matching: find.text('Sentadilla')),
        findsOneWidget);
    expect(find.descendant(of: detalle, matching: find.text('60 kg × 10', findRichText: true)),
        findsOneWidget);

    await closeApp(tester);
  });

  testWidgets(
      'la barra de abajo: Entrenar, Plan, Progreso, Comidas y Perfil, sin Calendario, y Comidas se abre sin pasar por Perfil',
      (tester) async {
    await openApp(tester);
    await logIn(tester, 'seminari7');
    await waitFor(tester, find.text('Tu semana', skipOffstage: false));

    final bar = find.byKey(navBarKey);
    final labels = tester
        .widgetList<Tooltip>(find.descendant(of: bar, matching: find.byType(Tooltip)))
        .map((t) => t.message)
        .toList();
    expect(labels, [
      'Entrenar: lo que toca hoy',
      'Plan: rutinas y calendario',
      'Progreso: tu evolución y logros',
      'Comidas: calorías y macros del día',
      'Perfil: tu cuenta y ajustes',
    ]);
    expect(find.descendant(of: bar, matching: find.text('Calendario')),
        findsNothing);

    // Comidas desde la barra: la pantalla de Comidas, sin flecha de volver
    await goToTab(tester, 'Comidas');
    await waitFor(tester, find.byTooltip('Día anterior'));
    expect(find.byType(BackButton), findsNothing);
    expect(find.byKey(navBarKey), findsOneWidget);

    // Y Perfil ya no tiene el botón Comidas
    await goToTab(tester, 'Perfil');
    await tester.pump(const Duration(seconds: 1));
    expect(find.widgetWithText(OutlinedButton, 'Comidas'), findsNothing);

    await closeApp(tester);
  });

  testWidgets(
      'con una contraseña mala se ve el mensaje de error y no pasa de la pantalla de entrada',
      (tester) async {
    await openApp(tester);

    await logIn(tester, 'contraseña-mala');
    await waitFor(tester, find.text('Email o contraseña incorrectos'));

    expect(find.widgetWithText(MetalButton, 'Entrar'), findsOneWidget);
    expect(find.text('Tu semana', skipOffstage: false), findsNothing);

    await closeApp(tester);
  });
}
