// Este archivo usa widgets de material.dart, que Flutter 3.50 marca como obsoleto (el mismo aviso que
// tiene el resto de la app). Se silencia aquí para que este test no sume incidencias nuevas.
// ignore_for_file: deprecated_member_use

import 'package:app_spotter/config/environment.dart';
import 'package:app_spotter/models/progress.dart';
import 'package:app_spotter/models/user.dart';
import 'package:app_spotter/models/workout.dart';
import 'package:app_spotter/providers/auth_provider.dart';
import 'package:app_spotter/providers/theme_provider.dart';
import 'package:app_spotter/providers/usage_provider.dart';
import 'package:app_spotter/screens/profile_screen.dart';
import 'package:app_spotter/screens/session_detail_screen.dart';
import 'package:app_spotter/screens/training_session_screen.dart';
import 'package:app_spotter/services/http_client.dart';
import 'package:app_spotter/services/spotify_sign_in_service.dart';
import 'package:app_spotter/widgets/music_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'set_helpers.dart';

// Música en el entreno (tarjeta #276): conectar la cuenta de música desde Perfil (S1), ver la
// playlist elegida al empezar el entreno (S2) y las canciones de un entreno terminado (S3).
// Ni Spotify, ni el navegador, ni la API son de verdad.

// La API de música que ve la app: /users/me/music, conectar, desconectar, playlists y playlist elegida
class FakeMusicApi {
  bool connected = false;
  String accountName = 'Marta';
  Map<String, dynamic>? playlist;
  List<Map<String, dynamic>> playlists = [];
  // Si no es null, pedir el estado responde con este error
  Object? statusFailure;
  // Si no es null, pedir las canciones del entreno responde con este error
  Object? attachFailure;
  final List<String> calls = [];
  final List<Map<String, dynamic>?> bodies = [];

  Map<String, dynamic> get _music => {
        'provider': 'spotify',
        'accountName': accountName,
        'playlist': playlist,
      };

  Future<dynamic> answer(String method, String path, Map<String, dynamic>? body) async {
    calls.add('$method $path');
    bodies.add(body);

    if (path == '/users/me/music' && method == 'GET') {
      if (statusFailure != null) throw statusFailure!;
      return {'music': connected ? _music : null};
    }
    if (path == '/users/me/music/spotify' && method == 'POST') {
      connected = true;
      return {'music': _music};
    }
    if (path == '/users/me/music' && method == 'DELETE') {
      connected = false;
      playlist = null;
      return null;
    }
    if (path == '/users/me/music/playlists' && method == 'GET') {
      if (!connected) throw ApiException('Conecta primero tu cuenta de música', 409);
      return {'playlists': playlists};
    }
    if (path == '/users/me/music/playlist' && method == 'PUT') {
      final chosen = playlists.firstWhere((p) => p['id'] == body!['playlistId']);
      playlist = {'id': chosen['id'], 'name': chosen['name']};
      return {'music': _music};
    }
    if (path == '/users/me/sessions/s1/music' && method == 'POST') {
      if (attachFailure != null) throw attachFailure!;
      return {
        'session': {
          '_id': 's1',
          'tracks': [
            {'title': 'Eye of the Tiger', 'artist': 'Survivor'}
          ]
        }
      };
    }

    throw StateError('Ruta inesperada: $method $path');
  }
}

// Un navegador falso que vuelve a Spotter con el código, como haría Spotify
Future<String> spotifyAccepts(String url, String scheme) async {
  final state = Uri.parse(url).queryParameters['state'];
  return 'spotter://callback?code=codigo-marta&state=$state';
}

// Un navegador falso en el que la persona cancela el permiso: Spotify vuelve con access_denied
Future<String> spotifyDenies(String url, String scheme) async {
  final state = Uri.parse(url).queryParameters['state'];
  return 'spotter://callback?error=access_denied&state=$state';
}

Finder musicSwitch() => find.descendant(of: find.byType(MusicCard), matching: find.byType(Switch));

