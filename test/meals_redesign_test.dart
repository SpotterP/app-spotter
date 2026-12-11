// ignore_for_file: deprecated_member_use

import 'package:app_spotter/models/user.dart';
import 'package:app_spotter/providers/auth_provider.dart';
import 'package:app_spotter/screens/meals_screen.dart';
import 'package:app_spotter/utils/meal_math.dart';
import 'package:app_spotter/widgets/meals_ring.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

// Comidas rediseñada: anillo de kcal, cuatro franjas con su + y Repetir de ayer.
void main() {
  test('los miles se escriben con punto y el anillo se rellena entre 0 y 1', () {
    expect(formatKcal(1450), '1.450');
    expect(formatKcal(2200), '2.200');
    expect(formatKcal(750), '750');
    expect(formatKcal(0), '0');
    expect(ringFraction(1450, 2200), closeTo(0.659, 0.001));
    expect(ringFraction(3000, 2200), 1);
    expect(ringFraction(500, null), 0);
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

    Future<void> open(WidgetTester tester, {int? goal = 2200}) async {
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

      await tester.pumpWidget(ChangeNotifierProvider<AuthProvider>.value(value: auth, child: const MaterialApp(home: MealsScreen())));
      await tester.pumpAndSettle();
    }

    testWidgets('el anillo enseña lo comido, el objetivo y cuánto queda', (tester) async {
      await open(tester);

      expect(find.byType(MealsRing), findsOneWidget);
      expect(find.text('445'), findsOneWidget);
      expect(find.text('de 2.200 kcal'), findsOneWidget);
      expect(find.text('Te quedan 1.755 kcal'), findsOneWidget);
    });

    testWidgets('sin objetivo el anillo avisa de que se pone en el perfil', (tester) async {
      await open(tester, goal: null);

      expect(find.textContaining('Pon tu objetivo de calorías en tu perfil'), findsOneWidget);
      expect(find.textContaining('Te quedan'), findsNothing);
    });

    testWidgets('salen las cuatro franjas con sus kcal y un + cada una', (tester) async {
      await open(tester);

      for (final name in ['Desayuno', 'Comida', 'Merienda', 'Cena']) {
        expect(find.text(name), findsOneWidget, reason: name);
        expect(find.byTooltip('Apuntar en $name'), findsOneWidget, reason: name);
      }
      // Desayuno y merienda suman lo suyo; comida y cena están vacías
      expect(find.text('195 kcal'), findsNWidgets(2)); // la franja y su comida
      expect(find.text('250 kcal'), findsNWidgets(2));
      expect(find.text('Sin apuntar todavía'), findsNWidgets(2));
    });

    testWidgets('cada franja resume lo comido con los nombres unidos por un punto medio', (tester) async {
      days[today] = [
        meal('m1', 'f1', 'Avena con leche', 50, 195, 'desayuno', today),
        meal('m3', 'f5', 'Plátano', 100, 90, 'desayuno', today),
      ];
      await open(tester);

      expect(find.text('Avena con leche · Plátano'), findsOneWidget);
    });

    testWidgets('el + de una franja abre el apuntado con esa franja elegida', (tester) async {
      await open(tester);
      expect(find.byIcon(Icons.search), findsNothing);

      await tester.tap(find.byTooltip('Apuntar en Cena'));
      await tester.pumpAndSettle();

      expect(find.byIcon(Icons.search), findsOneWidget);
      expect(find.text('Apuntar comida'), findsOneWidget);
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
      // El día se vuelve a pedir y el anillo sube (445 + las dos copias de 100 kcal de la API falsa)
      expect(find.text('645'), findsOneWidget);
    });

    testWidgets('si ayer no hay nada, Repetir de ayer lo dice y no apunta nada', (tester) async {
      days[yesterday] = [];
      await open(tester);

      await tester.tap(find.text('Repetir de ayer'));
      await tester.pumpAndSettle();

      expect(posted, isEmpty);
      expect(find.text('Ayer no apuntaste nada'), findsOneWidget);
    });

    testWidgets('el botón Apuntar comida está abajo y abre el apuntado', (tester) async {
      await open(tester);

      expect(find.byIcon(Icons.search), findsNothing);
      expect(find.widgetWithText(FilledButton, 'Apuntar comida'), findsOneWidget);
      await tester.tap(find.widgetWithText(FilledButton, 'Apuntar comida'));
      await tester.pumpAndSettle();

      expect(find.byIcon(Icons.search), findsOneWidget);
    });
  });
}
