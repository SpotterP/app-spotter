// Las rutinas de una amiga: verlas en solo lectura desde su ficha, copiarlas a mis rutinas
// (con el nombre que pone el backend, que puede ser "Pierna (2)"), vacías y con error de copia.
// La API se sustituye por una función que apunta qué le piden y con qué contesta.
// El mismo aviso de material.dart que tiene el resto de la app
// ignore_for_file: deprecated_member_use

import 'dart:async';

import 'package:app_spotter/models/friend.dart';
import 'package:app_spotter/providers/auth_provider.dart';
import 'package:app_spotter/widgets/profile/friend_routines.dart';
import 'package:app_spotter/screens/friends_screen.dart';
import 'package:app_spotter/services/http_client.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

final _dora = Friend(id: 'd', name: 'Dora', username: 'dora');

// La rutina de la amiga, con ejercicios, series, repeticiones y una superserie
Map<String, dynamic> _pierna() => {
      '_id': 'w1',
      'name': 'Pierna',
      'description': 'Quadriceps y glúteo',
      'days': ['MONDAY'],
      'exercises': [
        {
          'exercise': {'_id': 'e1', 'name': 'Sentadilla'},
          'sets': 3,
          'reps': 10,
        },
        {
          'exercise': {'_id': 'e2', 'name': 'Prensa'},
          'sets': 4,
          'reps': 8,
          'supersetGroup': 1,
        },
      ],
    };

// Una segunda rutina suya, sin ejercicios
Map<String, dynamic> _pecho() => {
      '_id': 'w2',
      'name': 'Pecho',
      'description': null,
      'days': <String>[],
      'exercises': <Map<String, dynamic>>[],
    };

