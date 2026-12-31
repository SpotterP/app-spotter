import 'package:app_spotter/models/user.dart';
import 'package:app_spotter/providers/auth_provider.dart';
import 'package:app_spotter/screens/meals_screen.dart';
import 'package:app_spotter/screens/profile_edit_screen.dart';
import 'package:app_spotter/utils/calorie_goal.dart';
import 'package:app_spotter/widgets/access_field.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

// El objetivo diario de calorías: el número, el perfil y lo que queda en Comidas
// A las 17:30 no toca ninguna comida: salen las cuatro franjas sin la tarjeta dorada
DateTime quietHour() {
  final today = DateTime.now();
  return DateTime(today.year, today.month, today.day, 17, 30);
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({'token': 't', 'refreshToken': 'r'});
  });

  group('lógica del objetivo', () {
    test('vacío vale y un entero entre 500 y 10000 también', () {
      expect(calorieGoalError(''), isNull);
      expect(calorieGoalError('  '), isNull);
      for (final text in ['500', '2500', '10000']) {
        expect(calorieGoalError(text), isNull);
      }
    });

    test('rechaza lo que la API rechazaría', () {
      for (final text in ['0', '100', '499', '10001', '2500,5', '2500.5', 'mucho', '-2500']) {
        expect(calorieGoalError(text), isNotNull, reason: text);
      }
    });

    test('dice lo que queda o lo que se ha pasado', () {
      expect(goalMessage(1800, 2500), 'Te quedan 700 kcal');
      expect(goalMessage(2500, 2500), 'Te quedan 0 kcal');
      expect(goalMessage(2800, 2500), 'Te has pasado 300 kcal');
    });
  });

  group('usuario', () {
    test('lee el objetivo de la API y lo guarda en el móvil', () {
      final user = User.fromJson({'_id': 'u1', 'name': 'Marta', 'email': 'marta@example.com', 'role': 'USER', 'calorieGoal': 2500});

      expect(user.calorieGoal, 2500);
      expect(user.toJson()['calorieGoal'], 2500);
    });

    test('sin objetivo no sale en el JSON', () {
      final user = User.fromJson({'_id': 'u1', 'name': 'Marta', 'email': 'marta@example.com'});

      expect(user.calorieGoal, isNull);
      expect(user.toJson().containsKey('calorieGoal'), isFalse);
    });
  });

  group('Editar perfil', () {
    late List<Map<String, dynamic>?> bodies;

    setUp(() => bodies = []);

    AuthProvider session({int? calorieGoal}) {
      final auth = AuthProvider(
        httpRequest: (path, {method = 'GET', body, token}) async {
          bodies.add(body);
          return {
            'user': {'_id': 'u1', 'name': 'Marta', 'email': 'marta@example.com', 'role': 'USER', 'calorieGoal': body?['calorieGoal']},
          };
        },
      );
      auth.user = User(id: 'u1', name: 'Marta', email: 'marta@example.com', role: 'USER', calorieGoal: calorieGoal);
      auth.token = 't';
      auth.refreshToken = 'r';
      return auth;
    }

    Future<void> open(WidgetTester tester, AuthProvider auth) async {
      await tester.pumpWidget(ChangeNotifierProvider<AuthProvider>.value(value: auth, child: const MaterialApp(home: ProfileEditScreen())));
    }

    testWidgets('sale con el objetivo de ahora', (tester) async {
      await open(tester, session(calorieGoal: 2500));

      expect(find.widgetWithText(TextFormField, '2500'), findsOneWidget);
    });

    testWidgets('Marta escribe 2500 y guarda: se manda el objetivo', (tester) async {
      final auth = session();
      await open(tester, auth);

      await tester.enterText(find.descendant(of: find.widgetWithText(AccessField, 'Objetivo de calorías al día'), matching: find.byType(TextFormField)), '2500');
      await tester.ensureVisible(find.text('Guardar'));
      await tester.tap(find.text('Guardar'));
      await tester.pumpAndSettle();

      expect(bodies.single, {'name': 'Marta', 'email': 'marta@example.com', 'calorieGoal': 2500});
      expect(auth.user!.calorieGoal, 2500);
    });

    testWidgets('un objetivo de 100 enseña un mensaje y no se guarda', (tester) async {
      await open(tester, session());

      await tester.enterText(find.descendant(of: find.widgetWithText(AccessField, 'Objetivo de calorías al día'), matching: find.byType(TextFormField)), '100');
      await tester.ensureVisible(find.text('Guardar'));
      await tester.tap(find.text('Guardar'));
      await tester.pumpAndSettle();

      expect(find.text('Escribe un objetivo entero entre 500 y 10000 kcal'), findsOneWidget);
      expect(bodies, isEmpty);
    });
  });

  group('Comidas', () {
    AuthProvider session({int? calorieGoal, required int total}) {
      final auth = AuthProvider(
        httpRequest: (path, {method = 'GET', body, token}) async {
          if (path.startsWith('/users/me/meals') && method == 'GET') {
            final meal = {
              '_id': 'm1',
              'food': {'_id': 'f1', 'name': 'Arroz cocido', 'caloriesPer100g': 130},
              'grams': 100,
              'date': 'hoy',
              'calories': total,
            };
            return {'date': 'hoy', 'meals': total == 0 ? [] : [meal], 'totalCalories': total};
          }
          return {'foods': []};
        },
      );
      auth.user = User(id: 'u1', name: 'Marta', email: 'marta@example.com', role: 'USER', calorieGoal: calorieGoal);
      auth.token = 't';
      auth.refreshToken = 'r';
      return auth;
    }

    Future<void> open(WidgetTester tester, AuthProvider auth) async {
      await tester.pumpWidget(ChangeNotifierProvider<AuthProvider>.value(value: auth, child: const MaterialApp(home: MealsScreen(now: quietHour))));
      await tester.pumpAndSettle();
    }

    testWidgets('Marta con objetivo 2500 y 1800 kcal ve cuánto le queda', (tester) async {
      await open(tester, session(calorieGoal: 2500, total: 1800));

      expect(find.text('Te quedan'), findsOneWidget);
      expect(find.text('700'), findsOneWidget);
      expect(find.text('kcal de las 2.500 de hoy'), findsOneWidget);
    });

    testWidgets('si se pasa, ve cuántas kcal de más', (tester) async {
      await open(tester, session(calorieGoal: 2500, total: 2800));

      expect(find.text('Te has pasado'), findsOneWidget);
      expect(find.text('300'), findsOneWidget);
    });

    testWidgets('sin objetivo ve el total y un aviso para ponerlo', (tester) async {
      await open(tester, session(total: 1800));

      expect(find.text('1.800'), findsOneWidget);
      expect(find.textContaining('Pon tu objetivo de calorías en tu perfil'), findsOneWidget);
      expect(find.textContaining('Te quedan'), findsNothing);
    });

    testWidgets('un día sin comidas también enseña el objetivo', (tester) async {
      tester.view.physicalSize = const Size(800, 1600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await open(tester, session(calorieGoal: 2500, total: 0));

      expect(find.text('Sin apuntar'), findsNWidgets(4));
      expect(find.text('2.500'), findsOneWidget);
    });
  });
}
