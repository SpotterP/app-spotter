// El mismo aviso de material.dart que tiene el resto de la app
// ignore_for_file: deprecated_member_use

import 'package:app_spotter/providers/auth_provider.dart';
import 'package:app_spotter/screens/my_sessions_screen.dart';
import 'package:app_spotter/screens/session_detail_screen.dart';
import 'package:app_spotter/services/http_client.dart';
import 'package:app_spotter/widgets/recent_sessions_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

// Mis entrenos en el Perfil: los últimos, la lista entera por páginas, el vacío y el error
void main() {
  late int total;
  late bool offline;
  late List<String> calls;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({'token': 't', 'refreshToken': 'r'});
    total = 3;
    offline = false;
    calls = [];
  });

  // El entreno número 0 es el más reciente
  Map<String, dynamic> session(int i) => {
        '_id': 's$i',
        'workout': i == 0 ? 'w1' : null,
        'startedAt': DateTime(2026, 12, 5, 10).subtract(Duration(days: i)).toIso8601String(),
        'finishedAt': DateTime(2026, 12, 5, 11).subtract(Duration(days: i)).toIso8601String(),
        'exercises': [],
      };

  Future<void> open(WidgetTester tester, Widget child) async {
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final auth = AuthProvider(
      httpRequest: (path, {method = 'GET', body, token}) async {
        if (offline) throw ApiException('No hay conexión con el servidor', 0);
        calls.add(path);

        if (path == '/users/me/workouts') {
          return {
            'workouts': [
              {'_id': 'w1', 'name': 'Pierna'}
            ]
          };
        }

        // El detalle pide el entrenamiento suelto para sus fotos
        if (!path.contains('?')) return {'session': {'photos': []}};

        final page = int.parse(Uri.parse(path).queryParameters['page']!);
        final limit = int.parse(Uri.parse(path).queryParameters['limit']!);
        return {
          'sessions': [for (var i = (page - 1) * limit; i < total && i < page * limit; i++) session(i)],
          'pagination': {
            'page': page,
            'limit': limit,
            'total': total,
            'totalPages': (total / limit).ceil(),
            'hasNextPage': page * limit < total,
          },
        };
      },
    );
    auth.token = 't';
    auth.refreshToken = 'r';

    await tester.pumpWidget(
        ChangeNotifierProvider.value(value: auth, child: MaterialApp(home: child)));
    await tester.pumpAndSettle();
  }

  const card = Scaffold(body: SingleChildScrollView(child: RecentSessionsCard()));

  testWidgets('en el perfil salen los entrenos con su fecha y su rutina, y se abre uno', (tester) async {
    await open(tester, card);

    expect(find.text('Pierna'), findsOneWidget);
    expect(find.text('5/12/2026'), findsOneWidget);
    expect(find.text('Entrenamiento libre'), findsNWidgets(2));
    expect(tester.getTopLeft(find.text('5/12/2026')).dy,
        lessThan(tester.getTopLeft(find.text('4/12/2026')).dy));
    expect(find.text('Ver todos mis entrenos'), findsNothing);

    await tester.tap(find.text('Pierna'));
    await tester.pumpAndSettle();
    expect(find.byType(SessionDetailScreen), findsOneWidget);
  });

  testWidgets('sin entrenos anima a entrenar', (tester) async {
    total = 0;
    await open(tester, card);

    expect(find.textContaining('Anímate a empezar uno'), findsOneWidget);
  });

  testWidgets('sin conexión sale el error y se puede reintentar', (tester) async {
    offline = true;
    await open(tester, card);

    expect(find.textContaining('No hay conexión con el servidor'), findsOneWidget);

    offline = false;
    await tester.tap(find.text('Reintentar'));
    await tester.pumpAndSettle();
    expect(find.text('Pierna'), findsOneWidget);
  });

  testWidgets('con más de 20, al llegar al final se cargan más', (tester) async {
    total = 25;
    await open(tester, card);
    await tester.tap(find.text('Ver todos mis entrenos'));
    await tester.pumpAndSettle();

    expect(find.byType(MySessionsScreen), findsOneWidget);
    calls.clear();

    // El más viejo es el 11/11/2026: solo está en la segunda página
    await tester.scrollUntilVisible(find.text('11/11/2026'), 400,
        scrollable: find.descendant(
            of: find.byType(MySessionsScreen), matching: find.byType(Scrollable)));
    await tester.pumpAndSettle();

    expect(calls, ['/users/me/sessions?page=2&limit=20']);
    expect(find.text('11/11/2026'), findsOneWidget);
  });
}
