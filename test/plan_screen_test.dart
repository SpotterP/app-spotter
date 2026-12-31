// Este archivo usa widgets de material.dart, que Flutter marca como obsoleto (el mismo aviso que
// tiene el resto de la app). Se silencia aquí para que este test no sume incidencias nuevas.
// ignore_for_file: deprecated_member_use

import 'dart:async';

import 'package:app_spotter/models/user.dart';
import 'package:app_spotter/models/workout.dart';
import 'package:app_spotter/providers/auth_provider.dart';
import 'package:app_spotter/screens/plan_screen.dart';
import 'package:app_spotter/screens/routine_edit_screen.dart';
import 'package:app_spotter/screens/training_session_screen.dart';
import 'package:app_spotter/services/http_client.dart';
import 'package:app_spotter/services/reminder_service.dart';
import 'package:app_spotter/theme/app_theme.dart';
import 'package:app_spotter/widgets/plan_week_strip.dart' show dayKey;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helper/fake_reminder_notifier.dart';

// Plan: la semana con su hoja de cada día, y la rejilla de rutinas
void main() {
  late List<Map<String, dynamic>> workouts;
  late Set<String> trained;
  late List<Map<String, dynamic>> sessions;
  late List<({String id, List<String> days})> puts;
  late bool failing;
  // Con esto puesto, el PUT no contesta hasta que se completa
  Completer<void>? held;
  // Cuál de los PUT falla (1 = el primero); 0 = ninguno
  late int failingPut;

  final now = DateTime.now();
  final monday = DateTime(now.year, now.month, now.day - (now.weekday - 1));
  final todayKey = weekDays[now.weekday - 1].$1;
  // Un día de la semana que no es hoy
  final otherIndex = now.weekday == 1 ? 1 : 0;
  final otherKey = weekDays[otherIndex].$1;

  Map<String, dynamic> workout(String id, String name, String category) => {
        '_id': id,
        'name': name,
        'days': <String>[],
        'exercises': [
          {'exercise': {'_id': 'e-$id', 'name': 'Ejercicio $name', 'category': category}, 'sets': 4, 'reps': 10},
          {'exercise': {'_id': 'f-$id', 'name': 'Otro $name', 'category': category}, 'sets': 3, 'reps': 12},
        ],
      };

  // La tipografía de verdad de la app: con la de los tests (Ahem) las letras miden otra cosa
  setUpAll(() async {
    final loader = FontLoader('Hanken Grotesk')..addFont(rootBundle.load('assets/fonts/HankenGrotesk-Regular.ttf'));
    await loader.load();
  });

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    puts = [];
    sessions = [];
    failing = false;
    failingPut = 0;
    held = null;
    trained = {};
    workouts = [workout('1', 'Pierna', 'LEGS'), workout('2', 'Torso', 'CHEST')];
  });

  Future<void> open(WidgetTester tester, {Size size = const Size(390, 1600), double scale = 1, bool reduce = false, VoidCallback? onHistory}) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    tester.platformDispatcher.textScaleFactorTestValue = scale;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

    final auth = AuthProvider(httpRequest: (path, {method = 'GET', body, token}) async {
      if (failing && path == '/users/me/workouts') throw ApiException('No se pudo conectar', 500);
      if (method == 'PUT') {
        final id = path.split('/').last;
        puts.add((id: id, days: List<String>.from(body!['days'] as List)));
        await held?.future;
        if (puts.length == failingPut) throw ApiException('No se ha podido guardar', 500);
        workouts.firstWhere((w) => w['_id'] == id)['days'] = puts.last.days;
        return <String, dynamic>{};
      }
      if (path.endsWith('/history')) return {'sessions': <dynamic>[]};
      final one = RegExp(r'^/users/me/workouts/([^/]+)$').firstMatch(path);
      if (one != null) return {'workout': workouts.firstWhere((w) => w['_id'] == one.group(1))};
      if (path.startsWith('/users/me/sessions/days')) return {'days': trained.toList()};
      if (path.startsWith('/users/me/sessions')) return {'sessions': sessions};
      return {'workouts': workouts};
    });
    auth.user = User(id: 'u1', name: 'Marta', email: 'marta@example.com', role: 'USER');
    auth.token = 't';
    auth.refreshToken = 'r';

    await tester.pumpWidget(ChangeNotifierProvider<AuthProvider>.value(
      value: auth,
      child: MaterialApp(
        theme: AppTheme.dark(),
        builder: (context, child) => MediaQuery(data: MediaQuery.of(context).copyWith(disableAnimations: reduce), child: child!),
        home: Scaffold(body: PlanScreen(reminders: ReminderService(FakeNotifier()), onOpenHistory: onHistory)),
      ),
    ));
    await tester.pumpAndSettle();
  }

  Finder row(String day) => find.byKey(Key('day-$day'));
  Finder inRow(String day, Finder what) => find.descendant(of: row(day), matching: what);

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  // Deja pasar el aviso de abajo, que dura unos segundos
  Future<void> passNotice(WidgetTester tester) async {
    await tester.pump(const Duration(seconds: 7));
    await tester.pumpAndSettle();
  }

  testWidgets('la semana enseña siete filas, con lo hecho, hoy y el descanso', (tester) async {
    workouts[0]['days'] = [otherKey];
    final date = monday.add(Duration(days: otherIndex));
    trained = {dayKey(date)};
    final start = DateTime(date.year, date.month, date.day, 10);
    sessions = [
      {'_id': 's1', 'workout': '1', 'startedAt': start.toUtc().toIso8601String(), 'finishedAt': start.add(const Duration(minutes: 48)).toUtc().toIso8601String(), 'exercises': <dynamic>[]},
    ];
    await open(tester);

    expect(find.text('TU PLAN'), findsOneWidget);
    expect(find.textContaining('Del ${monday.day}'), findsOneWidget);
    for (final (key, _) in weekDays) {
      expect(row(key), findsOneWidget);
    }
    expect(inRow(otherKey, find.text('PIERNA')), findsOneWidget);
    expect(inRow(otherKey, find.text('Hecho en 48 min')), findsOneWidget);
    expect(inRow(otherKey, find.byIcon(Icons.check_rounded)), findsOneWidget);
    expect(inRow(todayKey, find.text('Hoy descansas')), findsOneWidget);
    expect(find.text('Toca un día para poner, cambiar o quitar una rutina.'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('un día de descanso se toca y se le pone una rutina, también si ya ha pasado', (tester) async {
    await open(tester);

    await tap(tester, row('MONDAY'));
    expect(find.text('Día de descanso. ¿Quieres poner una rutina?'), findsOneWidget);
    await tap(tester, find.byKey(const Key('pick-Torso')));

    expect(puts.single.id, '2');
    expect(puts.single.days, ['MONDAY']);
    expect(inRow('MONDAY', find.text('TORSO')), findsOneWidget);
    expect(find.text('Lunes: Torso'), findsOneWidget);
    await passNotice(tester);
  });

  testWidgets('el día cambia en el acto, sin esperar a que responda el PUT', (tester) async {
    await open(tester);
    held = Completer<void>();

    await tap(tester, row('MONDAY'));
    await tap(tester, find.byKey(const Key('pick-Torso')));

    expect(puts.single.days, ['MONDAY']);
    expect(inRow('MONDAY', find.text('TORSO')), findsOneWidget);

    held!.complete();
    await tester.pumpAndSettle();
    expect(inRow('MONDAY', find.text('TORSO')), findsOneWidget);
    await passNotice(tester);
  });

  testWidgets('cambiar la rutina de un día pone la nueva y quita la vieja', (tester) async {
    workouts[0]['days'] = [todayKey];
    await open(tester);
    expect(inRow(todayKey, find.text('Toca hoy')), findsOneWidget);

    await tap(tester, row(todayKey));
    expect(find.text('Toca Pierna. Puedes cambiarla:'), findsOneWidget);
    await tap(tester, find.byKey(const Key('pick-Torso')));

    expect([for (final p in puts) (p.id, p.days.join())], [('2', todayKey), ('1', '')]);
    expect(inRow(todayKey, find.text('TORSO')), findsOneWidget);
    await passNotice(tester);
  });

  testWidgets('si falla el segundo guardado se avisa y se enseña lo que hay en el servidor', (tester) async {
    workouts[0]['days'] = [todayKey];
    failingPut = 2;
    await open(tester);

    await tap(tester, row(todayKey));
    await tap(tester, find.byKey(const Key('pick-Torso')));

    expect(find.text('No se ha podido guardar'), findsOneWidget);
    expect(inRow(todayKey, find.text('PIERNA +1')), findsOneWidget);
  });

  testWidgets('si el guardado falla el día vuelve atrás', (tester) async {
    failingPut = 1;
    await open(tester);

    await tap(tester, row('MONDAY'));
    await tap(tester, find.byKey(const Key('pick-Torso')));

    expect(find.text('No se ha podido guardar'), findsOneWidget);
    expect(inRow('MONDAY', find.text('TORSO')), findsNothing);
  });

  testWidgets('con dos rutinas en un día se ponen y quitan sueltas, o se deja de descanso', (tester) async {
    workouts[0]['days'] = [todayKey];
    workouts[1]['days'] = [todayKey];
    await open(tester);
    expect(inRow(todayKey, find.text('PIERNA +1')), findsOneWidget);

    await tap(tester, row(todayKey));
    expect(find.text('Este día tiene 2 rutinas. Toca una para ponerla o quitarla.'), findsOneWidget);
    await tap(tester, find.text('Dejarlo de descanso'));

    expect([for (final p in puts) (p.id, p.days.join())], [('1', ''), ('2', '')]);
    expect(inRow(todayKey, find.text('Hoy descansas')), findsOneWidget);
    await passNotice(tester);
  });

  testWidgets('tocar la rutina puesta la quita de ese día', (tester) async {
    workouts[0]['days'] = [todayKey];
    await open(tester);

    await tap(tester, row(todayKey));
    await tap(tester, find.byKey(const Key('pick-Pierna')));

    expect(puts.single.days, isEmpty);
    await passNotice(tester);
  });

  testWidgets('desde la hoja del día se ve la rutina', (tester) async {
    workouts[0]['days'] = [todayKey];
    await open(tester);

    await tap(tester, row(todayKey));
    await tap(tester, find.text('Ver la rutina'));

    expect(find.byType(RoutineEditScreen), findsOneWidget);
  });

  testWidgets('desde la hoja del día se empieza la rutina', (tester) async {
    workouts[0]['days'] = [todayKey];
    await open(tester);

    await tap(tester, row(todayKey));
    await tester.tap(find.text('Empezar'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));

    expect(find.byType(TrainingSessionScreen), findsOneWidget);
  });

  testWidgets('sin rutinas la hoja del día lleva a las rutinas hechas', (tester) async {
    workouts = [];
    await open(tester);

    await tap(tester, row('MONDAY'));

    expect(find.text('Para planear el día necesitas al menos una rutina.'), findsOneWidget);
    expect(find.text('Ver rutinas hechas'), findsOneWidget);
  });

  testWidgets('si fallan las rutinas sale el error con Reintentar, y reintentar las carga', (tester) async {
    failing = true;
    await open(tester);
    expect(find.text('No se pudo conectar'), findsOneWidget);

    failing = false;
    workouts[0]['days'] = [todayKey];
    await tap(tester, find.text('Reintentar'));

    expect(inRow(todayKey, find.text('PIERNA')), findsOneWidget);
  });

  testWidgets('Rutinas enseña la rejilla con los ejercicios y los días de cada una', (tester) async {
    workouts[0]['days'] = ['MONDAY', 'THURSDAY'];
    await open(tester);
    await tap(tester, find.byKey(const Key('plan-routines')));

    expect(find.text('2 rutinas'), findsOneWidget);
    expect(find.text('2 ejercicios'), findsNWidgets(2));
    expect(find.text('Lunes y jueves'), findsOneWidget);
    expect(find.text('Sin día esta semana'), findsOneWidget);
    // Dos columnas
    expect(tester.getTopLeft(find.byKey(const Key('routine-Pierna'))).dy, tester.getTopLeft(find.byKey(const Key('routine-Torso'))).dy);

    await tap(tester, find.byKey(const Key('routine-Torso')));
    expect(find.byType(RoutineEditScreen), findsOneWidget);
    expect(find.widgetWithText(TextFormField, 'Torso'), findsOneWidget);
  });

  testWidgets('sin rutinas se dice y la casilla deja crear una o partir de una plantilla', (tester) async {
    workouts = [];
    await open(tester);
    await tap(tester, find.byKey(const Key('plan-routines')));

    expect(find.text('Aún no tienes rutinas'), findsOneWidget);
    await tap(tester, find.byKey(const Key('new-routine')));
    expect(find.text('Partir de una plantilla'), findsOneWidget);
    await tap(tester, find.text('Empezar de cero'));
    expect(find.byType(AlertDialog), findsOneWidget);
  });

  testWidgets('Ver semanas anteriores avisa para abrir el historial', (tester) async {
    var opened = 0;
    await open(tester, onHistory: () => opened++);

    await tap(tester, find.text('Ver semanas anteriores'));

    expect(opened, 1);
  });

  testWidgets('el nombre largo se ve entero y nada se sale a 320 px con la letra al 150 %', (tester) async {
    const name = 'Día de hombro y brazos';
    workouts[0]
      ..['name'] = name
      ..['days'] = [todayKey];
    await open(tester, size: const Size(320, 2400), scale: 1.5);

    expect(tester.renderObject<RenderParagraph>(find.text(name.toUpperCase())).didExceedMaxLines, isFalse);
    expect(tester.takeException(), isNull);

    await tap(tester, row(todayKey));
    expect(tester.takeException(), isNull);
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();

    await tap(tester, find.byKey(const Key('plan-routines')));
    // Con la letra muy grande, una sola columna
    expect(tester.getTopLeft(find.byKey(const Key('routine-Torso'))).dy, greaterThan(tester.getTopLeft(find.byKey(const Key('routine-$name'))).dy));
    expect(tester.takeException(), isNull);
  });

  testWidgets('a 320 px y sin animaciones se ven la semana y las rutinas', (tester) async {
    workouts[0]['days'] = [todayKey];
    await open(tester, size: const Size(320, 900), reduce: true);
    expect(tester.takeException(), isNull);

    await tap(tester, find.byKey(const Key('plan-routines')));
    expect(tester.takeException(), isNull);
  });

  testWidgets('el título es una cabecera y cada día dice lo que hay', (tester) async {
    final semantics = tester.ensureSemantics();
    workouts[0]['days'] = [todayKey];
    await open(tester);

    expect(tester.getSemantics(find.bySemanticsLabel('Tu plan')), containsSemantics(isHeader: true));
    final (_, name) = weekDays[now.weekday - 1];
    expect(tester.getSemantics(row(todayKey)), containsSemantics(label: '$name ${now.day}, hoy, Pierna, Toca hoy', isButton: true, hasTapAction: true));
    semantics.dispose();
  });
}
