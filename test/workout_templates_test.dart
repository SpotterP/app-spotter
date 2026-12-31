import 'dart:async';

import 'package:app_spotter/models/workout.dart';
import 'package:app_spotter/providers/auth_provider.dart';
import 'package:app_spotter/widgets/routines_section.dart';
import 'package:app_spotter/screens/template_picker_screen.dart';
import 'package:app_spotter/services/http_client.dart';
import 'package:app_spotter/widgets/kit/kit.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

// Plantillas de rutina: el modelo, la pantalla para elegir una y copiarla, y su botón en Mis rutinas.
// La API se sustituye por una función que apunta qué le piden.
void main() {
  Map<String, dynamic> exercise(String id, String name) => {'_id': id, 'name': name, 'category': 'LEGS'};

  Map<String, dynamic> templateJson(String id, String name, {String? description}) => {
        '_id': id,
        'name': name,
        'description': description,
        'exercises': <Map<String, dynamic>>[
          {'exercise': exercise('e1', 'Sentadilla'), 'sets': 3, 'reps': 10},
          {'exercise': exercise('e2', 'Press banca'), 'sets': 4, 'reps': 8},
        ],
      };

  group('modelo', () {
    test('WorkoutTemplate lee el nombre, la descripción y los ejercicios con sus series y repeticiones', () {
      final template = WorkoutTemplate.fromJson(templateJson('t1', 'Full body', description: 'Todo el cuerpo'));

      expect(template.id, 't1');
      expect(template.name, 'Full body');
      expect(template.description, 'Todo el cuerpo');
      expect(template.exercises.length, 2);
      expect(template.exercises.first.exercise.name, 'Sentadilla');
      expect(template.exercises.first.sets, 3);
      expect(template.exercises.last.reps, 8);
    });

    test('sin descripción queda vacía, y un ejercicio que ya no existe (null) se salta', () {
      final json = templateJson('t1', 'Pierna');
      (json['exercises'] as List).add({'exercise': null, 'sets': 3, 'reps': 10});

      final template = WorkoutTemplate.fromJson(json);

      expect(template.description, isEmpty);
      expect(template.exercises.length, 2);
    });
  });

  late List<String> called;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
    called = [];
  });

  AuthProvider session(Future<dynamic> Function(String path, String method) answer) {
    final auth = AuthProvider(
      httpRequest: (path, {method = 'GET', body, token}) async {
        called.add('$method $path');
        return answer(path, method);
      },
    );
    auth.token = 'token';
    auth.refreshToken = 'refresh';

    return auth;
  }

  Future<void> openPicker(WidgetTester tester, AuthProvider auth, {void Function(Workout?)? onResult}) async {
    await tester.pumpWidget(
      ChangeNotifierProvider<AuthProvider>.value(
        value: auth,
        child: MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: TextButton(
                  onPressed: () async {
                    final workout = await Navigator.of(context).push<Workout>(MaterialPageRoute(builder: (_) => const TemplatePickerScreen()));
                    onResult?.call(workout);
                  },
                  child: const Text('abrir'),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('abrir'));
    await tester.pumpAndSettle();
  }

  Map<String, dynamic> workoutJson(String name) => {
        '_id': 'w-nueva',
        'name': name,
        'days': [],
        'exercises': [
          {'exercise': exercise('e1', 'Sentadilla'), 'sets': 3, 'reps': 10},
        ],
      };

  group('pantalla de plantillas', () {
    final templates = {
      'templates': [templateJson('t1', 'Empuje', description: 'Pecho y hombro'), templateJson('t2', 'Full body')],
    };

    testWidgets('lista las plantillas con su descripción y sus ejercicios', (tester) async {
      await openPicker(tester, session((path, method) async => templates));

      expect(called, ['GET /workout-templates']);
      expect(find.text('Plantillas'), findsOneWidget);
      expect(find.text('Empuje'), findsOneWidget);
      expect(find.text('Pecho y hombro'), findsOneWidget);
      expect(find.text('Full body'), findsOneWidget);
      expect(find.text('2 ejercicios'), findsNWidgets(2));
      expect(find.text('Sentadilla'), findsNWidgets(2));
      expect(find.text('3 × 10'), findsNWidgets(2));
      expect(find.text('Press banca'), findsNWidgets(2));
      expect(find.text('4 × 8'), findsNWidgets(2));
      expect(find.text('Copiar a mis rutinas'), findsNWidgets(2));
    });

    testWidgets('al copiar manda POST /workout-templates/:id/copy y vuelve atrás con la rutina nueva', (tester) async {
      Workout? result;
      await openPicker(tester, session((path, method) async {
        if (method == 'POST') return {'workout': workoutJson('Empuje (2)')};
        return templates;
      }), onResult: (workout) => result = workout);

      await tester.tap(find.text('Copiar a mis rutinas').first);
      await tester.pumpAndSettle();

      expect(called, ['GET /workout-templates', 'POST /workout-templates/t1/copy']);
      expect(result, isNotNull);
      expect(result!.name, 'Empuje (2)');
      expect(result!.id, 'w-nueva');
      // La pantalla se ha cerrado
      expect(find.text('Plantillas'), findsNothing);
    });

    testWidgets('mientras se copia una, no se puede copiar otra', (tester) async {
      final completer = Completer<dynamic>();
      await openPicker(tester, session((path, method) => method == 'POST' ? completer.future : Future.value(templates)));

      await tester.tap(find.text('Copiar a mis rutinas').first);
      await tester.pump();

      expect(find.text('Copiando…'), findsOneWidget);
      final buttons = tester.widgetList<FilledButton>(find.byType(FilledButton));
      expect(buttons.every((button) => button.onPressed == null), isTrue);

      completer.complete({'workout': workoutJson('Empuje')});
      await tester.pumpAndSettle();
    });

    testWidgets('si falla al copiar, se queda en la pantalla con el error y se puede reintentar', (tester) async {
      var fail = true;
      await openPicker(tester, session((path, method) async {
        if (method == 'POST') {
          if (fail) throw ApiException('Internal server error', 500);
          return {'workout': workoutJson('Empuje')};
        }
        return templates;
      }));

      await tester.tap(find.text('Copiar a mis rutinas').first);
      await tester.pumpAndSettle();

      expect(find.text('Internal server error'), findsOneWidget);
      expect(find.text('Plantillas'), findsOneWidget);
      expect(tester.widgetList<FilledButton>(find.byType(FilledButton)).every((button) => button.onPressed != null), isTrue);

      fail = false;
      await tester.tap(find.text('Copiar a mis rutinas').first);
      await tester.pumpAndSettle();

      expect(find.text('Plantillas'), findsNothing);
    });

    testWidgets('todas las tarjetas ocupan el mismo ancho, aunque su texto sea más corto', (tester) async {
      // Una plantilla con una descripción larga y otra con una corta: sin estirar, la corta se encogía
      await openPicker(tester, session((path, method) async => {
            'templates': [
              templateJson('t1', 'Full body', description: 'Todo el cuerpo en una sola sesión: pierna, empuje, tirón y core. Para empezar o para entrenar pocos días.'),
              templateJson('t2', 'Pierna', description: 'Corta'),
            ],
          }));

      // La pieza de acero de cada plantilla: la que envuelve su descripción
      double width(String text) => tester.getSize(find.ancestor(of: find.textContaining(text), matching: find.byType(MetalSurface)).first).width;

      expect(width('Todo el cuerpo'), width('Corta'));
    });

    testWidgets('si no hay plantillas, lo dice', (tester) async {
      await openPicker(tester, session((path, method) async => {'templates': []}));

      expect(find.text('Todavía no hay plantillas.'), findsOneWidget);
    });

    testWidgets('si falla al cargarlas, enseña el error', (tester) async {
      await openPicker(tester, session((path, method) async => throw ApiException('Sin conexión', 0)));

      expect(find.text('Sin conexión'), findsOneWidget);
    });
  });

  group('en Mis rutinas', () {
    Future<void> openRoutines(WidgetTester tester, AuthProvider auth) async {
      tester.view.physicalSize = const Size(800, 1600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        ChangeNotifierProvider<AuthProvider>.value(value: auth, child: MaterialApp(home: Scaffold(body: SingleChildScrollView(child: RoutinesSection(onStart: (_) {}))))),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('el botón "Desde una plantilla" abre las plantillas; al copiar, avisa y recarga la lista con la rutina nueva', (tester) async {
      var copied = false;
      final auth = session((path, method) async {
        if (path == '/workout-templates') {
          return {'templates': [templateJson('t1', 'Empuje')]};
        }
        if (method == 'POST') {
          copied = true;
          return {'workout': workoutJson('Empuje')};
        }
        // GET /users/me/workouts: vacía al principio y con la copia después
        return {'workouts': copied ? [workoutJson('Empuje')] : []};
      });
      await openRoutines(tester, auth);

      expect(find.text('Todavía no tienes rutinas. Crea una para empezar.'), findsOneWidget);

      await tester.tap(find.text('Desde una plantilla'));
      await tester.pumpAndSettle();
      expect(find.text('Plantillas'), findsOneWidget);

      await tester.tap(find.text('Copiar a mis rutinas'));
      await tester.pumpAndSettle();

      // Vuelve a Mis rutinas, avisa y la lista ya tiene la rutina
      expect(find.text('Plantillas'), findsNothing);
      expect(find.text('«Empuje» copiada a tus rutinas'), findsOneWidget);
      expect(find.text('Todavía no tienes rutinas. Crea una para empezar.'), findsNothing);
      expect(find.text('Empuje'), findsOneWidget);
      expect(called.where((call) => call == 'GET /users/me/workouts').length, 2);
    });

    testWidgets('si se cierra la pantalla de plantillas sin copiar, no avisa ni recarga', (tester) async {
      final auth = session((path, method) async {
        if (path == '/workout-templates') return {'templates': [templateJson('t1', 'Empuje')]};
        return {'workouts': []};
      });
      await openRoutines(tester, auth);

      await tester.tap(find.text('Desde una plantilla'));
      await tester.pumpAndSettle();
      await tester.pageBack();
      await tester.pumpAndSettle();

      expect(find.textContaining('copiada a tus rutinas'), findsNothing);
      expect(called.where((call) => call == 'GET /users/me/workouts').length, 1);
    });
  });
}
