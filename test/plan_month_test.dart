// Este archivo usa widgets de material.dart, que Flutter marca como obsoleto (el mismo aviso que
// tiene el resto de la app). Se silencia aquí para que este test no sume incidencias nuevas.
// ignore_for_file: deprecated_member_use

import 'package:app_spotter/models/user.dart';
import 'package:app_spotter/models/workout.dart' show weekDays;
import 'package:app_spotter/providers/auth_provider.dart';
import 'package:app_spotter/screens/plan_screen.dart';
import 'package:app_spotter/screens/routine_edit_screen.dart';
import 'package:app_spotter/services/http_client.dart';
import 'package:app_spotter/services/reminder_service.dart';
import 'package:app_spotter/theme/app_colors.dart';
import 'package:app_spotter/theme/app_theme.dart';
import 'package:app_spotter/widgets/trained_month.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helper/fake_reminder_notifier.dart';

// Plan, vista Mes: el calendario con los días entrenados, planificados y hoy, y el panel del día
void main() {
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  final thisMonth = DateTime(now.year, now.month);
  final previousMonth = DateTime(now.year, now.month - 1);

  late List<Map<String, dynamic>> workouts;
  late Map<String, List<String>> trained;
  late List<String> requested;
  late List<List<String>> puts;
  late bool failingDays;
  late FakeNotifier phone;

  String key(DateTime d) => '${monthKey(d)}-${d.day.toString().padLeft(2, '0')}';

  // La clave de la API (MONDAY…) de un día de la semana (1 = lunes)
  String weekdayKey(int weekday) => weekDays[(weekday - 1) % 7].$1;

  // El primer día del mes con ese día de la semana
  DateTime firstWith(int weekday) {
    final first = DateTime(now.year, now.month, 1);
    return DateTime(now.year, now.month, 1 + (weekday - first.weekday + 7) % 7);
  }

  // La rutina toca el día de la semana siguiente a hoy; entrenado, el siguiente a ese. Ninguno es hoy
  final plannedWeekday = today.weekday % 7 + 1;
  final trainedWeekday = plannedWeekday % 7 + 1;

  Map<String, dynamic> pierna({List<String>? days}) => {
        '_id': 'w1',
        'name': 'Pierna',
        'days': days ?? [weekdayKey(plannedWeekday)],
        'exercises': [
          {'exercise': {'_id': 'e1', 'name': 'Prensa', 'category': 'LEGS'}, 'sets': 4, 'reps': 10},
        ],
      };

  setUpAll(() async {
    final loader = FontLoader('Hanken Grotesk')..addFont(rootBundle.load('assets/fonts/HankenGrotesk-Regular.ttf'));
    await loader.load();
  });

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    workouts = [pierna()];
    trained = {
      monthKey(thisMonth): [key(firstWith(trainedWeekday))],
    };
    requested = [];
    puts = [];
    failingDays = false;
    phone = FakeNotifier();
  });

  Future<void> openPlan(WidgetTester tester, {Size size = const Size(390, 2400)}) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final auth = AuthProvider(httpRequest: (path, {method = 'GET', body, token}) async {
      if (path.startsWith('/users/me/sessions/days')) {
        if (failingDays) throw ApiException('No se pudo cargar', 500);
        final month = path.split('month=').last;
        requested.add(month);
        return {'days': trained[month] ?? <String>[]};
      }
      if (method == 'PUT') {
        puts.add(List<String>.from(body!['days'] as List));
        workouts.first['days'] = puts.last;
      }
      return {'workouts': workouts, 'workout': workouts.isEmpty ? null : workouts.first};
    });
    auth.user = User(id: 'u1', name: 'Marta', email: 'marta@example.com', role: 'USER');
    auth.token = 't';
    auth.refreshToken = 'r';

    await tester.pumpWidget(ChangeNotifierProvider<AuthProvider>.value(
      value: auth,
      child: MaterialApp(theme: AppTheme.dark(), home: Scaffold(body: PlanScreen(reminders: ReminderService(phone)))),
    ));
    await tester.pumpAndSettle();
  }

  Future<void> openMonth(WidgetTester tester, {Size size = const Size(390, 2400)}) async {
    await openPlan(tester, size: size);
    await tester.tap(find.text('Mes'));
    await tester.pumpAndSettle();
  }

  Container tile(WidgetTester tester, DateTime d) => tester.widget<Container>(find.byKey(Key('month-${key(d)}')));

  testWidgets('el mes enseña el mes grande, el año y los entrenos hechos sobre los previstos, sin segunda cabecera', (tester) async {
    await openMonth(tester);

    final names = ['ENERO', 'FEBRERO', 'MARZO', 'ABRIL', 'MAYO', 'JUNIO', 'JULIO', 'AGOSTO', 'SEPTIEMBRE', 'OCTUBRE', 'NOVIEMBRE', 'DICIEMBRE'];
    expect(find.text(names[now.month - 1]), findsOneWidget);
    expect(find.text('${now.year}'), findsOneWidget);
    expect(find.text('ENTRENOS'), findsOneWidget);
    expect(find.text('1'), findsWidgets);
    expect(find.text('Entrenado'), findsOneWidget);
    expect(find.text('Planificado'), findsOneWidget);
    expect(find.text('Hoy'), findsOneWidget);
    // La vista vive dentro de Plan: no sale la cabecera "Calendario" de la pantalla antigua
    expect(find.text('Calendario'), findsNothing);
    expect(find.text('PLAN'), findsOneWidget);
  });

  testWidgets('un día entrenado, uno planificado y hoy se ven distintos', (tester) async {
    await openMonth(tester);
    final done = firstWith(trainedWeekday);
    final planned = firstWith(plannedWeekday);

    // Entrenado: fondo amarillo tenue, sin borde discontinuo
    expect((tile(tester, done).decoration as BoxDecoration).color, AppColors.spot.withValues(alpha: 0.14));
    expect(find.byKey(Key('planned-${key(done)}')), findsNothing);
    // Planificado: con borde discontinuo y sin el relleno amarillo
    expect(find.byKey(Key('planned-${key(planned)}')), findsOneWidget);
    expect((tile(tester, planned).decoration as BoxDecoration).color, isNot(AppColors.spot));
    expect(find.descendant(of: find.byKey(Key('month-${key(planned)}')), matching: find.text('PIE')), findsOneWidget);
    // Hoy: relleno amarillo
    expect((tile(tester, today).decoration as BoxDecoration).color, AppColors.spot);

    // Y cada uno lo dice a quien usa un lector de pantalla
    expect(find.bySemanticsLabel('Día ${done.day}, entrenado'), findsWidgets);
    expect(find.bySemanticsLabel('Día ${planned.day}, planificado'), findsWidgets);
    expect(find.bySemanticsLabel('Día ${today.day}, hoy'), findsOneWidget);
  });

  testWidgets('al abrir, el panel es el de hoy; al tocar un día planificado enseña su rutina, su figura y los botones', (tester) async {
    await openMonth(tester);

    expect(find.text('HOY'), findsOneWidget);
    expect(find.text('Sin rutina este día'), findsOneWidget);

    final planned = firstWith(plannedWeekday);
    await tester.tap(find.byKey(Key('month-${key(planned)}')));
    await tester.pumpAndSettle();

    expect(find.text('TOCA'), findsOneWidget);
    expect(find.text('${weekDays[planned.weekday - 1].$2.toUpperCase()} ${planned.day}'), findsOneWidget);
    expect(find.text('Pierna'), findsOneWidget);
    expect(find.text('1 ejercicios · 4 series'), findsOneWidget);
    expect(find.text('Empezar'), findsOneWidget);
    expect(find.text('Ver'), findsOneWidget);
    expect(find.text('Asignar rutina'), findsOneWidget);
    expect(find.byTooltip('Quitar de este día'), findsOneWidget);
    expect(find.text('Sin rutina este día'), findsNothing);
  });

  testWidgets('con rutina hoy, el panel dice TOCA HOY', (tester) async {
    workouts = [pierna(days: [weekdayKey(today.weekday)])];
    await openMonth(tester);

    expect(find.text('TOCA HOY'), findsOneWidget);
    expect(find.text('Pierna'), findsOneWidget);
  });

  testWidgets('un día entrenado se anuncia como ENTRENADO en el panel', (tester) async {
    await openMonth(tester);

    await tester.tap(find.byKey(Key('month-${key(firstWith(trainedWeekday))}')));
    await tester.pumpAndSettle();

    expect(find.text('ENTRENADO'), findsOneWidget);
  });

  testWidgets('asignar una rutina a un día sin ella la guarda en la API y el panel la enseña', (tester) async {
    workouts = [pierna(days: <String>[])];
    await openMonth(tester);

    await tester.tap(find.text('Asignar rutina'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Pierna'));
    await tester.pumpAndSettle();

    expect(puts, [
      [weekdayKey(today.weekday)]
    ]);
    expect(find.text('TOCA HOY'), findsOneWidget);
    expect(find.text('Empezar'), findsOneWidget);
  });

  testWidgets('quitar la rutina del día la saca del panel y sigue sincronizando los avisos', (tester) async {
    workouts = [pierna(days: [weekdayKey(today.weekday)])];
    await openMonth(tester);

    await tester.tap(find.byTooltip('Quitar de este día'));
    await tester.pumpAndSettle();

    expect(puts, [<String>[]]);
    expect(find.text('Sin rutina este día'), findsOneWidget);
  });

  testWidgets('Ver abre la rutina para editarla', (tester) async {
    workouts = [pierna(days: [weekdayKey(today.weekday)])];
    await openMonth(tester);

    await tester.tap(find.text('Ver'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.byType(RoutineEditScreen), findsOneWidget);
  });

  testWidgets('el nombre largo de la rutina se ve entero en el panel, sin cortarse', (tester) async {
    const nombre = 'Día de hombro y brazos';
    workouts = [pierna(days: [weekdayKey(today.weekday)])..['name'] = nombre];
    await openMonth(tester);

    final texto = tester.renderObject<RenderParagraph>(find.text(nombre));
    expect(texto.didExceedMaxLines, isFalse);
    expect(tester.takeException(), isNull);
  });

  testWidgets('al pasar al mes anterior se piden y se ven sus días entrenados', (tester) async {
    final day = DateTime(previousMonth.year, previousMonth.month, 10);
    trained[monthKey(previousMonth)] = [key(day), key(DateTime(previousMonth.year, previousMonth.month, 11))];
    await openMonth(tester);

    await tester.tap(find.byTooltip('Mes anterior'));
    await tester.pumpAndSettle();

    expect(requested, contains(monthKey(previousMonth)));
    expect(find.bySemanticsLabel('Día 10, entrenado'), findsWidgets);
    expect(find.bySemanticsLabel('Día 11, entrenado'), findsWidgets);
    // Hoy no es de ese mes: ninguna ficha lleva el relleno amarillo
    expect(find.byKey(Key('month-${key(today)}')), findsNothing);
  });

  testWidgets('si no se pueden cargar los días, sale el mensaje y no un calendario sin marcas', (tester) async {
    failingDays = true;
    await openMonth(tester);

    expect(find.text('No se pudo cargar'), findsOneWidget);
    expect(find.byKey(Key('month-${key(today)}')), findsNothing);
    // El panel y las rutinas siguen ahí
    expect(find.text('Asignar rutina'), findsOneWidget);
  });

  testWidgets('Plan dice que es calendario y rutinas, y sus secciones son cabeceras', (tester) async {
    final semantics = tester.ensureSemantics();
    await openPlan(tester);

    expect(find.text('Calendario y rutinas'), findsOneWidget);
    for (final title in [find.text('PLAN'), find.textContaining('Semana del'), find.text('TUS RUTINAS')]) {
      expect(tester.getSemantics(title), containsSemantics(isHeader: true));
    }
    semantics.dispose();
  });

  testWidgets('Nueva rutina está en la cabecera de la sección, antes de las tarjetas', (tester) async {
    await openPlan(tester);

    final button = find.ancestor(of: find.text('Nueva rutina'), matching: find.bySubtype<OutlinedButton>());
    expect(tester.getSize(button).height, greaterThanOrEqualTo(48));
    expect(tester.getTopLeft(button).dy, lessThan(tester.getTopLeft(find.text('PIERNA')).dy));
  });

  testWidgets('el atajo Ir a mis rutinas baja hasta la sección de rutinas', (tester) async {
    await openPlan(tester, size: const Size(390, 500));
    final before = tester.getTopLeft(find.text('TUS RUTINAS')).dy;

    await tester.tap(find.text('Ir a mis rutinas (1)'));
    await tester.pumpAndSettle();

    expect(tester.getTopLeft(find.text('TUS RUTINAS')).dy, lessThan(before - 50));
  });

  testWidgets('sin rutinas no hay atajo a las rutinas', (tester) async {
    workouts = [];
    await openPlan(tester);

    expect(find.textContaining('Ir a mis rutinas'), findsNothing);
  });

  for (final month in [false, true]) {
    testWidgets('con el texto a 1.5x Plan no desborda en ${month ? 'Mes' : 'Semana'}', (tester) async {
      tester.platformDispatcher.textScaleFactorTestValue = 1.5;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      workouts = [pierna(days: [weekdayKey(today.weekday)])..['name'] = 'Día de hombro y brazos'];

      if (month) {
        await openMonth(tester, size: const Size(360, 2400));
      } else {
        await openPlan(tester, size: const Size(360, 2400));
      }

      expect(tester.takeException(), isNull);
    });
  }
}