void main() {
  late List<Map<String, dynamic>> workouts;
  late List<String> calls;
  // Con qué contesta la API: 200, 404 o 0 (sin conexión)
  late int listStatus;
  late int copyStatus;
  // El nombre que el backend pone a la copia. null: el mismo que la original
  late String? copyName;
  // Qué cambia en la API cuando la copia da 404: la rutina ya no está en la lista, o ya no son amigas
  late void Function()? onCopyNotFound;
  // Si no es null, la lista de rutinas no contesta hasta que se complete
  late Completer<void>? listGate;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({'token': 't', 'refreshToken': 'r'});
    workouts = [_pierna()];
    calls = [];
    listStatus = 200;
    copyStatus = 200;
    copyName = null;
    onCopyNotFound = null;
    listGate = null;
  });

  AuthProvider fakeApi() {
    final auth = AuthProvider(
      httpRequest: (path, {method = 'GET', body, token}) async {
        calls.add('$method $path');
        if (path == '/users/me/friends') {
          return {
            'friends': [
              {'_id': 'd', 'name': 'Dora', 'username': 'dora'}
            ],
            'requests': [],
            'sent': []
          };
        }
        if (path == '/users/me/friends/d/sessions?page=1&limit=20') {
          return {
            'sessions': [],
            'pagination': {'page': 1, 'hasNextPage': false}
          };
        }
        if (path == '/users/me/friends/d/workouts') {
          if (listGate != null) await listGate!.future;
          // 0 es "sin conexión", como en el resto de la app
          if (listStatus != 200) throw ApiException(listStatus == 0 ? 'No se puede conectar con la API' : 'not found', listStatus);
          return {
            'friend': {'_id': 'd', 'name': 'Dora'},
            'workouts': workouts,
          };
        }
        final copy = RegExp(r'^/users/me/friends/d/workouts/([^/]+)/copy$').firstMatch(path);
        if (copy != null && method == 'POST') {
          final id = copy.group(1)!;
          if (copyStatus != 200) {
            // El backend contesta el mismo 404 si la rutina ya no existe o si ya no sois amigas
            if (copyStatus == 404) onCopyNotFound?.call();
            throw ApiException(copyStatus == 404 ? 'not found' : 'No se puede conectar con la API', copyStatus);
          }
          // El backend crea la copia a mi nombre y, si ya había una con ese nombre, la llama "Pierna (2)"
          final original = workouts.firstWhere((w) => w['_id'] == id);
          return {
            'workout': {
              ...original,
              '_id': 'copy-$id',
              'name': copyName ?? original['name'],
              'days': <String>[],
            },
          };
        }
        throw ApiException('not found', 404);
      },
    );
    auth.token = 't';
    auth.refreshToken = 'r';

    return auth;
  }

  Future<void> openScreen(WidgetTester tester) async {
    await tester.pumpWidget(ChangeNotifierProvider<AuthProvider>.value(
      value: fakeApi(),
      child: MaterialApp(home: Scaffold(body: SingleChildScrollView(child: FriendRoutines(friend: _dora)))),
    ));
    await tester.pumpAndSettle();
  }

  // Entra en la ficha de la amiga, donde están sus rutinas, como hace Marta
  Future<void> openFromProfile(WidgetTester tester) async {
    tester.view.physicalSize = const Size(390, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ChangeNotifierProvider<AuthProvider>.value(
      value: fakeApi(),
      child: const MaterialApp(home: FriendsScreen()),
    ));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Dora'));
    await tester.pumpAndSettle();
  }

  testWidgets('desde la ficha de una amiga se ven sus rutinas con ejercicios, series y repeticiones, en solo lectura', (tester) async {
    await openFromProfile(tester);

    expect(find.text('Sus rutinas'), findsOneWidget);
    expect(find.text('Pierna'), findsOneWidget);
    expect(find.text('Sentadilla'), findsOneWidget);
    expect(find.text('3 × 10'), findsOneWidget);
    expect(find.text('Prensa'), findsOneWidget);
    expect(find.text('4 × 8'), findsOneWidget);
    // El ejercicio con grupo es una superserie y se marca como al editar una rutina
    expect(find.text('Superserie 1'), findsOneWidget);
    // Solo lectura: no hay forma de cambiar la rutina de la amiga
    expect(find.text('Editar'), findsNothing);
    expect(find.text('Guardar'), findsNothing);
  });

  testWidgets('al copiar sale el aviso y la copia se pide a la API con el nombre que devuelve', (tester) async {
    await openScreen(tester);

    await tester.tap(find.text('Copiar rutina'));
    await tester.pumpAndSettle();

    expect(calls, contains('POST /users/me/friends/d/workouts/w1/copy'));
    expect(find.text('«Pierna» copiada a tus rutinas'), findsOneWidget);
  });

  testWidgets('si ya tenía una rutina con ese nombre, la copia se enseña como "Pierna (2)"', (tester) async {
    copyName = 'Pierna (2)';
    await openScreen(tester);

    await tester.tap(find.text('Copiar rutina'));
    await tester.pumpAndSettle();

    expect(find.text('«Pierna (2)» copiada a tus rutinas'), findsOneWidget);
  });

  testWidgets('si la amiga no tiene rutinas, sale un mensaje en vez de una lista vacía', (tester) async {
    workouts = [];
    await openScreen(tester);

    expect(find.text('Dora no tiene ninguna rutina.'), findsOneWidget);
  });

  testWidgets('si falla la copia sale el error y se puede reintentar', (tester) async {
    copyStatus = 0;
    await openScreen(tester);

    await tester.tap(find.text('Copiar rutina'));
    await tester.pumpAndSettle();

    expect(find.text('No se puede conectar con la API'), findsOneWidget);
    expect(find.text('Reintentar'), findsOneWidget);

    copyStatus = 200;
    await tester.tap(find.text('Reintentar'));
    await tester.pumpAndSettle();

    expect(calls.where((c) => c == 'POST /users/me/friends/d/workouts/w1/copy').length, 2);
    expect(find.text('«Pierna» copiada a tus rutinas'), findsOneWidget);
  });

  testWidgets('si ya no sois amigas, lo dice', (tester) async {
    listStatus = 404;
    await openScreen(tester);

    expect(find.text('No puedes ver las rutinas de Dora porque ya no está entre tus amigos.'), findsOneWidget);
  });

  testWidgets('mientras cargan las rutinas sale el indicador de carga', (tester) async {
    listGate = Completer<void>();
    await tester.pumpWidget(ChangeNotifierProvider<AuthProvider>.value(
      value: fakeApi(),
      child: MaterialApp(home: Scaffold(body: SingleChildScrollView(child: FriendRoutines(friend: _dora)))),
    ));
    await tester.pump();

    // Ni pantalla en blanco ni la lista todavía
    expect(find.text('Cargando'), findsOneWidget);
    expect(find.text('Pierna'), findsNothing);
    expect(find.text('Todavía no hay rutinas'), findsNothing);

    listGate!.complete();
    await tester.pumpAndSettle();

    expect(find.text('Cargando'), findsNothing);
    expect(find.text('Pierna'), findsOneWidget);
  });

  testWidgets('si al copiar la rutina ya no existe, se recarga la lista con un aviso y sin Reintentar', (tester) async {
    copyStatus = 404;
    // La amiga ha borrado esa rutina, así que en la recarga ya no viene
    onCopyNotFound = () => workouts = [];
    await openScreen(tester);

    await tester.tap(find.text('Copiar rutina'));
    await tester.pumpAndSettle();

    // Se vuelve a pedir la lista, que sigue siendo suya
    expect(calls.where((c) => c == 'GET /users/me/friends/d/workouts').length, 2);
    expect(find.text('«Pierna» ya no está disponible: no se puede copiar.'), findsOneWidget);
    // No es que hayan dejado de ser amigas, así que no se dice eso
    expect(find.text('No puedes ver las rutinas de Dora porque ya no está entre tus amigos.'), findsNothing);
    // La rutina no está en la lista recargada: ni su tarjeta ni su botón
    expect(find.text('Sentadilla'), findsNothing);
    expect(find.text('Copiar rutina'), findsNothing);
    expect(find.text('Copiando…'), findsNothing);
    // Para esa copia no hay Reintentar
    expect(find.text('Reintentar'), findsNothing);
  });

  testWidgets('si al copiar la rutina da 404 y la lista también, ya no sois amigas y no se enseña ninguna rutina', (tester) async {
    copyStatus = 404;
    onCopyNotFound = () => listStatus = 404;
    await openScreen(tester);

    await tester.tap(find.text('Copiar rutina'));
    await tester.pumpAndSettle();

    expect(find.text('No puedes ver las rutinas de Dora porque ya no está entre tus amigos.'), findsOneWidget);
    expect(find.text('Pierna'), findsNothing);
    expect(find.text('Sentadilla'), findsNothing);
    expect(find.text('Copiar rutina'), findsNothing);
    expect(find.text('Copiando…'), findsNothing);
  });

  testWidgets('tras un 404 al copiar se puede copiar otra rutina', (tester) async {
    workouts = [_pierna(), _pecho()];
    copyStatus = 404;
    await openScreen(tester);

    // La primera tarjeta es la de Pierna
    await tester.tap(find.text('Copiar rutina').first);
    await tester.pumpAndSettle();
    expect(find.text('«Pierna» ya no está disponible: no se puede copiar.'), findsOneWidget);

    // El botón no se queda en "Copiando…" desactivado: se puede copiar la otra
    copyStatus = 200;
    await tester.tap(find.text('Copiar rutina').last);
    await tester.pumpAndSettle();

    expect(calls, contains('POST /users/me/friends/d/workouts/w2/copy'));
    expect(find.text('«Pecho» copiada a tus rutinas'), findsOneWidget);
  });

  testWidgets('si el 404 al copiar lo causa la conexión al recargar, sale el error y Reintentar recarga la lista', (tester) async {
    copyStatus = 404;
    // La recarga no llega a la API
    onCopyNotFound = () => listStatus = 0;
    await openScreen(tester);

    await tester.tap(find.text('Copiar rutina'));
    await tester.pumpAndSettle();

    expect(find.text('No se puede conectar con la API'), findsOneWidget);

    // Reintentar vuelve a pedir la lista, no la copia
    listStatus = 200;
    await tester.tap(find.text('Reintentar'));
    await tester.pumpAndSettle();

    expect(calls.where((c) => c == 'GET /users/me/friends/d/workouts').length, 3);
    expect(calls.where((c) => c == 'POST /users/me/friends/d/workouts/w1/copy').length, 1);
    expect(find.text('Pierna'), findsOneWidget);
    expect(find.text('Reintentar'), findsNothing);
  });
}