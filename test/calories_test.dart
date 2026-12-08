// Este archivo usa widgets de material.dart, que Flutter marca como obsoleto (el mismo aviso que
// tiene el resto de la app). Se silencia aquí para que este test no sume incidencias nuevas.
// ignore_for_file: deprecated_member_use

import 'package:app_spotter/models/progress.dart';
import 'package:app_spotter/models/user.dart';
import 'package:app_spotter/providers/auth_provider.dart';
import 'package:app_spotter/screens/profile_edit_screen.dart';
import 'package:app_spotter/screens/session_detail_screen.dart';
import 'package:app_spotter/utils/weight_input.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

// Las calorías de un entreno: el peso del usuario, el campo de peso del perfil y el detalle del entreno.
void main() {
  group('el peso del usuario', () {
    test('la API lo manda y se lee; si no viene, queda en null', () {
      final base = {'_id': 'u1', 'name': 'Marta', 'email': 'marta@example.com', 'role': 'USER'};

      expect(User.fromJson({...base, 'weightKg': 62}).weightKg, 62);
      expect(User.fromJson({...base, 'weightKg': 62.5}).weightKg, 62.5);
      expect(User.fromJson(base).weightKg, isNull);
    });

    test('se guarda y se recupera del móvil', () {
      final user = User(id: 'u1', name: 'Marta', email: 'marta@example.com', role: 'USER', weightKg: 62.5);

      expect(User.fromJson(user.toJson()).weightKg, 62.5);
    });

    test('se escribe con coma o con punto', () {
      expect(parseWeightKg('62,5'), 62.5);
      expect(parseWeightKg(' 62.5 '), 62.5);
      expect(parseWeightKg('mucho'), isNull);
    });

    test('un peso fuera de 20 a 400 kg o que no es un número da error; vacío vale', () {
      expect(weightError(''), isNull);
      expect(weightError('62'), isNull);
      expect(weightError('-5'), isNotNull);
      expect(weightError('19'), isNotNull);
      expect(weightError('401'), isNotNull);
      expect(weightError('abc'), isNotNull);
    });
  });

  test('un entreno de la API trae las calorías, y si no hay peso son null', () {
    final json = {'_id': 's1', 'startedAt': '2026-11-20T18:00:00.000Z', 'exercises': <dynamic>[]};

    expect(TrainingSession.fromJson({...json, 'caloriesBurned': 300}).caloriesBurned, 300);
    expect(TrainingSession.fromJson({...json, 'caloriesBurned': null}).caloriesBurned, isNull);
    expect(TrainingSession.fromJson(json).caloriesBurned, isNull);
  });

  test('un ejercicio de la API trae sus calorías, y si no hay peso son null', () {
    Map<String, dynamic> session(dynamic kcal) => {
          '_id': 's1',
          'startedAt': '2026-11-20T18:00:00.000Z',
          'exercises': [
            {
              'exercise': {'_id': 'e1', 'name': 'Sentadilla'},
              'sets': [
                {'reps': 10, 'weight': 60}
              ],
              'caloriesBurned': kcal,
            },
          ],
        };

    expect(TrainingSession.fromJson(session(54)).exercises.single.caloriesBurned, 54);
    expect(TrainingSession.fromJson(session(null)).exercises.single.caloriesBurned, isNull);
  });

  group('detalle del entreno', () {
    Widget detail(int? calories) => MaterialApp(
          home: SessionDetailScreen(
            session: TrainingSession(id: 's1', workoutId: null, startedAt: DateTime(2026, 11, 20), exercises: [], caloriesBurned: calories),
            routineName: 'Pierna',
          ),
        );

    testWidgets('con peso se ven las calorías, marcadas como aproximadas', (tester) async {
      await tester.pumpWidget(detail(300));

      expect(find.text('300 kcal (aproximadas)'), findsOneWidget);
      expect(find.textContaining('Pon tu peso'), findsNothing);
    });

    testWidgets('las calorías salen junto a cada ejercicio, y el que no las tiene no enseña nada', (tester) async {
      await tester.pumpWidget(MaterialApp(
        home: SessionDetailScreen(
          session: TrainingSession(
            id: 's1',
            workoutId: null,
            startedAt: DateTime(2026, 11, 20),
            caloriesBurned: 100,
            exercises: [
              SessionExercise(name: 'Sentadilla', sets: [SessionSet(reps: 10, weight: 60)], caloriesBurned: 54),
              SessionExercise(name: 'Prensa de piernas', sets: [SessionSet(reps: 12, weight: 100)], caloriesBurned: 46),
              SessionExercise(name: 'Plancha', sets: [SessionSet(reps: 1, weight: 0)]),
            ],
          ),
          routineName: 'Pierna',
        ),
      ));

      expect(find.text('54 kcal'), findsOneWidget);
      expect(find.text('46 kcal'), findsOneWidget);
      // Solo hay tres textos con kcal: el total del entreno y los dos ejercicios con calorías
      expect(find.textContaining('kcal'), findsNWidgets(3));
    });

    testWidgets('sin peso se ve un aviso en lugar de las calorías', (tester) async {
      await tester.pumpWidget(detail(null));

      expect(find.textContaining('Pon tu peso'), findsOneWidget);
      expect(find.textContaining('kcal'), findsNothing);
    });
  });

  group('peso en Editar perfil', () {
    late List<Map<String, dynamic>?> bodies;

    setUp(() {
      SharedPreferences.setMockInitialValues({});
      FlutterSecureStorage.setMockInitialValues({'token': 't', 'refreshToken': 'r'});
      bodies = [];
    });

    AuthProvider session({double? weightKg}) {
      final auth = AuthProvider(
        httpRequest: (path, {method = 'GET', body, token}) async {
          bodies.add(body);
          return {
            'user': {'_id': 'u1', 'name': 'Marta', 'email': 'marta@example.com', 'role': 'USER', 'weightKg': body?['weightKg']},
          };
        },
      );
      auth.user = User(id: 'u1', name: 'Marta', email: 'marta@example.com', role: 'USER', weightKg: weightKg);
      auth.token = 't';
      auth.refreshToken = 'r';
      return auth;
    }

    Future<void> open(WidgetTester tester, AuthProvider auth) async {
      await tester.pumpWidget(
        ChangeNotifierProvider<AuthProvider>.value(
          value: auth,
          child: const MaterialApp(home: ProfileEditScreen()),
        ),
      );
    }

    testWidgets('sale con el peso de ahora', (tester) async {
      await open(tester, session(weightKg: 62));

      expect(find.widgetWithText(TextFormField, '62'), findsOneWidget);
    });

    testWidgets('Marta escribe 62,5 y guarda: se manda el peso', (tester) async {
      final auth = session();
      await open(tester, auth);

      // Hay dos campos vacíos (peso y objetivo): se elige el del peso por su etiqueta
      await tester.enterText(find.widgetWithText(TextFormField, 'Peso (kg)'), '62,5');
      await tester.ensureVisible(find.text('Guardar'));
      await tester.tap(find.text('Guardar'));
      await tester.pumpAndSettle();

      expect(bodies.single, {'name': 'Marta', 'email': 'marta@example.com', 'weightKg': 62.5});
      expect(auth.user!.weightKg, 62.5);
    });

    testWidgets('un peso negativo enseña un mensaje y no se guarda', (tester) async {
      await open(tester, session());

      await tester.enterText(find.widgetWithText(TextFormField, 'Peso (kg)'), '-5');
      await tester.ensureVisible(find.text('Guardar'));
      await tester.tap(find.text('Guardar'));
      await tester.pumpAndSettle();

      expect(find.text('Escribe un peso entre 20 y 400 kg'), findsOneWidget);
      expect(bodies, isEmpty);
    });
  });
}
