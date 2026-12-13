import 'package:app_spotter/models/user.dart';
import 'package:app_spotter/providers/auth_provider.dart';
import 'package:app_spotter/screens/routine_edit_screen.dart';
import 'package:app_spotter/widgets/body_figure.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

// Editar rutina rediseñada: asa para reordenar, enlazar en superserie (máximo 4) y guardar
void main() {
  Map<String, dynamic>? saved;

  Future<void> open(WidgetTester tester, List<String> names) async {
    saved = null;
    final auth = AuthProvider(httpRequest: (path, {method = 'GET', body, token}) async {
      if (method == 'PUT') saved = body;
      return {
        'workout': {
          '_id': 'w1',
          'name': 'Pierna',
          'exercises': [
            for (var i = 0; i < names.length; i++) {'exercise': {'_id': 'e$i', 'name': names[i]}, 'sets': 4, 'reps': 10},
          ],
        },
      };
    });
    auth.user = User(id: 'u1', name: 'Marta', email: 'marta@example.com', role: 'USER');
    auth.token = 't';
    auth.refreshToken = 'r';

    tester.view.physicalSize = const Size(600, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(ChangeNotifierProvider<AuthProvider>.value(value: auth, child: const MaterialApp(home: RoutineEditScreen(workoutId: 'w1'))));
    await tester.pumpAndSettle();
  }

  Future<void> save(WidgetTester tester) async {
    await tester.tap(find.text('Guardar cambios'));
    await tester.pumpAndSettle();
  }

  testWidgets('explica cómo reordenar y enlazar, y cada ejercicio tiene asa, Series, Reps y quitar', (tester) async {
    await open(tester, ['Sentadilla', 'Prensa']);

    expect(find.text('Arrastra desde el asa de la izquierda para reordenar. Enlaza ejercicios para hacer una superserie (máximo 4).'), findsOneWidget);
    expect(find.byIcon(Icons.drag_indicator), findsNWidgets(2));
    expect(find.text('Series'), findsNWidgets(2));
    expect(find.text('Reps'), findsNWidgets(2));
    expect(find.byIcon(Icons.close), findsNWidgets(2));
  });

  testWidgets('arrastrar el asa cambia el orden y se guarda así', (tester) async {
    await open(tester, ['Sentadilla', 'Prensa', 'Curl femoral']);

    final handle = find.byIcon(Icons.drag_indicator).first;
    final gesture = await tester.startGesture(tester.getCenter(handle));
    await tester.pump(const Duration(milliseconds: 100));
    await gesture.moveBy(const Offset(0, 40));
    await tester.pump();
    await gesture.moveBy(const Offset(0, 300));
    await tester.pump();
    await gesture.up();
    await tester.pumpAndSettle();

    await save(tester);
    expect((saved!['exercises'] as List).map((e) => e['exercise']), ['e1', 'e2', 'e0']);
  });

  testWidgets('enlazar no deja pasar de 4 ejercicios', (tester) async {
    await open(tester, ['A', 'B', 'C', 'D', 'E']);

    for (var i = 0; i < 3; i++) {
      await tester.tap(find.text('Superserie con el siguiente').first);
      await tester.pumpAndSettle();
    }
    expect(find.text('Superserie 1'), findsNWidgets(4));

    // El cuarto ya no puede unirse con el quinto
    expect(find.text('Superserie con el siguiente'), findsNothing);

    await save(tester);
    expect((saved!['exercises'] as List).map((e) => e['supersetGroup']), [1, 1, 1, 1, null]);
  });

  testWidgets('quitar un ejercicio y cambiar sus series se guarda', (tester) async {
    await open(tester, ['Sentadilla', 'Prensa']);

    await tester.tap(find.byIcon(Icons.close).first);
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.add).first);
    await tester.pumpAndSettle();

    await save(tester);
    final exercises = saved!['exercises'] as List;
    expect(exercises.length, 1);
    expect(exercises.single['exercise'], 'e1');
    expect(exercises.single['sets'], 5);
  });

  testWidgets('enseña la figura grande de músculos que trabaja la rutina', (tester) async {
    await open(tester, ['Sentadilla', 'Prensa']);

    expect(find.text('Músculos que trabaja'), findsOneWidget);
    expect(find.byType(BodyFigure), findsOneWidget);
  });
}
