// QA #352 (S6): la hoja de un día del Plan tiene que caber o poder desplazarse, para que todas sus
// acciones se vean y se toquen en pantallas pequeñas (390x844 y 320 px de ancho).
//
// Este archivo usa widgets de material.dart, que Flutter marca como obsoleto (el mismo aviso que
// tiene el resto de la app). Se silencia aquí para que este test no sume incidencias nuevas.
// ignore_for_file: deprecated_member_use

import 'package:app_spotter/models/user.dart';
import 'package:app_spotter/models/workout.dart';
import 'package:app_spotter/providers/auth_provider.dart';
import 'package:app_spotter/screens/plan_screen.dart';
import 'package:app_spotter/screens/training_session_screen.dart';
import 'package:app_spotter/services/reminder_service.dart';
import 'package:app_spotter/theme/app_theme.dart';
import 'package:app_spotter/widgets/kit/kit.dart';
import 'package:app_spotter/widgets/plan_week_strip.dart' show dayKey;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helper/fake_reminder_notifier.dart';

// La hoja de un día (Plan → Semana → toca un día), con sus acciones: «Ver el entreno», las rutinas
// disponibles, «Ver la rutina» y «Dejarlo de descanso»
void main() {
  late List<Map<String, dynamic>> workouts;
  late Set<String> trained;
  late List<Map<String, dynamic>> sessions;
  late List<({String id, List<String> days})> puts;

  final now = DateTime.now();
  final todayKey = weekDays[now.weekday - 1].$1;

  Map<String, dynamic> workout(String id, String name) => {
        '_id': id,
        'name': name,
        'days': <String>[],
        'exercises': [
          {'exercise': {'_id': 'e-$id', 'name': 'Ejercicio $name', 'category': 'LEGS'}, 'sets': 4, 'reps': 10},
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
    trained = {};
    workouts = [workout('1', 'Pierna QA'), workout('2', 'Empuje')];
  });

  Future<void> open(WidgetTester tester, {required Size size}) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final auth = AuthProvider(httpRequest: (path, {method = 'GET', body, token}) async {
      if (method == 'PUT') {
        final id = path.split('/').last;
        puts.add((id: id, days: List<String>.from(body!['days'] as List)));
        workouts.firstWhere((w) => w['_id'] == id)['days'] = puts.last.days;
        return <String, dynamic>{};
      }
      if (path.endsWith('/history')) return {'sessions': <dynamic>[]};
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
        home: Scaffold(body: PlanScreen(reminders: ReminderService(FakeNotifier()))),
      ),
    ));
    await tester.pumpAndSettle();
  }

  Finder row(String day) => find.byKey(Key('day-$day'));

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  // El día de hoy con «Pierna QA» hecha (con su entreno)
  void hechoHoy() {
    workouts[0]['days'] = [todayKey];
    final start = DateTime(now.year, now.month, now.day, 10);
    trained = {dayKey(now)};
    sessions = [
      {'_id': 's1', 'workout': '1', 'startedAt': start.toUtc().toIso8601String(), 'finishedAt': start.add(const Duration(minutes: 48)).toUtc().toIso8601String(), 'exercises': <dynamic>[]},
    ];
  }

  void muchasRutinas(int total) {
    while (workouts.length < total) {
      final n = workouts.length + 1;
      workouts.add(workout('$n', 'Extra $n'));
    }
  }

  // El área donde se desplaza la lista de rutinas (la que contiene las filas «pick-…»)
  Finder listaRutinas() {
    final hoja = find.byType(KitRow);
    return find.ancestor(of: hoja.first, matching: find.byType(Scrollable)).first;
  }

  testWidgets('a 390x844 con una rutina hecha y dos disponibles todas las acciones se ven enteras', (tester) async {
    hechoHoy();
    await open(tester, size: const Size(390, 844));

    await tap(tester, row(todayKey));
    expect(find.textContaining('hecho en 48 min'), findsOneWidget);

    for (final label in ['Ver el entreno', 'Ver la rutina', 'Dejarlo de descanso']) {
      expect(find.text(label), findsOneWidget, reason: label);
      final rect = tester.getRect(find.text(label));
      expect(rect.top, greaterThanOrEqualTo(0), reason: '$label se sale por arriba ($rect)');
      expect(rect.bottom, lessThanOrEqualTo(844), reason: '$label se sale por abajo ($rect)');
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('a 320 px con dos rutinas puestas la hoja del día deja las acciones a la vista sin desplazarse', (tester) async {
    // Dos rutinas puestas en el día (cada una con «Empezar» y «Ver») y cinco disponibles
    workouts[0]['days'] = [todayKey];
    workouts[1]['days'] = [todayKey];
    muchasRutinas(5);
    await open(tester, size: const Size(320, 844));

    await tap(tester, row(todayKey));
    expect(find.textContaining('Este día tiene 2 rutinas'), findsOneWidget);

    for (final label in ['Empezar Pierna QA', 'Empezar Empuje', 'Ver Empuje', 'Dejarlo de descanso']) {
      final rect = tester.getRect(find.text(label));
      expect(rect.top, greaterThanOrEqualTo(0), reason: '$label se sale por arriba ($rect)');
      expect(rect.bottom, lessThanOrEqualTo(844), reason: '$label se sale por abajo ($rect)');
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('con más rutinas de las que caben la lista se desplaza y «Dejarlo de descanso» sigue funcionando', (tester) async {
    // Una rutina puesta y nueve disponibles: la lista no cabe entera en la hoja
    workouts[0]['days'] = [todayKey];
    muchasRutinas(9);
    await open(tester, size: const Size(390, 844));

    await tap(tester, row(todayKey));
    expect(find.textContaining('Toca Pierna QA'), findsOneWidget);
    expect(find.byKey(const Key('pick-Extra 9')), findsOneWidget);

    // La lista de rutinas tiene su propio desplazamiento: se baja hasta la última
    final lista = listaRutinas();
    final antes = tester.getRect(find.byKey(const Key('pick-Extra 9')));
    await tester.drag(lista, const Offset(0, -600));
    await tester.pumpAndSettle();
    final despues = tester.getRect(find.byKey(const Key('pick-Extra 9')));
    expect(despues.top, lessThan(antes.top), reason: 'la lista no se ha desplazado');

    // Y las acciones del día siguen a la vista y se pueden pulsar
    final descanso = find.text('Dejarlo de descanso');
    expect(tester.getRect(descanso).bottom, lessThanOrEqualTo(844));
    await tester.tap(descanso);
    await tester.pumpAndSettle();
    expect([for (final p in puts) (p.id, p.days.join())], [('1', '')]);

    // Y se le puede poner otra rutina al día
    await tap(tester, row(todayKey));
    await tap(tester, find.byKey(const Key('pick-Empuje')));
    expect([for (final p in puts) (p.id, p.days.join())], [('1', ''), ('2', todayKey)]);
  });

  testWidgets('la hoja del día sigue empezando y viendo la rutina puesta', (tester) async {
    workouts[0]['days'] = [todayKey];
    await open(tester, size: const Size(390, 844));

    await tap(tester, row(todayKey));
    await tap(tester, find.text('Empezar'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.byType(TrainingSessionScreen), findsOneWidget);
  });
}
