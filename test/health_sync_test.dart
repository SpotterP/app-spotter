// Este archivo usa widgets de material.dart, que Flutter 3.50 marca como obsoleto (el mismo aviso que
// tiene el resto de la app). Se silencia aquí para que este test no sume incidencias nuevas.
// ignore_for_file: deprecated_member_use

// Conexión con las apps de salud del móvil (issue #193): Health Connect en Android y Apple Salud en iPhone.
// Nada toca un móvil de verdad: el adaptador es falso y las preferencias están en memoria.

import 'package:app_spotter/models/body_muscles.dart';
import 'package:app_spotter/models/pending_session.dart';
import 'package:app_spotter/models/training.dart';
import 'package:app_spotter/models/user.dart';
import 'package:app_spotter/models/workout.dart';
import 'package:app_spotter/providers/auth_provider.dart';
import 'package:app_spotter/providers/theme_provider.dart';
import 'package:app_spotter/providers/usage_provider.dart';
import 'package:app_spotter/screens/profile_screen.dart';
import 'package:app_spotter/screens/training_session_screen.dart';
import 'package:app_spotter/services/health_platform_adapter.dart';
import 'package:app_spotter/services/health_sync_service.dart';
import 'package:app_spotter/services/pending_session_store.dart';
import 'package:app_spotter/services/pending_session_sync.dart';
import 'package:app_spotter/widgets/body_figure.dart';
import 'package:app_spotter/widgets/health_card.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'set_helpers.dart';

// El móvil de mentira: la app de salud se finge con este adaptador
class FakeHealthAdapter implements HealthPlatformAdapter {
  // Si Health Connect o Apple Salud están listas en este móvil
  HealthAvailability deviceAvailability;
  // Lo que contesta la persona en el permiso
  bool permissionGranted;
  // Si no es null, pedir el permiso falla con este error
  Object? permissionError;
  // Si false, la app de salud no guarda el entrenamiento
  bool writeWorks;
  // Si no es null, guardar falla con este error
  Object? writeError;
  // Cuántas veces se ha pedido el permiso
  int permissionRequests = 0;
  // Los entrenamientos que de verdad se han guardado en la app de salud
  final List<({String title, DateTime start, DateTime end})> writes = [];

  FakeHealthAdapter({
    this.deviceAvailability = HealthAvailability.available,
    this.permissionGranted = true,
    this.writeWorks = true,
  });

  @override
  Future<HealthAvailability> availability() async => deviceAvailability;

  @override
  Future<bool> requestWorkoutPermission() async {
    permissionRequests++;
    if (permissionError != null) throw permissionError!;
    return permissionGranted;
  }

  @override
  Future<bool> writeStrengthWorkout({required String title, required DateTime start, required DateTime end}) async {
    if (writeError != null) throw writeError!;
    if (!writeWorks) return false;
    writes.add((title: title, start: start, end: end));
    return true;
  }

  // El descanso se prueba en health_rest_test.dart
  @override
  Future<bool> hasRestPermission() async => false;

  @override
  Future<bool> requestRestPermission() async => false;

  @override
  Future<List<SleepPiece>> readSleep(DateTime from, DateTime to) async => [];

  @override
  Future<List<double>> readHrv(DateTime from, DateTime to) async => [];
}

// Un entreno de 65 minutos, el 28 de diciembre por la tarde
final _start = DateTime(2026, 12, 28, 18, 0);
final _end = DateTime(2026, 12, 28, 19, 5);

Finder healthSwitch() => find.descendant(of: find.byType(HealthCard), matching: find.byType(Switch));

