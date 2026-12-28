// Las rutinas de una amiga: verlas en solo lectura desde su ficha, copiarlas a mis rutinas
// (con el nombre que pone el backend, que puede ser "Pierna (2)"), vacías y con error de copia.
// La API se sustituye por una función que apunta qué le piden y con qué contesta.
// El mismo aviso de material.dart que tiene el resto de la app
// ignore_for_file: deprecated_member_use

import 'package:app_spotter/models/friend.dart';
import 'package:app_spotter/providers/auth_provider.dart';
import 'package:app_spotter/screens/friend_workouts_screen.dart';
import 'package:app_spotter/screens/friends_screen.dart';
import 'package:app_spotter/services/http_client.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

final _dora = Friend(id: 'd', name: 'Dora', username: 'dora');

void main() {
  late List<Map<String, dynamic>> workouts;
  late List<String> calls;
  // Con qué contesta la API: 200, 404 o 0 (sin conexión)
  late int listStatus;
  late int copyStatus;
  // El nombre que el backend pone a la copia. null: el mismo que la original
  late String? copyName;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({'token': 't', 'refreshToken': 'r'});
    workouts = [
      {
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
      },
    ];
    calls = [];
    listStatus = 200;
    copyStatus = 200;
    copyName = null;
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
          if (listStatus != 200) throw ApiException('not found', listStatus);
          return {
            'friend': {'_id': 'd', 'name': 'Dora'},
            'workouts': workouts,
          };
        }
        if (path == '/users/me/friends/d/workouts/w1/copy' && method == 'POST') {
          if (copyStatus != 200) throw ApiException('No se puede conectar con la API', copyStatus);
          // El backend crea la copia a mi nombre y, si ya había una con ese nombre, la llama "Pierna (2)"
          final original = workouts.firstWhere((w) => w['_id'] == 'w1');
          return {
            'workout': {
              ...original,
              '_id': 'w2',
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
      child: MaterialApp(home: FriendWorkoutsScreen(friend: _dora)),
    ));
    await tester.pumpAndSettle();
  }

  // Entra en sus rutinas desde la ficha de la amiga, como hace Marta
  Future<void> openFromProfile(WidgetTester tester) async {
    await tester.pumpWidget(ChangeNotifierProvider<AuthProvider>.value(
      value: fakeApi(),
      child: const MaterialApp(home: FriendsScreen()),
    ));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Dora'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sus rutinas'));
    await tester.pumpAndSettle();
  }

  testWidgets('desde la ficha de una amiga se ven sus rutinas con ejercicios, series y repeticiones, en solo lectura', (tester) async {
    await openFromProfile(tester);

    expect(find.text('Rutinas de Dora'), findsOneWidget);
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

    await tester.tap(find.text('Copiar a mis rutinas'));
    await tester.pumpAndSettle();

    expect(calls, contains('POST /users/me/friends/d/workouts/w1/copy'));
    expect(find.text('«Pierna» copiada a tus rutinas'), findsOneWidget);
  });

  testWidgets('si ya tenía una rutina con ese nombre, la copia se enseña como "Pierna (2)"', (tester) async {
    copyName = 'Pierna (2)';
    await openScreen(tester);

    await tester.tap(find.text('Copiar a mis rutinas'));
    await tester.pumpAndSettle();

    expect(find.text('«Pierna (2)» copiada a tus rutinas'), findsOneWidget);
  });

  testWidgets('si la amiga no tiene rutinas, sale un mensaje en vez de una lista vacía', (tester) async {
    workouts = [];
    await openScreen(tester);

    expect(find.text('Todavía no hay rutinas'), findsOneWidget);
    expect(find.text('Dora no tiene ninguna rutina.'), findsOneWidget);
  });

  testWidgets('si falla la copia sale el error y se puede reintentar', (tester) async {
    copyStatus = 0;
    await openScreen(tester);

    await tester.tap(find.text('Copiar a mis rutinas'));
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

    expect(find.text('Ya no puedes ver las rutinas de Dora: no sois amigas.'), findsOneWidget);
  });
}