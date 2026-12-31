import 'dart:convert';

import 'package:app_spotter/config/environment.dart';
import 'package:app_spotter/models/user.dart';
import 'package:app_spotter/models/workout.dart';
import 'package:app_spotter/providers/auth_provider.dart';
import 'package:app_spotter/providers/theme_provider.dart';
import 'package:app_spotter/providers/usage_provider.dart';
import 'package:app_spotter/screens/exercise_picker_screen.dart';
import 'package:app_spotter/screens/home_screen.dart';
import 'package:app_spotter/screens/plan_screen.dart';
import 'package:app_spotter/screens/training_screen.dart';
import 'package:app_spotter/screens/training_session_screen.dart';
import 'package:app_spotter/services/http_client.dart' show ApiException;
import 'package:app_spotter/services/training_draft_store.dart';
import 'package:app_spotter/services/usage_tracker.dart';
import 'package:app_spotter/widgets/training_bar.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:matomo_tracker/matomo_tracker.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'nav_bar_helpers.dart';
import 'set_helpers.dart';
import 'home_helpers.dart';

// Las pantallas, las búsquedas sin resultados y los entrenamientos que se mandan a Matomo, con el paquete de
// verdad y un servidor falso
void main() {
  useAvailableRestAlert();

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
  Future<void> openHome(WidgetTester tester, {bool? choice, List<Map<String, dynamic>> friends = const []}) async {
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
        '/users/me/friends' => {'friends': friends, 'requests': <dynamic>[]},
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
    // Con más de tres amigos, el Perfil enseña los primeros y «Ver todos» abre la pantalla entera
    await openHome(tester, choice: true, friends: [
      for (final name in ['Dora', 'Leo', 'Nora', 'Pau']) {'_id': name, 'name': name},
    ]);
    await openTab(tester, 'Perfil');
    await tester.tap(find.text('Ver todos'));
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
      // Pulsar la que está elegida quita el filtro
      for (final chip in ['Espalda', 'Espalda', 'Espalda']) {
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

  group('entrenamientos', () {
    // Lo que contesta la API al guardar el entreno: null si va bien, o el código del error (0 = sin red)
    int? saveError;

    setUp(() {
      saveError = null;
      TrainingDraftStore.current.value = null;
    });

    final squat = {'_id': 'e1', 'name': 'Sentadilla', 'category': 'LEGS'};
    final leg = {'_id': 'w1', 'name': 'Pierna', 'days': <String>[], 'exercises': [{'exercise': squat, 'sets': 3, 'reps': 10}]};

    // Abre una pantalla con la API falsa. routines: si Marta tiene su rutina Pierna o ninguna
    Future<void> open(WidgetTester tester, Widget screen, {bool share = true, bool routines = false}) async {
      tester.view.physicalSize = const Size(800, 3000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      final auth = AuthProvider(
        httpRequest: (path, {method = 'GET', body, token}) async {
          if (method == 'POST' && saveError != null) throw ApiException('no se ha guardado', saveError!);
          return {'sessions': <dynamic>[], 'workouts': routines ? [leg] : <dynamic>[], 'workout': leg, 'days': <String>[]};
        },
      );
      addTearDown(auth.dispose);
      auth.user = User(id: 'u1', name: 'Marta', email: 'marta@example.com', role: 'USER');
      await UsageTracker.instance.setSharing(share);

      await tester.pumpWidget(ChangeNotifierProvider<AuthProvider>.value(value: auth, child: MaterialApp(home: screen)));
      await tester.pumpAndSettle();
    }

    Widget legSession() => TrainingSessionScreen(workout: Workout.fromJson(leg));
    // Entrenar con la barra del entreno minimizado debajo, como en la app
    Widget training() => const Scaffold(body: TrainingScreen(), bottomNavigationBar: TrainingBar());

    Future<void> tap(WidgetTester tester, Finder finder) async {
      await tester.tap(finder);
      await tester.pumpAndSettle();
    }

    Future<void> finish(WidgetTester tester) async {
      await tap(tester, find.text('Acabar'));
      if (find.text('Sí, acabar').evaluate().isNotEmpty) await tap(tester, find.text('Sí, acabar'));
      if (find.text('Ver el resumen').evaluate().isNotEmpty) await tap(tester, find.text('Ver el resumen'));
      await tap(tester, find.text('Guardar entreno'));
    }

    List<Map<String, String>> events() => received.where((r) => r.containsKey('e_c')).toList();
    List<String?> actions() => events().map((e) => e['e_a']).toList();

    testWidgets('empezar y terminar se apuntan una vez, aunque el primer guardado falle', (tester) async {
      await open(tester, legSession());
      await tickSet(tester, weight: '60');
      saveError = 422;
      await finish(tester);
      saveError = null;
      await finish(tester);
      await send(tester);

      expect(actions(), ['Empezado', 'Terminado']);
    });

    testWidgets('no se manda la rutina, los ejercicios ni los pesos', (tester) async {
      await open(tester, legSession());
      await tickSet(tester, weight: '61.5');
      await finish(tester);
      await send(tester);

      expect(events(), hasLength(2));
      expect(events().every((e) => e['e_c'] == 'Entrenamiento' && !e.containsKey('e_n') && !e.containsKey('e_v')), isTrue);
      final sent = received.toString().toLowerCase();
      for (final private in ['pierna', 'sentadilla', '61.5', 'marta']) {
        expect(sent, isNot(contains(private)));
      }
    });

    testWidgets('si se termina sin red, cuenta como terminado', (tester) async {
      await open(tester, legSession());
      await tickSet(tester, weight: '60');
      saveError = 0;
      await finish(tester);
      await send(tester);

      expect(actions(), ['Empezado', 'Terminado']);
    });

    testWidgets('descartar solo cuenta si se confirma', (tester) async {
      await open(tester, legSession());
      await tap(tester, find.text('Acabar'));
      await tap(tester, find.text('Descartar el entreno'));
      await tap(tester, find.text('Seguir entrenando'));
      await tap(tester, find.text('Acabar'));
      await tap(tester, find.text('Descartar el entreno'));
      await tap(tester, find.text('Descartar'));
      await send(tester);

      expect(actions(), ['Empezado', 'Descartado']);
    });

    testWidgets('minimizar y continuar no apunta nada, y descartar desde la barra sí', (tester) async {
      await open(tester, training());
      await startEmptyWorkout(tester);
      await tester.pumpAndSettle();
      await tap(tester, find.byTooltip('Minimizar'));
      await tap(tester, find.widgetWithText(FilledButton, 'Volver'));
      await tap(tester, find.byTooltip('Minimizar'));
      await tester.pump(const Duration(seconds: 11));
      expect(actions(), ['Empezado']);

      await tap(tester, find.byTooltip('Descartar entrenamiento'));
      await tap(tester, find.text('Descartar'));
      await send(tester);

      expect(actions(), ['Empezado', 'Descartado']);
    });

    testWidgets('descartar y empezar otro desde Entrenar apunta las dos cosas', (tester) async {
      await open(tester, training());
      await startEmptyWorkout(tester);
      await tester.pumpAndSettle();
      await tap(tester, find.byTooltip('Minimizar'));
      await startEmptyWorkout(tester);
      await tester.pumpAndSettle();
      await tap(tester, find.text('Descartar y empezar otro'));
      await send(tester);

      expect(actions(), ['Empezado', 'Descartado', 'Empezado']);
    });

    testWidgets('descartar y empezar otro desde Plan apunta las dos cosas', (tester) async {
      await open(tester, const Scaffold(body: PlanScreen()), routines: true);
      // Desde la rejilla se entra en la rutina y de ahí se empieza
      Future<void> startFromPlan() async {
        await tap(tester, find.byKey(const Key('routine-Pierna')));
        await tap(tester, find.text('Empezar'));
      }

      await tap(tester, find.byKey(const Key('plan-routines')));
      await startFromPlan();
      await tap(tester, find.byTooltip('Minimizar'));
      await startFromPlan();
      await tap(tester, find.text('Descartar y empezar otro'));
      await send(tester);

      expect(actions(), ['Empezado', 'Descartado', 'Empezado']);
    });

    testWidgets('sin permiso no se manda nada', (tester) async {
      await open(tester, legSession(), share: false);
      await tickSet(tester, weight: '60');
      await finish(tester);
      await send(tester);

      expect(received, isEmpty);
    });
  });
}
