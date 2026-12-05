// Este archivo usa widgets de material.dart, que Flutter marca como obsoleto (el mismo aviso que
// tiene el resto de la app). Se silencia aquí para que este test no sume incidencias nuevas.
// ignore_for_file: deprecated_member_use

import 'package:app_spotter/models/friend.dart';
import 'package:app_spotter/models/muscle_comparison.dart';
import 'package:app_spotter/models/user.dart';
import 'package:app_spotter/providers/auth_provider.dart';
import 'package:app_spotter/screens/compare_screen.dart';
import 'package:app_spotter/screens/friends_screen.dart';
import 'package:app_spotter/services/http_client.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

// Comparar con una amiga: el modelo y la pantalla, con una API falsa.
void main() {
  const categories = ['CHEST', 'BACK', 'LEGS', 'SHOULDERS', 'ARMS', 'CORE', 'CARDIO'];

  // Lo que devolvería la API: todos los músculos, con el volumen que se diga
  Map<String, dynamic> reply({Map<String, List<num>> volumes = const {}}) {
    return {
      'comparison': {
        'friend': {'_id': 'u2', 'name': 'Ana'},
        'days': 30,
        'muscles': [
          for (final c in categories) {'category': c, 'me': volumes[c]?[0] ?? 0, 'friend': volumes[c]?[1] ?? 0},
        ],
      },
    };
  }

  group('el modelo', () {
    test('se lee el nombre de la amiga y el volumen de cada músculo', () {
      final data = MuscleComparison.fromJson(reply(volumes: {'CHEST': [500, 960]})['comparison']);

      expect(data.friendName, 'Ana');
      expect(data.muscles.length, 7);
      expect(data.muscles.first.me, 500);
      expect(data.muscles.first.friend, 960);
      expect(data.isEmpty, isFalse);
    });

    test('con todo a 0 está vacío', () {
      expect(MuscleComparison.fromJson(reply()['comparison']).isEmpty, isTrue);
    });
  });

  group('pantalla Comparar', () {
    late List<String> called;
    late Map<String, dynamic> Function(int days) answer;

    setUp(() {
      SharedPreferences.setMockInitialValues({});
      FlutterSecureStorage.setMockInitialValues({'token': 't', 'refreshToken': 'r'});
      called = [];
      answer = (days) => reply(volumes: {'CHEST': [500, 960]});
    });

    AuthProvider session() {
      final auth = AuthProvider(
        httpRequest: (path, {method = 'GET', body, token}) async {
          called.add('$method $path');

          if (path.contains('/compare')) {
            final days = int.parse(path.split('days=')[1]);
            return answer(days);
          }
          return null;
        },
      );
      auth.user = User(id: 'u1', name: 'Marta', email: 'marta@example.com', role: 'USER');
      auth.token = 't';
      auth.refreshToken = 'r';
      return auth;
    }

    Future<void> open(WidgetTester tester) async {
      await tester.pumpWidget(
        ChangeNotifierProvider<AuthProvider>.value(
          value: session(),
          child: MaterialApp(home: CompareScreen(friend: Friend(id: 'u2', name: 'Ana'))),
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('Marta ve la gráfica con los músculos y las barras de las dos', (tester) async {
      await open(tester);

      expect(called, contains('GET /users/me/friends/u2/compare?days=30'));
      expect(find.byType(BarChart), findsOneWidget);
      // Cada músculo con el volumen de Marta y el de Ana
      expect(find.text('Tú 500 · Ana 960'), findsOneWidget);
      expect(find.text('Pecho'), findsWidgets);
    });

    testWidgets('al elegir la última semana, la gráfica se actualiza', (tester) async {
      answer = (days) => days == 7 ? reply(volumes: {'CHEST': [100, 200]}) : reply(volumes: {'CHEST': [500, 960]});
      await open(tester);
      expect(find.text('Tú 500 · Ana 960'), findsOneWidget);

      await tester.tap(find.text('Última semana'));
      await tester.pumpAndSettle();

      expect(called, contains('GET /users/me/friends/u2/compare?days=7'));
      expect(find.text('Tú 100 · Ana 200'), findsOneWidget);
      expect(find.text('Tú 500 · Ana 960'), findsNothing);
    });

    testWidgets('sin entrenamientos, un mensaje en vez de la gráfica vacía', (tester) async {
      answer = (days) => reply();
      await open(tester);

      expect(find.text('Ninguna de las dos ha entrenado en este periodo'), findsOneWidget);
      expect(find.byType(BarChart), findsNothing);
    });

    testWidgets('si la API da error, se enseña su mensaje', (tester) async {
      answer = (days) => throw ApiException('not found', 404);
      await open(tester);

      expect(find.text('not found'), findsOneWidget);
      expect(find.byType(BarChart), findsNothing);
    });
  });

  testWidgets('en Amigos, el botón Comparar abre la comparación con esa amiga', (tester) async {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({'token': 't', 'refreshToken': 'r'});
    final called = <String>[];
    final auth = AuthProvider(
      httpRequest: (path, {method = 'GET', body, token}) async {
        called.add('$method $path');

        if (path.contains('/compare')) return reply(volumes: {'CHEST': [500, 960]});
        return {
          'friends': [
            {'_id': 'u2', 'name': 'Ana'}
          ],
          'requests': [],
          'sent': [],
        };
      },
    );
    auth.user = User(id: 'u1', name: 'Marta', email: 'marta@example.com', role: 'USER');
    auth.token = 't';
    auth.refreshToken = 'r';

    await tester.pumpWidget(ChangeNotifierProvider<AuthProvider>.value(value: auth, child: const MaterialApp(home: FriendsScreen())));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Comparar'));
    await tester.pumpAndSettle();

    expect(find.text('Comparar con Ana'), findsOneWidget);
    expect(called, contains('GET /users/me/friends/u2/compare?days=30'));
    expect(find.byType(BarChart), findsOneWidget);
  });
}
