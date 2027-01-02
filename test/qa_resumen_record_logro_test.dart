// QA #354 (S8): récord y logro van dentro de la pantalla de marcas tras guardar,
// no en dos diálogos seguidos con «Genial». Un entreno sin récord ni logro no abre ninguna ventana.
// ignore_for_file: deprecated_member_use

import 'package:app_spotter/models/workout.dart';
import 'package:app_spotter/providers/auth_provider.dart';
import 'package:app_spotter/screens/training_session_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'set_helpers.dart';

void main() {
  useAvailableRestAlert();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
  });

  // Apunta una serie de 60 kg en Sentadilla y la guarda. `isRecord` y `achievements` son lo que
  // contesta el servidor al guardar
  Future<void> finish(WidgetTester tester, {required bool isRecord, List<Map<String, dynamic>> achievements = const []}) async {
    tester.view.physicalSize = const Size(800, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final auth = AuthProvider(
      httpRequest: (path, {method = 'GET', body, token}) async {
        if (method == 'POST') {
          return {
            'session': {
              'exercises': [
                {
                  'exercise': 'e1',
                  'sets': [
                    {'reps': 10, 'weight': 60, 'isRecord': isRecord},
                  ],
                },
              ],
            },
            'newAchievements': achievements,
          };
        }
        return {'sessions': <dynamic>[]};
      },
    );
    auth.token = 'token';
    auth.refreshToken = 'refresh';

    final workout = Workout(
      id: 'w1',
      name: 'Pierna',
      days: [],
      exercises: [WorkoutExercise(exercise: Exercise(id: 'e1', name: 'Sentadilla'), sets: 3, reps: 10)],
    );

    await tester.pumpWidget(
      ChangeNotifierProvider<AuthProvider>.value(
        value: auth,
        child: MaterialApp(home: TrainingSessionScreen(workout: workout)),
      ),
    );
    await tester.pumpAndSettle();

    await tickSet(tester, weight: '60');

    await finishSession(tester);
    await tester.tap(find.text('Guardar entreno'));
    await tester.pumpAndSettle();
    // Al venir de una rutina se pregunta qué hacer con ella: estos tests la mantienen
    await tester.tap(find.text('Mantener la rutina original'));
    await tester.pumpAndSettle();
  }

  testWidgets('el récord sale dentro de la pantalla de marcas, no en un diálogo con «Genial»', (tester) async {
    await finish(tester, isRecord: true);

    // Las tarjetas del récord dentro de la pantalla (no AlertDialog)
    expect(find.text('Récord en Sentadilla'), findsOneWidget);
    expect(find.text('60 kg × 10'), findsOneWidget);
    expect(find.byType(AlertDialog), findsNothing);
    expect(find.text('¡Nuevo récord!'), findsNothing);

    await tester.tap(find.text('Genial'));
    await tester.pumpAndSettle();

    expect(find.text('Récord en Sentadilla'), findsNothing);
  });

  testWidgets('los logros salen dentro de la pantalla de marcas, no en un diálogo con «Genial»', (tester) async {
    await finish(tester,
        isRecord: false,
        achievements: [
          {
            'exercise': {'_id': 'e1', 'name': 'Sentadilla'},
            'weight': 50,
          },
        ]);

    expect(find.text('Nuevo logro'), findsOneWidget);
    expect(find.text('50 kg en Sentadilla'), findsOneWidget);
    expect(find.byType(AlertDialog), findsNothing);
    expect(find.text('¡Nuevo logro!'), findsNothing);
  });

  testWidgets('un entreno sin récord ni logro no abre ninguna tarjeta, solo la pantalla de la foto', (tester) async {
    await finish(tester, isRecord: false);

    // Desde #376, al guardar se abre siempre la pantalla del entreno guardado, con la foto
    expect(find.text('Entreno guardado'), findsOneWidget);
    expect(find.text('Récord en Sentadilla'), findsNothing);
    expect(find.text('Nuevo logro'), findsNothing);
    expect(find.byType(AlertDialog), findsNothing);
  });
}