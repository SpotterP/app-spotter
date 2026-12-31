import 'package:app_spotter/models/friend.dart';
import 'package:app_spotter/models/user.dart';
import 'package:app_spotter/providers/auth_provider.dart';
import 'package:app_spotter/screens/friend_profile_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({'token': 't', 'refreshToken': 'r'});
  });

  testWidgets('la ficha muestra @usuario, la comparación, Sus entrenos con fotos y mejores series', (tester) async {
    final auth = AuthProvider(httpRequest: (path, {method = 'GET', body, token}) async {
      if (path.contains('/sessions')) {
        return {
          'sessions': [
            {
              '_id': 's1',
              'workoutName': 'Pierna',
              'startedAt': '2026-12-09T10:00:00.000Z',
              'photos': [
                {'_id': 'p1'},
                {'_id': 'p2'},
              ],
              'exercises': [
                {
                  'exercise': {'_id': 'e1', 'name': 'Sentadilla'},
                  'sets': [
                    {'reps': 8, 'weight': 70},
                    {'reps': 8, 'weight': 60},
                  ],
                },
              ],
            }
          ],
          'pagination': {'hasNextPage': false},
        };
      }
      if (path.contains('/compare')) {
        return {
          'comparison': {
            'friend': {'_id': 'u2', 'name': 'Carla Núñez'},
            'muscles': [
              {'category': 'CHEST', 'me': 500, 'friend': 960},
            ],
          },
        };
      }
      if (path.contains('/workouts')) return {'workouts': []};
      return <String, dynamic>{};
    });
    auth.user = User(id: 'u1', name: 'Marta', email: 'marta@example.com', role: 'USER');
    auth.token = 't';
    auth.refreshToken = 'r';

    tester.view.physicalSize = const Size(390, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(ChangeNotifierProvider<AuthProvider>.value(
      value: auth,
      child: MaterialApp(home: FriendProfileScreen(friend: Friend(id: 'u2', name: 'Carla Núñez', username: 'carla.lifts'))),
    ));
    await tester.pumpAndSettle();

    expect(find.text('@carla.lifts'), findsOneWidget);
    expect(find.text('Esta semana'), findsOneWidget);
    expect(find.text('Carla te saca 460 kg.'), findsOneWidget);
    expect(find.text('Sus entrenos'), findsOneWidget);
    expect(find.text('Pierna'), findsOneWidget);
    expect(find.text('2 fotos'), findsOneWidget);
    expect(find.text('Sentadilla'), findsOneWidget);
    expect(find.text('2 series, mejor 70 kg × 8'), findsOneWidget);
    expect(find.textContaining('Solo ves las fotos que Carla Núñez comparte'), findsOneWidget);
  });
}
