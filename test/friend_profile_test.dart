// El mismo aviso de material.dart que tiene el resto de la app
// ignore_for_file: deprecated_member_use

import 'dart:convert';

import 'package:app_spotter/providers/auth_provider.dart';
import 'package:app_spotter/screens/friends_screen.dart';
import 'package:app_spotter/services/http_client.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

// Un PNG de 1x1 píxel, para que la imagen se pueda pintar
final _png = base64Decode(
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhWpEjwAAAABJRU5ErkJggg==');

// El perfil de una amiga, con sus entrenos y sus fotos
void main() {
  late List<Map<String, dynamic>> sessions;
  late List<String> downloads;
  // El código con el que contesta la API a los entrenos de la amiga: 200, 404 o 0 (sin conexión)
  late int status;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({'token': 't', 'refreshToken': 'r'});
    sessions = [];
    downloads = [];
    status = 200;
  });

  Map<String, dynamic> session(String id, String day, {String? routine, List<String> photos = const []}) => {
        '_id': id,
        'startedAt': '${day}T10:00:00.000Z',
        'finishedAt': '${day}T11:00:00.000Z',
        'workoutName': routine,
        'photos': [for (final photo in photos) {'_id': photo, 'visibility': 'FRIENDS'}],
        'exercises': [
          {
            'exercise': {'_id': 'e1', 'name': 'Sentadilla'},
            'sets': [{'reps': 10, 'weight': 60, 'type': 'NORMAL'}]
          }
        ],
      };

  Future<void> openProfile(WidgetTester tester) async {
    tester.view.physicalSize = const Size(400, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final auth = AuthProvider(
      httpRequest: (path, {method = 'GET', body, token}) async {
        if (path == '/users/me/friends') {
          return {
            'friends': [{'_id': 'd', 'name': 'Dora', 'username': 'dora'}],
            'requests': [],
            'sent': []
          };
        }
        if (status != 200) {
          throw ApiException(status == 0 ? 'No se puede conectar con la API' : 'not found', status);
        }
        if (path.startsWith('/users/me/friends/d/sessions?')) {
          return {'sessions': sessions, 'pagination': {'page': 1, 'hasNextPage': false}};
        }
        if (path.contains('/compare')) return <String, dynamic>{};
        if (path.contains('/workouts')) return {'workouts': []};
        return {'session': sessions.firstWhere((s) => s['_id'] == path.split('/').last)};
      },
      httpDownload: (path, {token}) async {
        downloads.add(path);
        return _png;
      },
    );
    auth.token = 't';
    auth.refreshToken = 'r';

    await tester.pumpWidget(
        ChangeNotifierProvider<AuthProvider>.value(value: auth, child: const MaterialApp(home: FriendsScreen())));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Dora'));
    await tester.pumpAndSettle();
  }

  testWidgets('al tocar a una amiga se ven sus entrenos, y en uno sus series y su foto', (tester) async {
    sessions = [
      session('s2', '2026-12-05', routine: 'Pierna', photos: ['f1']),
      session('s1', '2026-12-01'),
    ];

    await openProfile(tester);

    expect(find.textContaining('@dora'), findsOneWidget);
    expect(tester.getTopLeft(find.text('Pierna')).dy,
        lessThan(tester.getTopLeft(find.text('Entrenamiento libre')).dy));

    await tester.tap(find.text('Pierna'));
    await tester.pumpAndSettle();

    expect(find.text('Sentadilla'), findsOneWidget);
    expect(find.bySemanticsLabel('Foto de Dora'), findsOneWidget);
    expect(downloads, ['/users/me/friends/d/sessions/s2/photos/f1']);
    // Es de solo lectura
    expect(find.text('Añadir foto'), findsNothing);
  });

  testWidgets('si no ha entrenado nunca sale un mensaje', (tester) async {
    await openProfile(tester);

    expect(find.text('Dora todavía no ha hecho ningún entrenamiento.'), findsOneWidget);
  });

  testWidgets('si ya no sois amigas, lo dice', (tester) async {
    status = 404;

    await openProfile(tester);

    expect(find.text('No puedes ver el perfil de Dora porque ya no está entre tus amigos.'), findsOneWidget);
  });

  testWidgets('sin conexión sale el error y se puede reintentar', (tester) async {
    status = 0;

    await openProfile(tester);

    expect(find.text('No se puede conectar con la API'), findsOneWidget);

    status = 200;
    await tester.tap(find.text('Reintentar'));
    await tester.pumpAndSettle();

    expect(find.text('Dora todavía no ha hecho ningún entrenamiento.'), findsOneWidget);
  });
}
