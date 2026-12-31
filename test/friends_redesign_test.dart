// ignore_for_file: deprecated_member_use

import 'package:app_spotter/models/user.dart';
import 'package:app_spotter/providers/auth_provider.dart';
import 'package:app_spotter/screens/friend_profile_screen.dart';
import 'package:app_spotter/screens/friends_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

// Amigos rediseñado: «Añadir a alguien», solicitudes y la lista que abre la ficha de cada amigo.
void main() {
  late List<String> called;
  late List<Map<String, dynamic>> friends;
  late List<Map<String, dynamic>> requests;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({'token': 't', 'refreshToken': 'r'});
    called = [];
    friends = [];
    requests = [
      {
        '_id': 'r1',
        'user': {'_id': 'u2', 'name': 'Lucía Gómez', 'username': 'lucia.gym'}
      },
    ];
  });

  Future<void> open(WidgetTester tester) async {
    final auth = AuthProvider(
      httpRequest: (path, {method = 'GET', body, token}) async {
        called.add('$method $path');
        if (path == '/users/me/friends' && method == 'GET') return {'friends': friends, 'requests': requests, 'sent': []};
        if (path.endsWith('/accept')) {
          friends.add(requests.removeAt(0)['user'] as Map<String, dynamic>);
          return {'friendship': {}};
        }
        if (path.contains('/requests/') && method == 'DELETE') {
          requests.clear();
          return null;
        }
        if (path.contains('/compare')) {
          return {
            'comparison': {'friend': {'_id': 'u3', 'name': 'Carla Núñez'}, 'days': 30, 'muscles': []},
          };
        }
        if (path.contains('/workouts')) return {'workouts': []};
        if (path.contains('/sessions')) return {'sessions': [], 'pagination': {'hasNextPage': false}};
        return null;
      },
    );
    auth.user = User(id: 'u1', name: 'Marta', email: 'marta@example.com', role: 'USER');
    auth.token = 't';
    auth.refreshToken = 'r';

    await tester.pumpWidget(ChangeNotifierProvider<AuthProvider>.value(value: auth, child: const MaterialApp(home: FriendsScreen())));
    await tester.pumpAndSettle();
  }

  testWidgets('enseña «Añadir a alguien», la solicitud y las iniciales', (tester) async {
    await open(tester);

    expect(find.text('Añadir a alguien'), findsOneWidget);
    expect(find.text('Solicitudes recibidas'), findsOneWidget);
    expect(find.text('Lucía Gómez'), findsOneWidget);
    expect(find.text('@lucia.gym quiere añadirte'), findsOneWidget);
    expect(find.text('LG'), findsOneWidget);
  });

  testWidgets('Aceptar llama a la API y Lucía pasa a Tus amigos', (tester) async {
    await open(tester);

    await tester.tap(find.text('Aceptar'));
    await tester.pumpAndSettle();

    expect(called, contains('POST /users/me/friends/r1/accept'));
    expect(find.text('Solicitudes recibidas'), findsNothing);
    expect(find.text('Tus amigos'), findsOneWidget);
    expect(find.text('@lucia.gym'), findsOneWidget);
  });

  testWidgets('Ahora no llama a la API y la solicitud desaparece', (tester) async {
    await open(tester);

    await tester.tap(find.text('Ahora no'));
    await tester.pumpAndSettle();

    expect(called, contains('DELETE /users/me/friends/requests/r1'));
    expect(find.text('Lucía Gómez'), findsNothing);
    expect(find.text('Solicitudes recibidas'), findsNothing);
  });

  testWidgets('tocar a una amiga abre su ficha', (tester) async {
    requests.clear();
    friends.add({'_id': 'u3', 'name': 'Carla Núñez', 'username': 'carla.lifts'});
    await open(tester);

    expect(find.text('CN'), findsOneWidget);
    await tester.tap(find.text('Carla Núñez'));
    await tester.pumpAndSettle();

    expect(find.byType(FriendProfileScreen), findsOneWidget);
  });
}
