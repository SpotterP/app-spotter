// Este archivo usa widgets de material.dart, que Flutter 3.50 marca como obsoleto (el mismo aviso que
// tiene el resto de la app). Se silencia aquí para que este test no sume incidencias nuevas.
// ignore_for_file: deprecated_member_use

import 'package:app_spotter/models/body_muscles.dart';
import 'package:app_spotter/models/readiness.dart';
import 'package:app_spotter/models/user.dart';
import 'package:app_spotter/models/workout.dart';
import 'package:app_spotter/providers/auth_provider.dart';
import 'package:app_spotter/screens/training_session_screen.dart';
import 'package:app_spotter/services/http_client.dart';
import 'package:app_spotter/widgets/body_figure.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

// La readiness al empezar a entrenar: la señal, los datos que la explican, apuntar cómo me siento,
// aceptar o rechazar la propuesta y seguir entrenando aunque falten datos o falle la API
void main() {
  // La rutina Pierna: sentadilla 4×10, peso muerto 3×8 y zancadas 3×12 (10 series en total)
  Workout pierna() => Workout(
        id: 'w1',
        name: 'Pierna',
        days: [],
        exercises: [
          WorkoutExercise(exercise: Exercise(id: 'e1', name: 'Sentadilla', category: 'LEGS'), sets: 4, reps: 10),
          WorkoutExercise(exercise: Exercise(id: 'e2', name: 'Peso muerto', category: 'BACK'), sets: 3, reps: 8),
          WorkoutExercise(exercise: Exercise(id: 'e3', name: 'Zancadas', category: 'LEGS'), sets: 3, reps: 12),
        ],
      );

  Map<String, dynamic> reducir() => {
        'date': '2026-12-28',
        'level': 'RED',
        'enoughData': true,
        'recommendation': 'REDUCE',
        'summary': 'Varias señales aconsejan bajar la intensidad hoy.',
        'signals': [
          {'key': 'sleep', 'value': 4.5, 'unit': 'h', 'effect': 'CONTRA', 'reason': 'Has dormido solo 4.5 h, poco para recuperarte'},
          {'key': 'load', 'value': 9, 'unit': 'RPE', 'effect': 'CONTRA', 'reason': 'Tus últimas sesiones fueron muy exigentes (RPE medio 9)'},
        ],
        'missing': <String>[],
        'note': 'Es una orientación a partir de tus datos.',
      };

  Map<String, dynamic> verde() => {
        'date': '2026-12-28',
        'level': 'GREEN',
        'enoughData': true,
        'recommendation': 'INCREASE_MODERATE',
        'summary': 'Llegas descansado.',
        'signals': [
          {'key': 'sleep', 'value': 8, 'unit': 'h', 'effect': 'FAVOR', 'reason': 'Has dormido 8 h, suficiente para recuperarte'},
          {'key': 'mood', 'value': 4, 'unit': '/5', 'effect': 'FAVOR', 'reason': 'Te sientes bien (ánimo 4 de 5)'},
        ],
        'missing': <String>[],
        'note': '',
      };

  Map<String, dynamic> faltan() => {
        'date': '2026-12-28',
        'level': null,
        'enoughData': false,
        'recommendation': null,
        'summary': 'Faltan datos para valorar tu descanso.',
        'signals': <dynamic>[],
        'missing': ['sleep', 'hrv', 'mood'],
        'note': '',
      };

  // Lo que ha llamado la pantalla a la API, para comprobarlo
  late List<String> calls;
  late List<Map<String, dynamic>> posted;

  Future<void> open(WidgetTester tester, Future<dynamic> Function(String path, String method, Map<String, dynamic>? body) api) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(800, 9000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    calls = [];
    posted = [];

    await tester.runAsync(() => Future.wait([BodyAssets.load(BodyView.front), BodyAssets.load(BodyView.back)]));

    final auth = AuthProvider(
      httpRequest: (path, {method = 'GET', body, token}) {
        calls.add('$method $path');
        if (body != null) posted.add(body);
        return api(path, method, body);
      },
    );
    auth.user = User(id: 'u1', name: 'Marta', email: 'marta@example.com', role: 'USER');
    auth.token = 't';
    auth.refreshToken = 'r';

    await tester.pumpWidget(
      ChangeNotifierProvider<AuthProvider>.value(
        value: auth,
        child: MaterialApp(home: TrainingSessionScreen(workout: pierna())),
      ),
    );
    await tester.pumpAndSettle();
  }

  // Las series previstas en total: las de todos los tramos de arriba
  int planned() => find
      .byWidgetPredicate((w) => w is Semantics && RegExp(r', \d+ de \d+ series$').hasMatch(w.properties.label ?? ''))
      .evaluate()
      .map((e) => int.parse(RegExp(r'de (\d+) series').firstMatch((e.widget as Semantics).properties.label!)!.group(1)!))
      .fold(0, (sum, sets) => sum + sets);

  // Las filas del ejercicio que toca (el único con la tabla abierta)
  int rows() => find.byTooltip('Serie hecha').evaluate().length;

  Future<dynamic> sinHistorial(String path) async {
    if (path.contains('/history')) return {'sessions': <dynamic>[], 'pagination': {}};
    return {};
  }

  testWidgets('con datos suficientes se ve la señal, la explicación y los datos que la provocan', (tester) async {
    await open(tester, (path, method, body) async {
      if (path.startsWith('/users/me/readiness/today')) return {'readiness': verde()};
      return sinHistorial(path);
    });

    expect(find.text('Readiness verde'), findsOneWidget);
    expect(find.text('Llegas descansado.'), findsOneWidget);
    expect(find.text('Has dormido 8 h, suficiente para recuperarte'), findsOneWidget);
    expect(find.text('Te sientes bien (ánimo 4 de 5)'), findsOneWidget);
    expect(calls.any((c) => RegExp(r'^GET /users/me/readiness/today\?date=\d{4}-\d{2}-\d{2}$').hasMatch(c)), isTrue);
  });

  testWidgets('apuntar que mi ánimo está bajo lo guarda en mi cuenta y la valoración lo tiene en cuenta', (tester) async {
    var moodSaved = false;
    await open(tester, (path, method, body) async {
      if (path == '/users/me/readiness/signals') {
        moodSaved = true;
        return {'signal': {}};
      }
      if (path.startsWith('/users/me/readiness/today')) {
        // Después de guardar el ánimo, la valoración lo incluye
        return {
          'readiness': moodSaved
              ? {...reducir(), 'signals': [{'key': 'mood', 'value': 2, 'unit': '/5', 'effect': 'CONTRA', 'reason': 'Tu ánimo está bajo (2 de 5)'}]}
              : faltan()
        };
      }
      return sinHistorial(path);
    });

    expect(find.text('Readiness: faltan datos'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('mood-2')));
    await tester.pumpAndSettle();

    expect(posted.single['mood'], 2);
    expect(posted.single['source'], 'MANUAL');
    expect(find.text('Tu ánimo está bajo (2 de 5)'), findsOneWidget);
  });

  testWidgets('aceptar la recomendación de bajar la intensidad quita una serie de cada ejercicio', (tester) async {
    await open(tester, (path, method, body) async {
      if (path.startsWith('/users/me/readiness/today')) return {'readiness': reducir()};
      return sinHistorial(path);
    });

    expect(find.text('Readiness roja'), findsOneWidget);
    expect(find.text('Has dormido solo 4.5 h, poco para recuperarte'), findsOneWidget);
    expect(planned(), 10);
    expect(rows(), 4);

    await tester.tap(find.text('Aplicar'));
    await tester.pumpAndSettle();

    // 4, 3 y 3 series pasan a 3, 2 y 2
    expect(planned(), 7);
    expect(rows(), 3);
    expect(find.textContaining('Hecho: bajar la intensidad'), findsOneWidget);
  });

  testWidgets('elegir mantener el plan deja las series y las cargas como estaban', (tester) async {
    await open(tester, (path, method, body) async {
      if (path.startsWith('/users/me/readiness/today')) return {'readiness': reducir()};
      return sinHistorial(path);
    });

    await tester.tap(find.text('Mantener mi plan'));
    await tester.pumpAndSettle();

    expect(planned(), 10);
    expect(rows(), 4);
    expect(find.text('Sigues con tu plan original.'), findsOneWidget);
  });

  testWidgets('si faltan señales dice qué falta, no enseña verde ni propone cambios, y se puede empezar', (tester) async {
    await open(tester, (path, method, body) async {
      if (path.startsWith('/users/me/readiness/today')) return {'readiness': faltan()};
      return sinHistorial(path);
    });

    expect(find.text('Readiness: faltan datos'), findsOneWidget);
    expect(find.textContaining('Te falta: tus horas de sueño, tu HRV de hoy, tu ánimo'), findsOneWidget);
    expect(find.text('Readiness verde'), findsNothing);
    expect(find.text('Aplicar'), findsNothing);
    expect(planned(), 10);
    expect(find.text('Acabar'), findsOneWidget);
  });

  testWidgets('si la API no responde lo dice, deja reintentar y se puede empezar igualmente', (tester) async {
    await open(tester, (path, method, body) async {
      if (path.startsWith('/users/me/readiness/today')) throw ApiException('No se puede conectar', 0);
      return sinHistorial(path);
    });

    expect(find.text('No se pudo calcular tu readiness. Puedes empezar igualmente.'), findsOneWidget);
    expect(find.text('Reintentar'), findsOneWidget);
    expect(planned(), 10);
    expect(find.text('Acabar'), findsOneWidget);
  });

  testWidgets('guardar las horas de sueño las manda como dato manual', (tester) async {
    await open(tester, (path, method, body) async {
      if (path.startsWith('/users/me/readiness/today')) return {'readiness': faltan()};
      return sinHistorial(path);
    });

    await tester.enterText(find.byKey(const ValueKey('sleep-field')), '7,5');
    await tester.tap(find.text('Guardar'));
    await tester.pumpAndSettle();

    expect(posted.single['sleepHours'], 7.5);
    expect(posted.single['source'], 'MANUAL');
  });

  test('el ajuste nunca deja un ejercicio sin series ni toca los añadidos sobre la marcha', () {
    expect(adjustedPlannedSets(4, 'REDUCE'), 3);
    expect(adjustedPlannedSets(1, 'REDUCE'), 1);
    expect(adjustedPlannedSets(3, 'INCREASE_MODERATE'), 4);
    expect(adjustedPlannedSets(3, 'MAINTAIN'), 3);
    expect(adjustedPlannedSets(null, 'REDUCE'), isNull);
  });
}
