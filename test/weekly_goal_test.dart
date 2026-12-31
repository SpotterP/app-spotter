import 'package:app_spotter/models/user.dart';
import 'package:app_spotter/providers/auth_provider.dart';
import 'package:app_spotter/screens/profile_edit_screen.dart';
import 'package:app_spotter/widgets/access_field.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

// Cambiar el objetivo de entrenos por semana en Editar perfil.
void main() {
  late List<Map<String, dynamic>?> bodies;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({'token': 't', 'refreshToken': 'r'});
    bodies = [];
  });

  Future<AuthProvider> open(WidgetTester tester) async {
    final auth = AuthProvider(
      httpRequest: (path, {method = 'GET', body, token}) async {
        bodies.add(body);
        return {
          'user': {'_id': 'u1', 'name': 'Marta', 'email': 'marta@example.com', 'role': 'USER', 'weeklyGoal': body?['weeklyGoal'] ?? 3},
        };
      },
    );
    auth.user = User(id: 'u1', name: 'Marta', email: 'marta@example.com', role: 'USER', weeklyGoal: 3);
    auth.token = 't';
    auth.refreshToken = 'r';

    await tester.pumpWidget(ChangeNotifierProvider.value(value: auth, child: const MaterialApp(home: ProfileEditScreen())));
    return auth;
  }

  Finder field() => find.descendant(of: find.widgetWithText(AccessField, 'Entrenos por semana'), matching: find.byType(TextFormField));

  Future<void> save(WidgetTester tester) async {
    await tester.ensureVisible(find.text('Guardar'));
    await tester.tap(find.text('Guardar'));
    await tester.pumpAndSettle();
  }

  testWidgets('cambio mi objetivo de 3 a 4 y se guarda', (tester) async {
    final auth = await open(tester);

    await tester.enterText(field(), '4');
    await save(tester);

    expect(bodies.single!['weeklyGoal'], 4);
    expect(auth.user!.weeklyGoal, 4);
  });

  testWidgets('con un 0 veo un error y no se guarda', (tester) async {
    await open(tester);

    await tester.enterText(field(), '0');
    await save(tester);

    expect(find.text('Pon un número de 1 a 7'), findsOneWidget);
    expect(bodies, isEmpty);
  });
}
