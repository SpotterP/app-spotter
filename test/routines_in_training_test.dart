import 'package:app_spotter/models/user.dart';
import 'package:app_spotter/models/workout.dart';
import 'package:app_spotter/providers/auth_provider.dart';
import 'package:app_spotter/screens/training_screen.dart';
import 'package:app_spotter/services/training_draft_store.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

// Las rutinas dentro de la pestaña Entrenar
void main() {
  late List<Map<String, dynamic>> workouts;
  late List<String> called;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    TrainingDraftStore.current.value = null;
    called = [];
    workouts = [];
  });

  Map<String, dynamic> workout(String id, String name, {List<String> days = const []}) => {
        '_id': id,
        'name': name,
        'days': days,
        'exercises': [
          {'exercise': {'_id': 'e-$id', 'name': 'Sentadilla $name'}, 'sets': 3, 'reps': 10},
        ],
      };

  Future<void> open(WidgetTester tester) async {
    tester.view.physicalSize = const Size(360, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final auth = AuthProvider(httpRequest: (path, {method = 'GET', body, token}) async {
      called.add('$method $path');
      if (method == 'POST') workouts.add(workout('new', body!['name'] as String));
      return {'workouts': workouts, 'workout': workouts.isEmpty ? null : workouts.last, 'sessions': <dynamic>[]};
    });
    auth.user = User(id: 'u1', name: 'Marta', email: 'marta@example.com', role: 'USER');
    auth.token = 't';
    auth.refreshToken = 'r';

    await tester.pumpWidget(ChangeNotifierProvider<AuthProvider>.value(value: auth, child: const MaterialApp(home: TrainingScreen())));
    await tester.pumpAndSettle();
  }

  testWidgets('salen mis rutinas con sus ejercicios, la de hoy la primera', (tester) async {
    final today = weekDays[DateTime.now().weekday - 1].$1;
    workouts = [workout('1', 'Pecho'), workout('2', 'Pierna', days: [today])];

    await open(tester);

    expect(find.text('Sentadilla Pierna'), findsOneWidget);
    expect(find.text('Hoy toca'), findsOneWidget);
    expect(tester.getTopLeft(find.text('Pierna')).dy, lessThan(tester.getTopLeft(find.text('Pecho')).dy));
    expect(tester.takeException(), isNull);
  });

  testWidgets('Empezar rutina abre el entrenamiento con sus ejercicios', (tester) async {
    workouts = [workout('1', 'Pierna')];
    await open(tester);

    await tester.tap(find.text('Empezar rutina'));
    await tester.pumpAndSettle();

    expect(find.byTooltip('Minimizar'), findsOneWidget);
    expect(find.text('Sentadilla Pierna'), findsWidgets);
  });

  testWidgets('sin rutinas hay un mensaje, y Nueva rutina la crea', (tester) async {
    await open(tester);
    expect(find.text('Todavía no tienes rutinas. Crea una para empezar.'), findsOneWidget);

    await tester.tap(find.text('Nueva rutina'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Espalda');
    await tester.tap(find.text('Crear'));
    await tester.pumpAndSettle();

    expect(called, contains('POST /users/me/workouts'));
    expect(find.text('Espalda'), findsOneWidget);
  });

  testWidgets('desde su menú se puede borrar, con confirmación', (tester) async {
    workouts = [workout('1', 'Pierna')];
    await open(tester);

    await tester.tap(find.byTooltip('Opciones de la rutina'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Borrar'));
    await tester.pumpAndSettle();
    workouts = [];
    await tester.tap(find.text('Borrar').last);
    await tester.pumpAndSettle();

    expect(called, contains('DELETE /users/me/workouts/1'));
    expect(find.text('Pierna'), findsNothing);
  });
}
