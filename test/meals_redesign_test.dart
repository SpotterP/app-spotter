// ignore_for_file: deprecated_member_use

import 'package:app_spotter/models/user.dart';
import 'package:app_spotter/providers/auth_provider.dart';
import 'package:app_spotter/screens/add_meal_screen.dart';
import 'package:app_spotter/screens/meals_screen.dart';
import 'package:app_spotter/utils/meal_math.dart';
import 'package:app_spotter/widgets/meals/calorie_balance.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

// Comidas rediseñada: lo que queda en grande, la comida que toca, cuatro franjas con su + y repetir.
// A las 17:30 no toca ninguna comida: salen las cuatro franjas sin la tarjeta dorada
DateTime quietHour() {
  final today = DateTime.now();
  return DateTime(today.year, today.month, today.day, 17, 30);
}

void main() {
  test('los miles se escriben con punto y la barra se llena entre 0 y 1', () {
    expect(formatKcal(1450), '1.450');
    expect(formatKcal(2200), '2.200');
    expect(formatKcal(750), '750');
    expect(formatKcal(0), '0');
    expect(budgetFraction(1450, 2200), closeTo(0.659, 0.001));
    expect(budgetFraction(3000, 2200), 1);
    expect(budgetFraction(500, null), 0);
  });

  group('pantalla Comidas', () {
    final today = dayKey(DateTime.now());
    final yesterday = dayKey(DateTime.now().subtract(const Duration(days: 1)));

    Map<String, dynamic> meal(String id, String foodId, String name, int grams, int kcal, String time, String date) => {
          '_id': id,
          'food': {'_id': foodId, 'name': name, 'caloriesPer100g': 100},
          'grams': grams,
          'date': date,
          'calories': kcal,
          'mealTime': time,
        };

    late Map<String, List<Map<String, dynamic>>> days;
    late List<String> called;
    late List<Map<String, dynamic>> posted;

    setUp(() {
      SharedPreferences.setMockInitialValues({});
      FlutterSecureStorage.setMockInitialValues({'token': 't', 'refreshToken': 'r'});
      called = [];
      posted = [];
      days = {
        today: [
          meal('m1', 'f1', 'Avena', 50, 195, 'desayuno', today),
          meal('m2', 'f2', 'Yogur', 125, 250, 'snack', today),
        ],
        yesterday: [
          meal('y1', 'f3', 'Macarrones', 200, 700, 'comida', yesterday),
          meal('y2', 'f4', 'Ensalada', 100, 80, 'cena', yesterday),
        ],
      };
    });

    Future<void> open(WidgetTester tester, {int? goal = 2200, DateTime Function() now = quietHour}) async {
      tester.view.physicalSize = const Size(800, 2400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      final auth = AuthProvider(
        httpRequest: (path, {method = 'GET', body, token}) async {
          called.add('$method $path');
          if (path.startsWith('/users/me/meals?date=')) {
            final date = Uri.decodeQueryComponent(path.split('date=')[1]);
            final meals = days[date] ?? [];
            return {'date': date, 'meals': meals, 'totalCalories': meals.fold<int>(0, (s, m) => s + (m['calories'] as int))};
          }
          if (path == '/users/me/meals' && method == 'POST') {
            posted.add(body!);
            final added = meal('n${posted.length}', body['food'] as String, 'Copia', body['grams'] as int, 100, body['mealTime'] as String, body['date'] as String);
            days.putIfAbsent(body['date'] as String, () => []).add(added);
            return {'meal': added};
          }
          return {'foods': []};
        },
      );
      auth.user = User(id: 'u1', name: 'Marta', email: 'marta@example.com', role: 'USER', calorieGoal: goal);
      auth.token = 't';
      auth.refreshToken = 'r';

      await tester.pumpWidget(ChangeNotifierProvider<AuthProvider>.value(value: auth, child: MaterialApp(home: MealsScreen(now: now))));
      await tester.pumpAndSettle();
    }

    DateTime evening() {
      final t = DateTime.now();
      return DateTime(t.year, t.month, t.day, 18, 42);
    }

    testWidgets('salen lo que queda hoy, el objetivo y la barra', (tester) async {
      await open(tester);

      expect(find.byType(CalorieBalance), findsOneWidget);
      expect(find.text('Te quedan'), findsOneWidget);
      expect(find.text('1.755'), findsOneWidget);
      expect(find.text('kcal de las 2.200 de hoy'), findsOneWidget);
    });

    testWidgets('sin objetivo avisa de que se pone en el perfil', (tester) async {
      await open(tester, goal: null);

      expect(find.textContaining('Pon tu objetivo de calorías en tu perfil'), findsOneWidget);
      expect(find.textContaining('Te quedan'), findsNothing);
    });

    testWidgets('salen las cuatro franjas con sus kcal y un + cada una', (tester) async {
      await open(tester);

      for (final name in ['Desayuno', 'Comida', 'Snack', 'Cena']) {
        expect(find.text(name), findsOneWidget, reason: name);
        expect(find.byTooltip('Apuntar en $name'), findsOneWidget, reason: name);
      }
      expect(find.text('195 kcal'), findsNWidgets(2)); // la franja y su comida
      expect(find.text('250 kcal'), findsNWidgets(2));
      // Las vacías ofrecen repetir lo de ayer
      expect(find.text('Repetir: Macarrones'), findsOneWidget);
      expect(find.text('Repetir: Ensalada'), findsOneWidget);
    });

    testWidgets('el + de una franja abre el apuntado con esa franja elegida', (tester) async {
      await open(tester);

      await tester.tap(find.byTooltip('Apuntar en Cena'));
      await tester.pumpAndSettle();

      expect(tester.widget<AddMealScreen>(find.byType(AddMealScreen)).initialMealTime, 'cena');
    });

    testWidgets('por la tarde la tarjeta dorada pide la cena y deja repetir la de ayer', (tester) async {
      await open(tester, now: evening);

      expect(find.text('Son las 18:42'), findsOneWidget);
      expect(find.text('FALTA LA CENA'), findsOneWidget);
      expect(find.text('Te caben 1.755 kcal.'), findsOneWidget);
      expect(find.text('Apuntar la cena'), findsOneWidget);
      expect(find.byTooltip('Apuntar en Cena'), findsNothing);

      await tester.tap(find.text('Cenar lo mismo que ayer'));
      await tester.pumpAndSettle();

      expect(posted.map((b) => [b['food'], b['grams'], b['date'], b['mealTime']]).toList(), [
        ['f4', 100, today, 'cena'],
      ]);
      expect(find.text('FALTA LA CENA'), findsNothing);
    });

    testWidgets('Repetir de ayer copia las comidas de ayer a hoy con sus gramos y franja', (tester) async {
      await open(tester);

      await tester.tap(find.text('Repetir de ayer'));
      await tester.pumpAndSettle();

      expect(called, contains('GET /users/me/meals?date=$yesterday'));
      expect(posted.map((b) => [b['food'], b['grams'], b['date'], b['mealTime']]).toList(), [
        ['f3', 200, today, 'comida'],
        ['f4', 100, today, 'cena'],
      ]);
      // El día se vuelve a pedir: 445 más las dos copias de 100 kcal de la API falsa
      expect(find.text('1.555'), findsOneWidget);
    });

    testWidgets('si ayer no hay nada, Repetir de ayer lo dice y no apunta nada', (tester) async {
      days[yesterday] = [];
      await open(tester);

      await tester.tap(find.text('Repetir de ayer'));
      await tester.pumpAndSettle();

      expect(posted, isEmpty);
      expect(find.text('Ayer no apuntaste nada'), findsOneWidget);
    });
  });
}