void main() {
  // En los tests no hay plugin de avisos: se simula uno disponible
  useAvailableRestAlert();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('el servicio de salud', () {
    late FakeHealthAdapter adapter;

    setUp(() {
      adapter = FakeHealthAdapter();
    });

    Future<HealthSyncResult> sync(HealthSyncService service, {String id = 'sesion-1'}) {
      return service.syncWorkout(sessionId: id, title: 'Pierna', startTime: _start, endTime: _end);
    }

    test('con Health Connect instalada y el permiso dado, queda conectado', () async {
      final service = HealthSyncService(adapter: adapter);

      final result = await service.connect();
      final status = await service.status();

      expect(result, HealthConnectResult.connected);
      expect(status.connected, isTrue);
      expect(adapter.permissionRequests, 1);
    });

    test('si la persona no da permiso, sigue desconectado y no lanza error', () async {
      adapter.permissionGranted = false;
      final service = HealthSyncService(adapter: adapter);

      final result = await service.connect();

      expect(result, HealthConnectResult.denied);
      expect((await service.status()).connected, isFalse);
    });

    test('sin Health Connect instalada no pide permiso y el estado dice que hace falta instalarla', () async {
      adapter.deviceAvailability = HealthAvailability.healthConnectMissing;
      final service = HealthSyncService(adapter: adapter);

      final result = await service.connect();
      final status = await service.status();

      expect(result, HealthConnectResult.unavailable);
      expect(adapter.permissionRequests, 0);
      expect(status.availability, HealthAvailability.healthConnectMissing);
      expect(status.connected, isFalse);
    });

    test('si pedir el permiso falla, no se conecta y el error no se escapa', () async {
      adapter.permissionError = StateError('plugin roto');
      final service = HealthSyncService(adapter: adapter);

      expect(await service.connect(), HealthConnectResult.error);
      expect((await service.status()).connected, isFalse);
    });

    test('con la conexión activa, el entreno se envía con su fecha y su duración', () async {
      final service = HealthSyncService(adapter: adapter);
      await service.connect();

      final result = await sync(service);

      expect(result, HealthSyncResult.sent);
      expect(adapter.writes, hasLength(1));
      final written = adapter.writes.single;
      expect(written.title, 'Pierna');
      expect(written.start, _start);
      expect(written.end, _end);
      expect(written.end.difference(written.start), const Duration(minutes: 65));
    });

    test('sincronizar dos veces el mismo entreno no lo duplica', () async {
      final service = HealthSyncService(adapter: adapter);
      await service.connect();

      final first = await sync(service);
      final second = await sync(service);

      expect(first, HealthSyncResult.sent);
      expect(second, HealthSyncResult.alreadySent);
      expect(adapter.writes, hasLength(1));
    });

    test('lo ya enviado no se repite tras desconectar, reconectar o reiniciar la app', () async {
      final service = HealthSyncService(adapter: adapter);
      await service.connect();
      await sync(service);

      await service.disconnect();
      await service.connect();
      // Una instancia nueva, como si se hubiera cerrado y abierto la app
      final afterRestart = HealthSyncService(adapter: adapter);

      expect(await sync(afterRestart), HealthSyncResult.alreadySent);
      expect(adapter.writes, hasLength(1));
    });

    test('si la app de salud no guarda el entreno, no se marca y se reintenta sin perderlo', () async {
      adapter.writeWorks = false;
      final service = HealthSyncService(adapter: adapter);
      await service.connect();

      expect(await sync(service), HealthSyncResult.failed);
      expect(adapter.writes, isEmpty);

      adapter.writeWorks = true;
      expect(await sync(service), HealthSyncResult.sent);
      expect(adapter.writes, hasLength(1));
    });

    test('un error al guardar en la app de salud nunca se escapa', () async {
      final service = HealthSyncService(adapter: adapter);
      await service.connect();
      adapter.writeError = StateError('sin respuesta');

      expect(await sync(service), HealthSyncResult.failed);
      expect(adapter.writes, isEmpty);
    });

    test('desconectar: los entrenamientos nuevos ya no se envían', () async {
      final service = HealthSyncService(adapter: adapter);
      await service.connect();
      await service.disconnect();

      final result = await sync(service, id: 'sesion-2');

      expect(result, HealthSyncResult.notConnected);
      expect(adapter.writes, isEmpty);
      expect((await service.status()).connected, isFalse);
    });

    test('si Health Connect deja de estar disponible, no se envía nada aunque quedara conectado', () async {
      final service = HealthSyncService(adapter: adapter);
      await service.connect();
      adapter.deviceAvailability = HealthAvailability.healthConnectMissing;

      expect((await service.status()).connected, isFalse);
      expect(await sync(service, id: 'sesion-3'), HealthSyncResult.notConnected);
      expect(adapter.writes, isEmpty);
    });
  });

  group('la tarjeta de salud', () {
    late FakeHealthAdapter adapter;

    setUp(() {
      adapter = FakeHealthAdapter();
    });

    // Monta la tarjeta sola; si connected, ya viene conectada con el permiso dado
    Future<HealthSyncService> pumpCard(WidgetTester tester, {bool connected = false}) async {
      final service = HealthSyncService(adapter: adapter);
      if (connected) await tester.runAsync(service.connect);
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(body: ListView(children: [HealthCard(service: service)])),
      ));
      await tester.pumpAndSettle();
      return service;
    }

    testWidgets('en Android se llama Health Connect; conectar con permiso la deja conectada', (tester) async {
      await pumpCard(tester);

      expect(find.text('Health Connect'), findsOneWidget);
      expect(tester.widget<Switch>(healthSwitch()).value, isFalse);

      await tester.tap(healthSwitch());
      await tester.pumpAndSettle();

      expect(find.textContaining('Conectado'), findsOneWidget);
      expect(tester.widget<Switch>(healthSwitch()).value, isTrue);
      expect(tester.widget<Switch>(healthSwitch()).value, isTrue);
    });

    testWidgets('permiso denegado: avisa con un mensaje claro, sigue desconectada y Spotter sigue igual', (tester) async {
      adapter.permissionGranted = false;
      await pumpCard(tester);

      await tester.tap(healthSwitch());
      await tester.pumpAndSettle();

      expect(find.textContaining('No has dado permiso'), findsOneWidget);
      expect(find.textContaining('Spotter sigue funcionando'), findsOneWidget);
      expect(tester.widget<Switch>(healthSwitch()).value, isFalse);
      expect(tester.widget<Switch>(healthSwitch()).value, isFalse);
    });

    testWidgets('desconectar desde la tarjeta: los entrenamientos nuevos ya no se envían', (tester) async {
      final service = await pumpCard(tester, connected: true);

      expect(tester.widget<Switch>(healthSwitch()).value, isTrue);
      await tester.tap(healthSwitch());
      await tester.pumpAndSettle();

      expect(tester.widget<Switch>(healthSwitch()).value, isFalse);
      expect(tester.widget<Switch>(healthSwitch()).value, isFalse);
      final result = await tester.runAsync(() => service.syncWorkout(
            sessionId: 'sesion-9',
            title: 'Pierna',
            startTime: _start,
            endTime: _end,
          ));
      expect(result, HealthSyncResult.notConnected);
      expect(adapter.writes, isEmpty);
    });

    testWidgets('sin Health Connect: dice qué hay que instalar y no ofrece conectar', (tester) async {
      adapter.deviceAvailability = HealthAvailability.healthConnectMissing;
      await pumpCard(tester);

      expect(find.textContaining('instalar Health Connect'), findsOneWidget);
      expect(find.textContaining('Google Play'), findsOneWidget);
      expect(healthSwitch(), findsNothing);
    });

    testWidgets('en iPhone se llama Apple Salud; si no está disponible, lo dice', (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      adapter.deviceAvailability = HealthAvailability.unsupported;
      await pumpCard(tester);

      expect(find.text('Apple Salud'), findsOneWidget);
      expect(find.textContaining('no está disponible'), findsOneWidget);
      expect(healthSwitch(), findsNothing);

      // Se restablece aquí y no en addTearDown, que corre cuando Flutter ya lo ha comprobado
      debugDefaultTargetPlatformOverride = null;
    });
  });

  group('Perfil y finalizar un entreno', () {
    late FakeHealthAdapter adapter;

    setUp(() {
      adapter = FakeHealthAdapter();
    });

    testWidgets('la tarjeta de salud sale en Perfil, en CONEXIONES, junto a Strava', (tester) async {
      tester.view.physicalSize = const Size(390, 3600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      final auth = AuthProvider(
        httpRequest: (path, {method = 'GET', body, token}) async {
          if (path == '/users/me') {
            return {'user': {'_id': 'u1', 'name': 'Marta Robles', 'email': 'marta@example.com', 'role': 'USER'}};
          }
          if (path == '/users/me/strava') {
            return {'connected': false, 'configured': true, 'authorizeUrl': 'https://www.strava.com/oauth/authorize?client_id=1'};
          }
          if (path.startsWith('/users/me/sessions')) {
            return {'sessions': [], 'pagination': {'page': 1, 'limit': 20, 'total': 0}};
          }
          return <String, dynamic>{};
        },
      );
      auth.user = User.fromJson({'_id': 'u1', 'name': 'Marta Robles', 'email': 'marta@example.com', 'role': 'USER'});
      auth.token = 't';
      auth.refreshToken = 'r';

      await tester.pumpWidget(MultiProvider(
        providers: [
          ChangeNotifierProvider<AuthProvider>.value(value: auth),
          ChangeNotifierProvider<ThemeProvider>.value(value: ThemeProvider()),
          ChangeNotifierProvider(create: (_) => UsageProvider()),
        ],
        child: MaterialApp(home: ProfileScreen(healthService: HealthSyncService(adapter: adapter))),
      ));
      await tester.pumpAndSettle();

      expect(find.text('Conexiones'), findsOneWidget);
      expect(find.text('Strava'), findsOneWidget);
      expect(find.text('Health Connect'), findsOneWidget);
      expect(tester.widget<Switch>(healthSwitch()).value, isFalse);
    });

    // Una rutina con una sola serie apuntada, lista para finalizar
    Workout pierna() => Workout(
          id: 'w1',
          name: 'Pierna',
          days: [],
          exercises: [
            WorkoutExercise(exercise: Exercise(id: 'e1', name: 'Sentadilla', category: 'LEGS'), sets: 4, reps: 10),
          ],
        );

    // Abre el entreno desde una pantalla anterior (para que al guardar pueda volver atrás)
    // y devuelve la sesión falsa de la API, con las llamadas que se le hacen
    Future<List<String>> openWorkout(WidgetTester tester, HealthSyncService service, {bool connect = false}) async {
      SharedPreferences.setMockInitialValues({});
      tester.view.physicalSize = const Size(800, 3000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.runAsync(() => Future.wait([BodyAssets.load(BodyView.front), BodyAssets.load(BodyView.back)]));
      if (connect) await tester.runAsync(service.connect);

      final calls = <String>[];
      final auth = AuthProvider(
        httpRequest: (path, {method = 'GET', body, token}) async {
          calls.add('$method $path');
          if (path == '/users/me/sessions' && method == 'POST') {
            return {'session': {'exercises': []}};
          }
          // El historial de la rutina (la última vez que se hizo): aquí no hay ninguna
          if (path.endsWith('/history')) return {'sessions': []};
          return <String, dynamic>{};
        },
      );
      auth.token = 't';
      auth.refreshToken = 'r';

      await tester.pumpWidget(ChangeNotifierProvider<AuthProvider>.value(
        value: auth,
        child: MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: TextButton(
                  onPressed: () => Navigator.of(context).push(MaterialPageRoute(
                    builder: (_) => TrainingSessionScreen(workout: pierna(), healthService: service),
                  )),
                  child: const Text('Abrir'),
                ),
              ),
            ),
          ),
        ),
      ));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Abrir'));
      await tester.pumpAndSettle();

      // Se apunta una serie y se finaliza: sale el resumen y se pulsa Guardar entreno
      await tickSet(tester, weight: '60', within: find.ancestor(of: find.text('Sentadilla'), matching: find.byType(Card)).first);
      await tester.tap(find.text('Finalizar'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Ver el resumen'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Guardar entreno'));
      await tester.pumpAndSettle();
      return calls;
    }

    testWidgets('con la conexión activa, guardar el entreno lo envía a la app de salud con fecha y duración', (tester) async {
      final service = HealthSyncService(adapter: adapter);

      final calls = await openWorkout(tester, service, connect: true);

      expect(calls, contains('POST /users/me/sessions'));
      expect(adapter.writes, hasLength(1));
      final written = adapter.writes.single;
      expect(written.title, 'Pierna');
      // Duración: lo que tardó el entreno en la prueba (segundos, nunca un día)
      expect(written.end.difference(written.start).inMinutes, lessThan(1));
      expect(written.start.year, DateTime.now().year);
    });

    testWidgets('con la conexión desactivada, guardar el entreno no envía nada a la app de salud', (tester) async {
      final service = HealthSyncService(adapter: adapter);

      final calls = await openWorkout(tester, service);

      expect(calls, contains('POST /users/me/sessions'));
      expect(adapter.writes, isEmpty);
    });

    testWidgets('si la app de salud falla, el entreno se guarda igual y Spotter sigue funcionando', (tester) async {
      adapter.writeError = StateError('Health Connect no responde');
      final service = HealthSyncService(adapter: adapter);

      final calls = await openWorkout(tester, service, connect: true);

      expect(calls, contains('POST /users/me/sessions'));
      expect(find.text('Entrenamiento guardado'), findsOneWidget);
      expect(tester.takeException(), isNull);
      expect(adapter.writes, isEmpty);
    });
  });

  group('entrenos pendientes que se suben sin red', () {
    late FakeHealthAdapter adapter;

    setUp(() {
      adapter = FakeHealthAdapter();
    });

    // Un entreno guardado en el móvil sin red, con el mismo inicio y fin que el de arriba
    PendingSession pendiente() {
      final squat = ActiveExercise(exercise: Exercise(id: 'e1', name: 'Sentadilla', category: 'LEGS'), plannedSets: 4, plannedReps: 10);
      squat.sets.add(ActiveSet(reps: 10, weight: 60));
      return PendingSession(
        userId: 'u1',
        workoutId: 'w1',
        workoutName: 'Pierna',
        startedAt: _start,
        finishedAt: _end,
        exercises: [squat],
      );
    }

    // Sesión con el servidor: los entrenos que ya tiene (enServidor) y las subidas aceptadas
    AuthProvider session({List<DateTime> enServidor = const []}) {
      final auth = AuthProvider(
        httpRequest: (path, {method = 'GET', body, token}) async {
          if (method == 'POST') return {'session': {}};
          return {
            'sessions': [
              for (final s in enServidor) {'_id': 's-${s.millisecondsSinceEpoch}', 'startedAt': s.toUtc().toIso8601String(), 'exercises': <dynamic>[]},
            ],
            'pagination': {'page': 1, 'limit': 100, 'total': enServidor.length, 'totalPages': 1, 'hasNextPage': false},
          };
        },
      );
      auth.user = User(id: 'u1', name: 'Marta', email: 'marta@example.com', role: 'USER');
      auth.token = 't';
      auth.refreshToken = 'r';
      return auth;
    }

    test('al subir el pendiente se envía a la app de salud con fecha y duración, una sola vez', () async {
      final service = HealthSyncService(adapter: adapter);
      await service.connect();
      await PendingSessionStore.add(pendiente());

      final result = await PendingSessionSync.syncAll(session(), health: service);

      expect(result.uploaded, 1);
      expect(adapter.writes, hasLength(1));
      final written = adapter.writes.single;
      expect(written.title, 'Pierna');
      expect(written.start, _start);
      expect(written.end, _end);
    });

    test('un entreno que ya se envió desde el entreno en línea no se duplica', () async {
      final service = HealthSyncService(adapter: adapter);
      await service.connect();
      // Se envió al guardarlo en línea: mismo id (la hora en que empezó)
      await service.syncWorkout(sessionId: pendiente().id, title: 'Pierna', startTime: _start, endTime: _end);
      await PendingSessionStore.add(pendiente());

      final result = await PendingSessionSync.syncAll(session(), health: service);

      expect(result.uploaded, 1);
      expect(adapter.writes, hasLength(1));
    });

    test('un entreno que ya estaba en el servidor también llega a la app de salud, una sola vez', () async {
      final service = HealthSyncService(adapter: adapter);
      await service.connect();
      await PendingSessionStore.add(pendiente());

      final result = await PendingSessionSync.syncAll(session(enServidor: [_start]), health: service);
      // Una segunda pasada ya no lo ve pendiente
      await PendingSessionSync.syncAll(session(enServidor: [_start]), health: service);

      expect(result.uploaded, 1);
      expect(adapter.writes, hasLength(1));
    });

    test('sin la app de salud conectada la subida sigue igual y no se envía nada', () async {
      await PendingSessionStore.add(pendiente());
      final service = HealthSyncService(adapter: adapter);

      final result = await PendingSessionSync.syncAll(session(), health: service);

      expect(result.uploaded, 1);
      expect(adapter.writes, isEmpty);
      expect(await PendingSessionStore.list('u1'), isEmpty);
    });

    test('si la app de salud falla, el entreno se sube igual y no queda pendiente', () async {
      final service = HealthSyncService(adapter: adapter);
      await service.connect();
      adapter.writeError = StateError('Health Connect no responde');
      await PendingSessionStore.add(pendiente());

      final result = await PendingSessionSync.syncAll(session(), health: service);

      expect(result.uploaded, 1);
      expect(result.offline, isFalse);
      expect(adapter.writes, isEmpty);
      expect(await PendingSessionStore.list('u1'), isEmpty);
    });
  });
}
