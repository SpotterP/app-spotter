import 'package:app_spotter/models/progress.dart';
import 'package:app_spotter/providers/auth_provider.dart';
import 'package:app_spotter/screens/session_detail_screen.dart';
import 'package:app_spotter/theme/app_theme.dart';
import 'package:app_spotter/widgets/progress/exercise_detail.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

// El detalle de un ejercicio: datos, medallas por peso y las últimas veces
void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({'token': 't', 'refreshToken': 'r'});
  });

  Map<String, dynamic> session(int day, num weight) => {
        '_id': 's$day',
        'startedAt': DateTime(2026, 12, day, 18).toIso8601String(),
        'finishedAt': DateTime(2026, 12, day, 19).toIso8601String(),
        'exercises': [
          {
            'exercise': {'_id': 'e1', 'name': 'Remo', 'category': 'BACK'},
            'sets': [
              {'reps': 10, 'weight': weight},
              {'reps': 10, 'weight': weight},
            ],
          },
        ],
      };

  Future<List<String>> open(WidgetTester tester, {List<int> loaded = const [30, 24, 17], double width = 390, double scale = 1}) async {
    tester.view.physicalSize = Size(width, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final calls = <String>[];
    final all = [30, 24, 17, 10, 3];

    final auth = AuthProvider(httpRequest: (path, {method = 'GET', body, token}) async {
      calls.add(path);
      if (path.startsWith('/users/me/progress/exercises/')) {
        return {
          'stats': {
          'exercise': {'_id': 'e1', 'name': 'Remo', 'category': 'BACK'},
          'maxWeight': 40,
          'bestSet': {'reps': 10, 'weight': 40, 'date': '2026-12-30'},
          'estimatedOneRepMax': 53.3,
          'totalVolume': 800,
          'totalSets': 10,
          'sessions': 5,
          'points': [
            {'date': '2026-12-03', 'sets': 2, 'maxWeight': 30, 'volume': 600, 'estimatedOneRepMax': 40},
            {'date': '2026-12-30', 'sets': 2, 'maxWeight': 40, 'volume': 800, 'estimatedOneRepMax': 53.3},
          ],
        }};
      }
      if (path.startsWith('/users/me/achievements')) {
        return {
          'achievements': [
            {
              'exercise': {'_id': 'e1', 'name': 'Remo'},
              'bestWeight': 40,
              'unlocked': [
                {'weight': 25, 'date': '2026-12-03'},
              ],
              'next': 50,
            },
          ],
        };
      }
      return {
        'sessions': [for (final day in all) session(day, day == 30 ? 40 : 30)],
        'pagination': {'page': 1, 'limit': 20, 'total': 5, 'totalPages': 1, 'hasNextPage': false},
      };
    });
    auth.token = 't';
    auth.refreshToken = 'r';

    await tester.pumpWidget(ChangeNotifierProvider<AuthProvider>.value(
      value: auth,
      child: MaterialApp(
        theme: AppTheme.dark(),
        builder: (context, child) => MediaQuery(data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(scale)), child: child!),
        home: ExerciseDetail(
          exercise: ProgressExercise(id: 'e1', name: 'Remo', timesDone: 5),
          category: 'BACK',
          sessions: [for (final day in loaded) TrainingSession.fromJson(session(day, day == 30 ? 40 : 30))],
          workoutNames: const {},
          now: () => DateTime(2026, 12, 31),
        ),
      ),
    ));
    await tester.pumpAndSettle();
    return calls;
  }

  testWidgets('salen las medallas con la frase de lo que falta y las tres últimas veces', (tester) async {
    await open(tester);

    expect(find.text('Medallas por peso'), findsOneWidget);
    for (final weight in ['25', '50', '75', '100', '125']) {
      expect(find.text(weight), findsWidgets);
    }
    expect(find.text('Tuya'), findsOneWidget);
    expect(find.text('Te faltan 10 kg para la de 50.'), findsOneWidget);
    expect(find.text('40 kg × 10, 10'), findsOneWidget);
    expect(find.text('Ayer, Entrenamiento libre'), findsOneWidget);
    expect(find.text('30 kg × 10, 10'), findsNWidgets(2));
    expect(find.text('Ver las 5 veces'), findsOneWidget);
  });

  testWidgets('Ver las veces pide el historial y enseña todas', (tester) async {
    final calls = await open(tester, loaded: [30]);

    await tester.tap(find.text('Ver las 5 veces'));
    await tester.pumpAndSettle();

    expect(calls.where((c) => c.startsWith('/users/me/sessions')), isNotEmpty);
    expect(find.text('30 kg × 10, 10'), findsNWidgets(4));
    expect(find.text('Ver las 5 veces'), findsNothing);
  });

  testWidgets('cabe en 320 con la letra al 150 %', (tester) async {
    await open(tester, width: 320, scale: 1.5);

    expect(tester.takeException(), isNull);
  });

  testWidgets('lo compartido desde un entreno se recuerda al volver a abrirlo', (tester) async {
    await open(tester);
    SessionDetailScreen detail() => tester.widget<SessionDetailScreen>(find.byType(SessionDetailScreen));
    Future<void> openFirst() async {
      await tester.ensureVisible(find.text('40 kg × 10, 10'));
      await tester.tap(find.text('40 kg × 10, 10'));
      await tester.pumpAndSettle();
    }

    await openFirst();
    expect(detail().session.shared, isFalse);
    detail().onSharedChanged!(true);
    Navigator.of(tester.element(find.byType(SessionDetailScreen))).pop();
    await tester.pumpAndSettle();
    await openFirst();

    expect(detail().session.shared, isTrue);
  });
}
