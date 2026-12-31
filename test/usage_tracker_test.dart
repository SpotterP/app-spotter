import 'dart:convert';

import 'package:app_spotter/config/environment.dart';
import 'package:app_spotter/models/user.dart';
import 'package:app_spotter/providers/auth_provider.dart';
import 'package:app_spotter/providers/theme_provider.dart';
import 'package:app_spotter/providers/usage_provider.dart';
import 'package:app_spotter/screens/exercise_picker_screen.dart';
import 'package:app_spotter/screens/home_screen.dart';
import 'package:app_spotter/services/http_client.dart' show ApiException;
import 'package:app_spotter/services/usage_tracker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:matomo_tracker/matomo_tracker.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'nav_bar_helpers.dart';

// Las pantallas y las búsquedas sin resultados que se mandan a Matomo, con el paquete de verdad y un servidor falso
void main() {
  late MatomoTracker matomo;
  // Lo que ha llegado al Matomo falso, un mapa por pantalla
  late List<Map<String, String>> received;
  late bool matomoDown;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
    Environment.matomoUrlOverride = 'http://matomo.test/';
    received = [];
    matomoDown = false;
    matomo = MatomoTracker();
    UsageTracker.instance = UsageTracker(
      matomo: matomo,
      client: MockClient((request) async {
        if (matomoDown) throw http.ClientException('Matomo no responde');
        // expectSync porque esto se ejecuta mientras el test avanza el reloj
        expectSync(request.url.toString(), 'http://matomo.test/matomo.php');
        final requests = (jsonDecode(request.body) as Map<String, dynamic>)['requests'] as List;
        received.addAll(requests.map((r) => Uri.parse(r as String).queryParameters));
        return http.Response('', 200);
      }),
    );
  });

  tearDown(() {
    Environment.matomoUrlOverride = null;
    UsageTracker.instance = UsageTracker();
  });

  List<String?> names() => received.map((r) => r['action_name']).toList();

  group('el permiso', () {
    tearDown(() {
      if (matomo.initialized) matomo.dispose();
    });

    test('con permiso se manda cada pantalla que se abre', () async {
      await UsageTracker.instance.setSharing(true);
      UsageTracker.instance.screen('Plan');
      UsageTracker.instance.screen('Amigos');
      await matomo.dispatchActions();

      expect(names(), ['Plan', 'Amigos']);
    });

    test('sin permiso no se arranca Matomo ni se manda nada', () async {
      await UsageTracker.instance.setSharing(false);
      UsageTracker.instance.screen('Plan');

      expect(matomo.initialized, isFalse);
      expect(received, isEmpty);
    });

    test('la pantalla abierta antes de leer la elección se manda solo si había dicho que sí', () async {
      UsageTracker.instance.screen('Entrenar');
      await UsageTracker.instance.setSharing(true);
      await matomo.dispatchActions();
      expect(names(), ['Entrenar']);
    });

    test('la pantalla abierta antes de contestar no se manda aunque luego acepte', () async {
      UsageTracker.instance.screen('Entrenar');
      await UsageTracker.instance.setSharing(false);
      await UsageTracker.instance.setSharing(true);
      await matomo.dispatchActions();
      expect(received, isEmpty);
    });

    test('al quitar el permiso no sale ni lo que estaba en la cola, y se puede volver a dar', () async {
      await UsageTracker.instance.setSharing(true);
      UsageTracker.instance.screen('Plan');
      await UsageTracker.instance.setSharing(false);
      UsageTracker.instance.screen('Comidas');
      await matomo.dispatchActions();
      expect(received, isEmpty);

      await UsageTracker.instance.setSharing(true);
      UsageTracker.instance.screen('Progreso');
      await matomo.dispatchActions();
      expect(names(), ['Progreso']);
    });

    test('sin la dirección de Matomo no se hace nada', () async {
      Environment.matomoUrlOverride = '';
      await UsageTracker.instance.setSharing(true);
      UsageTracker.instance.screen('Plan');

      expect(matomo.initialized, isFalse);
    });

    test('si Matomo no responde no hay error, y se manda cuando vuelve', () async {
      matomoDown = true;
      await UsageTracker.instance.setSharing(true);
      UsageTracker.instance.screen('Plan');
      await matomo.dispatchActions();
      expect(received, isEmpty);

      matomoDown = false;
      await matomo.dispatchActions();
      expect(names(), ['Plan']);
    });
  });

  // Abre la app de Marta en la pantalla principal, con lo que eligió la última vez
  Future<void> openHome(WidgetTester tester, {bool? choice}) async {
    if (choice != null) SharedPreferences.setMockInitialValues({'shareUsage': choice});
    tester.view.physicalSize = const Size(800, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final marta = {'_id': 'u1', 'name': 'Marta', 'email': 'marta@example.com', 'role': 'USER'};
    // Respuestas vacías pero válidas para lo que piden las pestañas
    final auth = AuthProvider(
      httpRequest: (path, {method = 'GET', body, token}) async => switch (path.split('?').first) {
        '/users/me' => {'user': marta, 'profile': marta},
        '/users/me/workouts' => {'workouts': <dynamic>[]},
        '/users/me/sessions/days' => {'days': <String>[]},
        '/users/me/progress/summary' => {'summary': <String, dynamic>{}},
        '/users/me/progress' => {'progress': <String, dynamic>{}},
        '/users/me/progress/muscles' => {'muscles': <String, dynamic>{}},
        '/users/me/meals' => {'meals': <dynamic>[]},
        '/users/me/sessions' => {'sessions': <dynamic>[], 'pagination': <String, dynamic>{}},
        '/users/me/friends' => {'friends': <dynamic>[], 'requests': <dynamic>[]},
        _ => <String, dynamic>{},
      },
    );
    addTearDown(auth.dispose);
    auth.user = User.fromJson(marta);

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<AuthProvider>.value(value: auth),
          ChangeNotifierProvider(create: (_) => ThemeProvider()),
          ChangeNotifierProvider(create: (_) => UsageProvider()..loadChoice()),
        ],
        child: const MaterialApp(home: HomeScreen()),
      ),
    );
    await tester.pumpAndSettle();
  }

  // Espera a que el paquete mande la cola (cada 10 segundos) y lo apaga
  Future<void> send(WidgetTester tester) async {
    await tester.pump(const Duration(seconds: 11));
    if (matomo.initialized) matomo.dispose();
  }

  Future<void> openTab(WidgetTester tester, String label) async {
    await tapNavTab(tester, label.toLowerCase());
  }

  testWidgets('al pasar de Entrenar a Plan, Plan se manda una sola vez', (tester) async {
    await openHome(tester, choice: true);
    await openTab(tester, 'Plan');
    // Tocar la pestaña que ya se ve no cuenta
    await openTab(tester, 'Plan');
    await send(tester);

    expect(names(), ['Entrenar', 'Plan']);
  });

  testWidgets('Amigos abierto desde Perfil se manda, sin ningún dato de Marta', (tester) async {
    await openHome(tester, choice: true);
    await openTab(tester, 'Perfil');
    await tester.tap(find.text('Amigos').first);
    await tester.pumpAndSettle();
    await send(tester);

    expect(names(), ['Entrenar', 'Perfil', 'Amigos']);
    final sent = received.toString().toLowerCase();
    expect(sent, isNot(contains('marta')));
    expect(sent, isNot(contains('u1,')));
    expect(received.every((r) => !r.containsKey('uid')), isTrue);
  });

  testWidgets('si no he contestado, moverse por la app no manda nada', (tester) async {
    await openHome(tester);
    await openTab(tester, 'Plan');
    await openTab(tester, 'Comidas');
    await send(tester);

    expect(received, isEmpty);
  });

  group('buscar un ejercicio', () {
    // Abre el selector con un catálogo que solo tiene Sentadilla, en la categoría Pierna
    Future<void> openPicker(WidgetTester tester, {bool share = true, bool offline = false}) async {
      final squat = {'_id': 'e1', 'name': 'Sentadilla', 'category': 'LEGS'};
      final auth = AuthProvider(
        httpRequest: (path, {method = 'GET', body, token}) async {
          final query = Uri.parse(path).queryParameters;
          final search = query['search'] ?? '';
          if (offline && search.isNotEmpty) throw ApiException('sin conexión', 0);
          final found = 'sentadilla'.contains(search) && (query['category'] ?? 'LEGS') == 'LEGS';
          return {
            'exercises': found ? [squat] : <dynamic>[],
            'pagination': {'hasNextPage': false},
          };
        },
      );
      addTearDown(auth.dispose);
      await UsageTracker.instance.setSharing(share);

      await tester.pumpWidget(
        ChangeNotifierProvider<AuthProvider>.value(value: auth, child: const MaterialApp(home: ExercisePickerScreen())),
      );
      await tester.pumpAndSettle();
    }

    // Escribe y espera a que el buscador pregunte a la API (400 ms)
    Future<void> type(WidgetTester tester, String text) async {
      await tester.enterText(find.byType(TextField), text);
      await tester.pump(const Duration(milliseconds: 450));
      await tester.pumpAndSettle();
    }

    List<Map<String, String>> searches() => received.where((r) => r.containsKey('search')).toList();

    testWidgets('si no sale ninguno se manda la búsqueda con 0 resultados', (tester) async {
      await openPicker(tester);
      await type(tester, 'hip thrust');
      await send(tester);

      expect(searches(), hasLength(1));
      expect(searches().single['search'], 'hip thrust');
      expect(searches().single['search_count'], '0');
    });

    testWidgets('si salen ejercicios no se manda', (tester) async {
      await openPicker(tester);
      await type(tester, 'sentadilla');
      await send(tester);

      expect(find.text('Sentadilla'), findsOneWidget);
      expect(searches(), isEmpty);
    });

    testWidgets('aunque se pare a media palabra, solo se manda la búsqueda completa', (tester) async {
      await openPicker(tester);
      await type(tester, 'hi');
      await tester.pump(const Duration(seconds: 1));
      await type(tester, 'hip th');
      await tester.pump(const Duration(seconds: 1));
      await type(tester, 'hip thrust');
      await send(tester);

      expect(searches().map((s) => s['search']), ['hip thrust']);
    });

    testWidgets('si la búsqueda falla se ve el error y no se manda', (tester) async {
      await openPicker(tester, offline: true);
      await type(tester, 'hip thrust');
      await send(tester);

      expect(find.textContaining('sin conexión'), findsOneWidget);
      expect(searches(), isEmpty);
    });

    testWidgets('sin permiso no se manda nada', (tester) async {
      await openPicker(tester, share: false);
      await type(tester, 'hip thrust');
      await send(tester);

      expect(received, isEmpty);
    });

    testWidgets('con una categoría elegida no se manda, y al quitarla se manda una sola vez', (tester) async {
      await openPicker(tester);
      await tester.tap(find.text('Espalda'));
      await tester.pumpAndSettle();
      await type(tester, 'sentadilla');
      await tester.pump(const Duration(seconds: 3));
      await type(tester, 'hip thrust');
      await tester.pump(const Duration(seconds: 3));
      for (final chip in ['Todos', 'Espalda', 'Todos']) {
        await tester.tap(find.text(chip));
        await tester.pumpAndSettle();
        await tester.pump(const Duration(seconds: 3));
      }
      await send(tester);

      expect(searches().map((s) => s['search']), ['hip thrust']);
    });

    testWidgets('si se cierra el selector enseguida, la búsqueda cuenta igual', (tester) async {
      await openPicker(tester);
      await type(tester, 'hip thrust');
      await tester.pumpWidget(const SizedBox());
      await send(tester);

      expect(searches().map((s) => s['search']), ['hip thrust']);
    });
  });
}
