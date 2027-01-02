import 'package:app_spotter/models/user.dart';
import 'package:app_spotter/providers/auth_provider.dart';
import 'package:app_spotter/screens/profile_edit_screen.dart';
import 'package:app_spotter/utils/weight_goal.dart';
import 'package:app_spotter/widgets/access_field.dart';
import 'package:app_spotter/widgets/profile/goals_section.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

// El objetivo de peso corporal: el número, el perfil y lo que le falta para llegar (issue #375)
void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({'token': 't', 'refreshToken': 'r'});
  });

  group('lógica del objetivo de peso', () {
    test('vacío vale y un peso entre 20 y 400 también, con coma o con punto', () {
      expect(weightGoalError(''), isNull);
      expect(weightGoalError('  '), isNull);
      for (final text in ['20', '64', '62,5', '62.5', '400']) {
        expect(weightGoalError(text), isNull, reason: text);
      }
    });

    test('rechaza lo que la API rechazaría', () {
      for (final text in ['10', '0', '19,5', '401', 'mucho', '-64']) {
        expect(weightGoalError(text), isNotNull, reason: text);
      }
      expect(weightGoalError('10'), 'Escribe un objetivo entre 20 y 400 kg');
    });

    test('dice lo que le falta, o que ya ha llegado', () {
      expect(weightGoalMessage(goalKg: 64, weightKg: 68), 'Te faltan 4 kg');
      expect(weightGoalMessage(goalKg: 64, weightKg: 64), 'Has llegado a tu objetivo');
      // Da igual si el objetivo es bajar o subir
      expect(weightGoalMessage(goalKg: 70, weightKg: 68), 'Te faltan 2 kg');
      expect(weightGoalMessage(goalKg: 64, weightKg: 62.5), 'Te faltan 1,5 kg');
      // Sin objetivo o sin saber cuánto pesa no hay nada que decir
      expect(weightGoalMessage(goalKg: null, weightKg: 68), isNull);
      expect(weightGoalMessage(goalKg: 64, weightKg: null), isNull);
    });
  });

  group('usuario', () {
    test('lee el objetivo de la API y lo guarda en el móvil', () {
      final user = User.fromJson({'_id': 'u1', 'name': 'Marta', 'email': 'marta@example.com', 'role': 'USER', 'weightKg': 68, 'weightGoalKg': 64});

      expect(user.weightGoalKg, 64);
      expect(user.toJson()['weightGoalKg'], 64);
    });

    test('sin objetivo no sale en el JSON', () {
      final user = User.fromJson({'_id': 'u1', 'name': 'Marta', 'email': 'marta@example.com'});

      expect(user.weightGoalKg, isNull);
      expect(user.toJson().containsKey('weightGoalKg'), isFalse);
    });
  });

  group('Editar perfil', () {
    late List<Map<String, dynamic>?> bodies;

    setUp(() => bodies = []);

    AuthProvider session({double? weightKg, double? weightGoalKg}) {
      final auth = AuthProvider(
        httpRequest: (path, {method = 'GET', body, token}) async {
          bodies.add(body);
          return {
            'user': {
              '_id': 'u1',
              'name': 'Marta',
              'email': 'marta@example.com',
              'role': 'USER',
              'weightKg': body?['weightKg'],
              'weightGoalKg': body?['weightGoalKg'],
            },
          };
        },
      );
      auth.user = User(id: 'u1', name: 'Marta', email: 'marta@example.com', role: 'USER', weightKg: weightKg, weightGoalKg: weightGoalKg);
      auth.token = 't';
      auth.refreshToken = 'r';
      return auth;
    }

    Future<void> open(WidgetTester tester, AuthProvider auth) async {
      await tester.pumpWidget(ChangeNotifierProvider<AuthProvider>.value(value: auth, child: const MaterialApp(home: ProfileEditScreen())));
    }

    Finder field() => find.descendant(of: find.widgetWithText(AccessField, 'Objetivo de peso (kg)'), matching: find.byType(TextFormField));

    testWidgets('sale con el objetivo de ahora', (tester) async {
      await open(tester, session(weightGoalKg: 64));

      expect(find.widgetWithText(TextFormField, '64'), findsOneWidget);
    });

    testWidgets('Marta escribe 64 y guarda: se manda el objetivo de peso', (tester) async {
      final auth = session(weightKg: 68);
      await open(tester, auth);

      await tester.enterText(field(), '64');
      await tester.ensureVisible(find.text('Guardar'));
      await tester.tap(find.text('Guardar'));
      await tester.pumpAndSettle();

      expect(bodies.single, {'name': 'Marta', 'email': 'marta@example.com', 'weightKg': 68, 'weightGoalKg': 64});
      expect(auth.user!.weightGoalKg, 64);
    });

    testWidgets('un objetivo de 10 enseña un mensaje y no se guarda', (tester) async {
      await open(tester, session(weightKg: 68));

      await tester.enterText(field(), '10');
      await tester.ensureVisible(find.text('Guardar'));
      await tester.tap(find.text('Guardar'));
      await tester.pumpAndSettle();

      expect(find.text('Escribe un objetivo entre 20 y 400 kg'), findsOneWidget);
      expect(bodies, isEmpty);
    });
  });

  group('Perfil', () {
    Future<void> openGoals(WidgetTester tester, {double? weightKg, double? weightGoalKg}) async {
      final auth = AuthProvider(httpRequest: (path, {method = 'GET', body, token}) async => <String, dynamic>{});
      auth.user = User(id: 'u1', name: 'Marta', email: 'marta@example.com', role: 'USER', weightKg: weightKg, weightGoalKg: weightGoalKg);

      await tester.pumpWidget(ChangeNotifierProvider<AuthProvider>.value(
        value: auth,
        child: MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: GoalsSection(weeklyGoal: 3, reminder: const SizedBox(), onSaved: () {}, weightKg: weightKg, weightGoalKg: weightGoalKg),
            ),
          ),
        ),
      ));
      await tester.pumpAndSettle();
    }

    testWidgets('enseña el objetivo y lo que le falta', (tester) async {
      await openGoals(tester, weightKg: 68, weightGoalKg: 64);

      expect(find.text('Objetivo de peso'), findsOneWidget);
      expect(find.text('64 kg'), findsOneWidget);
      expect(find.text('Te faltan 4 kg'), findsOneWidget);
    });

    testWidgets('dice que ha llegado cuando pesa lo que se propuso', (tester) async {
      await openGoals(tester, weightKg: 64, weightGoalKg: 64);

      expect(find.text('Has llegado a tu objetivo'), findsOneWidget);
    });

    testWidgets('sin objetivo no sale el apartado', (tester) async {
      await openGoals(tester, weightKg: 68);

      expect(find.text('Objetivo de peso'), findsNothing);
      expect(find.byKey(const ValueKey('weight-goal')), findsNothing);
    });
  });
}
