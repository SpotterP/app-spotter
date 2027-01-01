// QA #355 (S9): el botón de añadir un resultado del catálogo se anuncia con un texto en español
// que nombra el alimento (tooltip y semántica), no como un botón vacío.
// ignore_for_file: deprecated_member_use

import 'package:app_spotter/providers/auth_provider.dart';
import 'package:app_spotter/screens/add_meal_screen.dart';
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

  Future<void> search(WidgetTester tester, String query) async {
    final auth = AuthProvider(httpRequest: (path, {method = 'GET', body, token}) async {
      if (path.startsWith('/foods?')) {
        return {
          'foods': [
            {'_id': 'f1', 'name': 'Pollo a la plancha', 'caloriesPer100g': 165},
          ]
        };
      }
      return {'date': '2026-12-10', 'meals': [], 'totalCalories': 0};
    });
    auth.token = 't';
    auth.refreshToken = 'r';

    tester.view.physicalSize = const Size(800, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(ChangeNotifierProvider<AuthProvider>.value(
      value: auth,
      child: const MaterialApp(home: Scaffold(body: SingleChildScrollView(child: AddMealSheet(date: '2026-12-10')))),
    ));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('meal-text')), query);
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
  }

  testWidgets('el resultado del catálogo tiene tooltip que nombra el alimento', (tester) async {
    await search(tester, 'pollo');

    expect(find.byTooltip('Añadir Pollo a la plancha'), findsOneWidget);
  });

  testWidgets('el resultado del catálogo se anuncia con el alimento en la semántica', (tester) async {
    await search(tester, 'pollo');

    expect(
      find.byWidgetPredicate((w) => w is Semantics && w.properties.label == 'Añadir Pollo a la plancha'),
      findsOneWidget,
    );
  });
}