void main() {
  useAvailableRestAlert();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({'token': 't', 'refreshToken': 'r'});
    Environment.spotifyClientIdOverride = 'cid-marta';
    Environment.spotifyRedirectUriOverride = 'spotter://callback';
  });

  tearDown(() {
    Environment.spotifyClientIdOverride = null;
    Environment.spotifyRedirectUriOverride = null;
  });

  // Una sesión con la API falsa de música
  AuthProvider session(FakeMusicApi api) {
    final auth = AuthProvider(httpRequest: (path, {method = 'GET', body, token}) => api.answer(method, path, body));
    auth.token = 't';
    auth.refreshToken = 'r';
    return auth;
  }

  // Abre la tarjeta de música como en el Perfil, con el navegador falso
  Future<void> openCard(WidgetTester tester, FakeMusicApi api, {SpotifyBrowser? browser}) async {
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: ChangeNotifierProvider<AuthProvider>.value(
          value: session(api),
          child: ListView(children: [
            MusicCard(browser: browser ?? spotifyAccepts),
          ]),
        ),
      ),
    ));
    await tester.pumpAndSettle();
  }

  group('S1: conectar la cuenta de música desde Perfil', () {
    testWidgets('Marta conecta su cuenta de música desde su perfil y la ve conectada', (tester) async {
      tester.view.physicalSize = const Size(390, 3600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      final api = FakeMusicApi();
      final auth = AuthProvider(httpRequest: (path, {method = 'GET', body, token}) async {
        if (path == '/users/me') {
          return {'user': {'_id': 'u1', 'name': 'Marta Ruiz', 'email': 'marta@example.com', 'role': 'USER'}};
        }
        if (path == '/users/me/strava') return {'connected': false, 'configured': false};
        if (path.startsWith('/users/me/music')) return api.answer(method, path, body);
        if (path.startsWith('/users/me/sessions')) {
          return {'sessions': [], 'pagination': {'page': 1, 'limit': 20, 'total': 0}};
        }
        return <String, dynamic>{};
      });
      auth.user = User.fromJson({'_id': 'u1', 'name': 'Marta Ruiz', 'email': 'marta@example.com', 'role': 'USER'});
      auth.token = 't';
      auth.refreshToken = 'r';

      await tester.pumpWidget(MultiProvider(
        providers: [
          ChangeNotifierProvider<AuthProvider>.value(value: auth),
          ChangeNotifierProvider<ThemeProvider>.value(value: ThemeProvider()),
          ChangeNotifierProvider(create: (_) => UsageProvider()),
        ],
        child: const MaterialApp(home: ProfileScreen(musicBrowser: spotifyAccepts)),
      ));
      await tester.pumpAndSettle();

      expect(find.text('Spotify'), findsOneWidget);
      expect(tester.widget<Switch>(musicSwitch()).value, isFalse);

      await tester.tap(musicSwitch());
      await tester.pumpAndSettle();

      // Manda el código a la API y enseña la cuenta de música como conectada
      expect(api.calls, contains('POST /users/me/music/spotify'));
      expect(api.bodies.last, {'code': 'codigo-marta', 'redirectUri': 'spotter://callback'});
      expect(find.text('Conectado como Marta'), findsOneWidget);
      expect(tester.widget<Switch>(musicSwitch()).value, isTrue);
      expect(tester.widget<Switch>(musicSwitch()).value, isTrue);
    });

    testWidgets('cancelar el permiso en Spotify deja la cuenta sin conectar y sin error', (tester) async {
      final api = FakeMusicApi();
      await openCard(tester, api, browser: spotifyDenies);

      await tester.tap(musicSwitch());
      await tester.pumpAndSettle();

      expect(api.calls, isNot(contains('POST /users/me/music/spotify')));
      expect(tester.widget<Switch>(musicSwitch()).value, isFalse);
      expect(find.textContaining('No se ha podido'), findsNothing);
      expect(find.text('Reintentar'), findsNothing);
    });

    testWidgets('sin configurar Spotify explica que falta configurarlo', (tester) async {
      Environment.spotifyClientIdOverride = null;
      Environment.spotifyRedirectUriOverride = null;
      await openCard(tester, FakeMusicApi());

      expect(find.textContaining('Falta configurar Spotify'), findsOneWidget);
      expect(musicSwitch(), findsNothing);
    });

    testWidgets('desconectar pide confirmación; cancelar no borra, confirmar desconecta', (tester) async {
      final api = FakeMusicApi()..connected = true;
      await openCard(tester, api);

      expect(find.text('Conectado como Marta'), findsOneWidget);

      await tester.tap(musicSwitch());
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsOneWidget);
      await tester.tap(find.widgetWithText(TextButton, 'Cancelar'));
      await tester.pumpAndSettle();
      expect(api.calls, isNot(contains('DELETE /users/me/music')));
      expect(find.text('Conectado como Marta'), findsOneWidget);

      await tester.tap(musicSwitch());
      await tester.pumpAndSettle();
      await tester.tap(find.descendant(of: find.byType(AlertDialog), matching: find.text('Desconectar')));
      await tester.pumpAndSettle();

      expect(api.calls, contains('DELETE /users/me/music'));
      expect(tester.widget<Switch>(musicSwitch()).value, isFalse);
      expect(find.text('Conectado como Marta'), findsNothing);
    });
  });

  group('playlist del entreno en Perfil', () {
    testWidgets('elegir playlist: pide las playlists, elige una y la enseña como playlist del entreno', (tester) async {
      final api = FakeMusicApi()
        ..connected = true
        ..playlists = [
          {'id': 'p1', 'name': 'Pierna del lunes', 'tracks': 12},
          {'id': 'p2', 'name': 'Cardio', 'tracks': 5},
        ];
      await openCard(tester, api);

      expect(find.textContaining('Aún no has elegido playlist'), findsOneWidget);

      await tester.tap(find.text('Elegir playlist'));
      await tester.pumpAndSettle();

      expect(api.calls, contains('GET /users/me/music/playlists'));
      expect(find.text('Pierna del lunes'), findsOneWidget);
      expect(find.text('Cardio'), findsOneWidget);

      await tester.tap(find.text('Pierna del lunes'));
      await tester.pumpAndSettle();

      expect(api.calls, contains('PUT /users/me/music/playlist'));
      expect(api.bodies.last, {'playlistId': 'p1'});
      expect(find.textContaining('Pierna del lunes'), findsOneWidget);
      expect(find.text('Cambiar playlist'), findsOneWidget);
    });

    testWidgets('sin playlists en Spotify lo dice', (tester) async {
      final api = FakeMusicApi()..connected = true;
      await openCard(tester, api);

      await tester.tap(find.text('Elegir playlist'));
      await tester.pumpAndSettle();

      expect(find.text('No tienes playlists en Spotify.'), findsOneWidget);
    });

    testWidgets('si falla la carga del estado: error con Reintentar, y Reintentar vuelve a pedirlo', (tester) async {
      final api = FakeMusicApi()..statusFailure = ApiException('Spotify no responde: inténtalo más tarde', 503);
      await openCard(tester, api);

      expect(find.text('Spotify no responde: inténtalo más tarde'), findsOneWidget);
      expect(find.text('Reintentar'), findsOneWidget);

      api.statusFailure = null;
      api.connected = true;
      await tester.tap(find.text('Reintentar'));
      await tester.pumpAndSettle();

      expect(find.text('Conectado como Marta'), findsOneWidget);
      expect(find.text('Reintentar'), findsNothing);
    });
  });

  group('S2: playlist antes de empezar el entreno', () {
    Workout pierna() => Workout(
          id: 'w1',
          name: 'Pierna',
          days: [],
          exercises: [WorkoutExercise(exercise: Exercise(id: 'e1', name: 'Sentadilla', category: 'LEGS'), sets: 2, reps: 8)],
        );

    Future<void> openTraining(WidgetTester tester, FakeMusicApi api) async {
      tester.view.physicalSize = const Size(800, 3000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      final auth = AuthProvider(httpRequest: (path, {method = 'GET', body, token}) async {
        if (path.startsWith('/users/me/music')) return api.answer(method, path, body);
        if (path.endsWith('/history')) return {'sessions': <dynamic>[]};
        return {'sessions': <dynamic>[]};
      });
      auth.token = 't';
      auth.refreshToken = 'r';

      await tester.pumpWidget(ChangeNotifierProvider<AuthProvider>.value(
        value: auth,
        child: MaterialApp(home: TrainingSessionScreen(workout: pierna())),
      ));
      await tester.pumpAndSettle();
    }

    testWidgets('al iniciar el entreno con música conectada ve la playlist que va a usar', (tester) async {
      final api = FakeMusicApi()
        ..connected = true
        ..playlist = {'id': 'p1', 'name': 'Pierna del lunes'};
      await openTraining(tester, api);

      expect(find.text('Playlist del entreno'), findsOneWidget);
      expect(find.text('Pierna del lunes'), findsOneWidget);
    });

    testWidgets('con música conectada pero sin playlist elegida no se enseña nada', (tester) async {
      final api = FakeMusicApi()..connected = true;
      await openTraining(tester, api);

      expect(find.text('Playlist del entreno'), findsNothing);
      expect(find.text('Pierna del lunes'), findsNothing);
    });

    testWidgets('sin cuenta de música conectada no se enseña nada', (tester) async {
      await openTraining(tester, FakeMusicApi());

      expect(find.text('Playlist del entreno'), findsNothing);
    });
  });

  group('S3: canciones de un entreno terminado', () {
    TrainingSession finished({List<Map<String, dynamic>> tracks = const []}) => TrainingSession.fromJson({
          '_id': 's1',
          'startedAt': '2026-12-01T10:00:00.000Z',
          'finishedAt': '2026-12-01T11:00:00.000Z',
          'exercises': [],
          'tracks': tracks,
        });

    testWidgets('al abrir el detalle ve las canciones del entreno', (tester) async {
      final session = finished(tracks: [
        {'title': 'La vida es un carnaval', 'artist': 'Celia Cruz', 'playedAt': '2026-12-01T10:15:00.000Z'},
        {'title': 'Eye of the Tiger', 'artist': 'Survivor'},
      ]);

      await tester.pumpWidget(MaterialApp(home: SessionDetailScreen(session: session, routineName: 'Pierna')));
      await tester.pumpAndSettle();

      expect(find.text('Canciones del entreno'), findsOneWidget);
      expect(find.text('La vida es un carnaval'), findsOneWidget);
      expect(find.text('Celia Cruz'), findsOneWidget);
      expect(find.text('Eye of the Tiger'), findsOneWidget);
      expect(find.text('Survivor'), findsOneWidget);
    });

    testWidgets('un entreno sin canciones no enseña la sección', (tester) async {
      await tester.pumpWidget(MaterialApp(home: SessionDetailScreen(session: finished(), routineName: 'Pierna')));
      await tester.pumpAndSettle();

      expect(find.text('Canciones del entreno'), findsNothing);
    });
  });

  group('pedir las canciones al guardar el entreno', () {
    Workout pierna() => Workout(
          id: 'w1',
          name: 'Pierna',
          days: [],
          exercises: [WorkoutExercise(exercise: Exercise(id: 'e1', name: 'Sentadilla', category: 'LEGS'), sets: 2, reps: 8)],
        );

    // Abre el entreno, apunta una serie y lo guarda con la API falsa de música conectada
    Future<FakeMusicApi> saveWorkout(WidgetTester tester, {required bool connected, Object? attachFailure}) async {
      tester.view.physicalSize = const Size(800, 3000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      final api = FakeMusicApi()
        ..connected = connected
        ..playlist = connected ? {'id': 'p1', 'name': 'Pierna del lunes'} : null
        ..attachFailure = attachFailure;

      final auth = AuthProvider(httpRequest: (path, {method = 'GET', body, token}) async {
        if (path.startsWith('/users/me/music')) return api.answer(method, path, body);
        if (path == '/users/me/sessions/s1/music' && method == 'POST') return api.answer(method, path, body);
        if (path == '/users/me/sessions' && method == 'POST') {
          api.calls.add('$method $path');
          return {
            'session': {'_id': 's1', 'exercises': <dynamic>[]}
          };
        }
        return {'sessions': <dynamic>[]};
      });
      auth.token = 't';
      auth.refreshToken = 'r';

      await tester.pumpWidget(ChangeNotifierProvider<AuthProvider>.value(
        value: auth,
        child: MaterialApp(home: TrainingSessionScreen(workout: pierna())),
      ));
      await tester.pumpAndSettle();

      await tickSet(tester, weight: '60');
      await tester.tap(find.text('Finalizar'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Ver el resumen'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Guardar entreno'));
      await tester.pumpAndSettle();

      return api;
    }

    testWidgets('con música conectada pide las canciones del entreno en segundo plano', (tester) async {
      final api = await saveWorkout(tester, connected: true);

      expect(api.calls, contains('POST /users/me/sessions'));
      expect(api.calls, contains('POST /users/me/sessions/s1/music'));
      expect(find.text('Entrenamiento guardado'), findsOneWidget);
    });

    testWidgets('sin música conectada no pide las canciones', (tester) async {
      final api = await saveWorkout(tester, connected: false);

      expect(api.calls, contains('POST /users/me/sessions'));
      expect(api.calls, isNot(contains('POST /users/me/sessions/s1/music')));
    });

    testWidgets('si falla pedir las canciones, el entreno se guarda igual', (tester) async {
      final api = await saveWorkout(
        tester,
        connected: true,
        attachFailure: ApiException('Spotify no responde: inténtalo más tarde', 503),
      );

      expect(api.calls, contains('POST /users/me/sessions'));
      expect(api.calls, contains('POST /users/me/sessions/s1/music'));
      expect(find.text('Entrenamiento guardado'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
