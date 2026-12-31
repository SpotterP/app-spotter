// Este archivo usa widgets de material.dart, que Flutter marca como obsoleto (el mismo aviso que
// tiene el resto de la app). Se silencia aquí para que este test no sume incidencias nuevas.
// ignore_for_file: deprecated_member_use

import 'package:app_spotter/models/friend.dart';
import 'package:app_spotter/models/user.dart';
import 'package:app_spotter/providers/auth_provider.dart';
import 'package:app_spotter/screens/friends_screen.dart';
import 'package:app_spotter/services/http_client.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

// Amigos: el modelo y la pantalla Amigos, con una API falsa.
void main() {
  test('la lista de la API se lee entera', () {
    final data = FriendsData.fromJson({
      'friends': [
        {'_id': 'u2', 'name': 'Ana'}
      ],
      'requests': [
        {
          '_id': 'r1',
          'user': {'_id': 'u3', 'name': 'Carla'}
        }
      ],
      'sent': [],
    });

    expect(data.friends.single.name, 'Ana');
    expect(data.requests.single.id, 'r1');
    expect(data.requests.single.user.name, 'Carla');
    expect(data.sent, isEmpty);
    expect(data.isEmpty, isFalse);
  });

  test('sin nada, la lista está vacía', () {
    expect(FriendsData.fromJson({'friends': [], 'requests': [], 'sent': []}).isEmpty, isTrue);
  });

  group('pantalla Amigos', () {
    late List<String> called;
    late List<Map<String, dynamic>> friends;
    late List<Map<String, dynamic>> requests;
    late List<Map<String, dynamic>> sent;

    setUp(() {
      SharedPreferences.setMockInitialValues({});
      FlutterSecureStorage.setMockInitialValues({'token': 't', 'refreshToken': 'r'});
      called = [];
      friends = [];
      requests = [];
      sent = [];
    });

    // Una API falsa con lo justo: ver la lista, enviar, aceptar y quitar
    AuthProvider session() {
      final auth = AuthProvider(
        httpRequest: (path, {method = 'GET', body, token}) async {
          called.add('$method $path');

          if (path == '/users/me/friends' && method == 'GET') {
            return {'friends': friends, 'requests': requests, 'sent': sent};
          }
          if (path == '/users/me/friends' && method == 'POST') {
            // Ese usuario no existe
            if (body!['username'] == 'nadie') throw ApiException('not found', 404);
            sent.add({
              '_id': 'r9',
              'user': {'_id': 'u2', 'name': 'Ana'}
            });
            return {'friendship': {}};
          }
          if (path.endsWith('/accept') && method == 'POST') {
            final request = requests.removeAt(0);
            friends.add(request['user'] as Map<String, dynamic>);
            return {'friendship': {}};
          }
          if (path.contains('/requests/') && method == 'DELETE') {
            final all = [...requests, ...sent];
            if (!all.any((r) => r['_id'] == path.split('/').last)) throw ApiException('not found', 404);
            requests.removeWhere((r) => r['_id'] == path.split('/').last);
            sent.removeWhere((r) => r['_id'] == path.split('/').last);
            return null;
          }
          if (method == 'DELETE') {
            friends.clear();
            return null;
          }
          if (path.contains('/workouts')) return {'workouts': []};
          return <String, dynamic>{};
        },
      );
      auth.user = User(id: 'u1', name: 'Marta', email: 'marta@example.com', role: 'USER');
      auth.token = 't';
      auth.refreshToken = 'r';
      return auth;
    }

    Future<void> send(WidgetTester tester, String username) async {
      await tester.tap(find.text('Añadir a alguien'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), username);
      await tester.tap(find.text('Enviar solicitud'));
      await tester.pumpAndSettle();
    }

    // Abre la ficha de Ana y pide dejar de ser amigos desde su menú
    Future<void> askToRemove(WidgetTester tester) async {
      await tester.tap(find.text('Ana'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Opciones'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Dejar de ser amigos'));
      await tester.pumpAndSettle();
    }

    Future<void> open(WidgetTester tester) async {
      await tester.pumpWidget(
        ChangeNotifierProvider<AuthProvider>.value(value: session(), child: const MaterialApp(home: FriendsScreen())),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('sin amigos: un mensaje en vez de la lista vacía', (tester) async {
      await open(tester);

      expect(find.textContaining('Todavía no tienes amigos'), findsOneWidget);
      expect(find.text('Tus amigos'), findsNothing);
    });

    testWidgets('Marta escribe el usuario de Ana, pulsa Añadir y ve la solicitud pendiente', (tester) async {
      await open(tester);

      await send(tester, '@Ana');

      expect(called, contains('POST /users/me/friends'));
      expect(find.text('Solicitudes enviadas'), findsOneWidget);
      expect(find.text('Ana'), findsOneWidget);
      expect(find.text('Pendiente'), findsOneWidget);
      // La hoja se cierra
      expect(find.byType(TextField), findsNothing);
      await tester.pump(const Duration(seconds: 10));
    });

    testWidgets('un usuario que no existe enseña el aviso', (tester) async {
      await open(tester);

      await send(tester, 'nadie');

      expect(find.text('No hay nadie con el nombre de usuario @nadie'), findsOneWidget);
    });

    testWidgets('Marta acepta la solicitud de Ana y Ana sale en su lista de amigas', (tester) async {
      requests.add({
        '_id': 'r1',
        'user': {'_id': 'u2', 'name': 'Ana'}
      });
      await open(tester);
      expect(find.text('Solicitudes recibidas'), findsOneWidget);

      await tester.tap(find.text('Aceptar'));
      await tester.pumpAndSettle();

      expect(called, contains('POST /users/me/friends/r1/accept'));
      expect(find.text('Solicitudes recibidas'), findsNothing);
      expect(find.text('Tus amigos'), findsOneWidget);
      expect(find.text('Ana'), findsOneWidget);
    });

    testWidgets('quitar a una amiga pide confirmación y la quita de la lista', (tester) async {
      friends.add({'_id': 'u2', 'name': 'Ana'});
      await open(tester);

      await askToRemove(tester);
      expect(find.text('Si dejáis de ser amigos, ninguno verá los entrenos del otro.'), findsOneWidget);

      await tester.tap(find.text('Quitar de amigos'));
      await tester.pumpAndSettle();
      await tester.pump(const Duration(seconds: 10));
      await tester.pumpAndSettle();

      expect(called, contains('DELETE /users/me/friends/u2'));
      expect(find.text('Ana'), findsNothing);
      expect(find.textContaining('Todavía no tienes amigos'), findsOneWidget);
    });

    testWidgets('Marta cancela la solicitud que envió a Ana y desaparece de enviadas', (tester) async {
      sent.add({
        '_id': 'r2',
        'user': {'_id': 'u2', 'name': 'Ana'}
      });
      await open(tester);
      expect(find.text('Solicitudes enviadas'), findsOneWidget);

      await tester.tap(find.text('Cancelar'));
      await tester.pumpAndSettle();

      expect(called, contains('DELETE /users/me/friends/requests/r2'));
      expect(find.text('Ana'), findsNothing);
      expect(find.text('Solicitudes enviadas'), findsNothing);
    });

    testWidgets('Marta rechaza la solicitud de Carla y, sin nada más, ve el mensaje de que no tiene amigos', (tester) async {
      requests.add({
        '_id': 'r3',
        'user': {'_id': 'u3', 'name': 'Carla'}
      });
      await open(tester);

      await tester.tap(find.text('Ahora no'));
      await tester.pumpAndSettle();

      expect(called, contains('DELETE /users/me/friends/requests/r3'));
      expect(find.text('Carla'), findsNothing);
      expect(find.text('Tus amigos'), findsNothing);
      expect(find.textContaining('Todavía no tienes amigos'), findsOneWidget);
    });

    testWidgets('si la solicitud ya no existe, Cancelar enseña el error', (tester) async {
      // La pantalla la ve en la lista, pero la API ya no la tiene
      sent.add({
        '_id': 'r4',
        'user': {'_id': 'u2', 'name': 'Ana'}
      });
      await open(tester);
      sent.clear();

      await tester.tap(find.text('Cancelar'));
      await tester.pumpAndSettle();

      expect(find.text('not found'), findsOneWidget);
    });

    testWidgets('si Marta cancela al quitar, Ana sigue en la lista', (tester) async {
      friends.add({'_id': 'u2', 'name': 'Ana'});
      await open(tester);

      await askToRemove(tester);
      await tester.tap(find.text('Cancelar'));
      await tester.pumpAndSettle();

      expect(called.any((c) => c.startsWith('DELETE')), isFalse);
      expect(find.text('ANA'), findsNothing);
      expect(find.text('Ana'), findsOneWidget);
    });
  });
}
