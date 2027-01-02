import 'package:app_spotter/providers/auth_provider.dart';
import 'package:app_spotter/providers/theme_provider.dart';
import 'package:app_spotter/providers/usage_provider.dart';
import 'package:app_spotter/screens/home_screen.dart';
import 'package:app_spotter/screens/meals_screen.dart';
import 'package:app_spotter/screens/plan_screen.dart';
import 'package:app_spotter/screens/profile_screen.dart';
import 'package:app_spotter/screens/progress_screen.dart';
import 'package:app_spotter/screens/training_screen.dart';
import 'package:app_spotter/services/training_draft_store.dart';
import 'package:app_spotter/theme/app_theme.dart';
import 'package:app_spotter/widgets/home/history_request.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../nav_bar_helpers.dart';

// app-spotter#261 / S1: cambiar de pestaña debe ser instantáneo y sin desmontar
// nada. El HomeScreen mantiene las cinco pestañas vivas en un IndexedStack: al
// cambiar de pestaña no se remontan los States, no se repiten las peticiones ya
// hechas y no se vuelve a los esqueletos de carga. El refetch solo ocurre cuando
// hay un cambio de datos de verdad (por ejemplo, borrar una rutina en Plan).

// La rutina de mentira que devuelve la API falsa: con días vacíos no se asigna a
// ningún día, así que solo se enseña en la lista de rutinas de Plan.
const _pierna = {'_id': 'w1', 'name': 'Pierna', 'days': <String>[], 'exercises': <dynamic>[]};

// API falsa que cuenta cada petición (método + ruta sin query) y sirve respuestas
// válidas y vacías para todo lo que piden las pestañas.
class _Api {
  final Map<String, int> counts = {};

  // tras borrar la rutina, las peticiones de rutinas ya no la devuelven
  bool _deleted = false;

  Future<Map<String, dynamic>> handle(String method, String path) async {
    final base = path.split('?').first;
    counts['$method $base'] = (counts['$method $base'] ?? 0) + 1;

    if (method == 'DELETE' && base == '/users/me/workouts/w1') {
      _deleted = true;
      return {};
    }

    return switch (base) {
      '/users/me/workouts' => {'workouts': _deleted ? <dynamic>[] : [_pierna]},
      '/users/me/workouts/w1' => {'workout': _pierna},
      '/users/me/sessions/days' => {'days': <String>[]},
      '/users/me/progress/summary' => {'summary': <String, dynamic>{}},
      '/users/me/progress' => {'progress': <String, dynamic>{}},
      '/users/me/progress/muscles' => {'muscles': <String, dynamic>{}},
      '/users/me/meals' => {'meals': <dynamic>[]},
      '/users/me/sessions' => {'sessions': <dynamic>[], 'pagination': <String, dynamic>{}},
      '/users/me' => {'user': <String, dynamic>{}, 'profile': <String, dynamic>{}},
      '/users/me/friends' => {'friends': <dynamic>[], 'requests': <dynamic>[]},
      _ => <String, dynamic>{},
    };
  }

  int countOf(String key) => counts[key] ?? 0;
}

Future<_Api> _pumpHome(WidgetTester tester) async {
  SharedPreferences.setMockInitialValues({});
  FlutterSecureStorage.setMockInitialValues({});
  TrainingDraftStore.current.value = null;

  final api = _Api();
  final auth = AuthProvider(
    httpRequest: (path, {method = 'GET', body, token}) async => api.handle(method, path),
  );
  addTearDown(auth.dispose);

  await tester.pumpWidget(
    MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => ThemeProvider()),
        ChangeNotifierProvider(create: (_) => UsageProvider()),
      ],
      child: ChangeNotifierProvider<AuthProvider>.value(
        value: auth,
        child: MaterialApp(theme: AppTheme.light(), home: const HomeScreen()),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return api;
}

// Toca una pestaña de la barra de abajo por la clave de su hueco (el icono outlined solo existe
// en las pestañas que no están elegidas) y espera a que el árbol quede en reposo.
Future<void> tapTab(WidgetTester tester, IconData icon) => tapNavTab(tester, navTabIds[icon]!);

// Las rutinas están en la vista Rutinas de Plan
Future<void> openRoutines(WidgetTester tester) async {
  await tapTab(tester, Icons.calendar_month_outlined);
  await tester.tap(find.byKey(const Key('plan-routines')));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('cambiar de pestaña no desmonta ninguna pestaña: el IndexedStack y los States sobreviven', (tester) async {
    await _pumpHome(tester);

    final stackElement = tester.element(find.byType(IndexedStack));
    final training = tester.state(find.byType(TrainingScreen, skipOffstage: false));
    final plan = tester.state(find.byType(PlanScreen, skipOffstage: false));
    final progress = tester.state(find.byType(ProgressScreen, skipOffstage: false));
    final meals = tester.state(find.byType(MealsScreen, skipOffstage: false));
    final profile = tester.state(find.byType(ProfileScreen, skipOffstage: false));

    // Perfil -> Comidas -> Progreso -> Plan -> Entrenar
    await tapTab(tester, Icons.person_outline);
    await tapTab(tester, Icons.restaurant_outlined);
    await tapTab(tester, Icons.bar_chart_outlined);
    await tapTab(tester, Icons.calendar_month_outlined);
    await tapTab(tester, Icons.fitness_center_outlined);

    // Mismo IndexedStack y mismos States: ninguna pestaña se ha desmontado ni
    // remontado (si se remontaran, initState y sus cargas se repetirían)
    expect(tester.element(find.byType(IndexedStack)), same(stackElement));
    expect(tester.state(find.byType(TrainingScreen, skipOffstage: false)), same(training));
    expect(tester.state(find.byType(PlanScreen, skipOffstage: false)), same(plan));
    expect(tester.state(find.byType(ProgressScreen, skipOffstage: false)), same(progress));
    expect(tester.state(find.byType(MealsScreen, skipOffstage: false)), same(meals));
    expect(tester.state(find.byType(ProfileScreen, skipOffstage: false)), same(profile));
  });

  testWidgets('recorrer las pestañas no repite ninguna petición de la API', (tester) async {
    final api = await _pumpHome(tester);
    final before = Map<String, int>.of(api.counts);

    await tapTab(tester, Icons.person_outline);
    await tapTab(tester, Icons.restaurant_outlined);
    await tapTab(tester, Icons.bar_chart_outlined);
    await tapTab(tester, Icons.calendar_month_outlined);
    await tapTab(tester, Icons.fitness_center_outlined);

    // Cambiar de pestaña no dispara ninguna petición nueva: los contadores no se tocan
    expect(api.counts, before);
  });

  testWidgets('el cambio de pestaña es inmediato: en un solo cuadro la nueva pestaña está elegida y no hay dos pilas', (tester) async {
    await _pumpHome(tester);

    await tester.tap(find.byKey(navSlotKey('perfil')));
    await tester.pump(); // un solo cuadro

    // Sin transición que remontе: hay una única pila y ya marca Perfil
    expect(find.byType(IndexedStack), findsOneWidget);
    expect(tester.widget<IndexedStack>(find.byType(IndexedStack)).index, 4);
    expect(find.byType(ProfileScreen, skipOffstage: false), findsOneWidget);
  });

  testWidgets('la rutina cargada se conserva al cambiar de pestaña y volver, sin volver a pedirla', (tester) async {
    final api = await _pumpHome(tester);

    await openRoutines(tester);
    expect(find.text('PIERNA'), findsWidgets);
    final workouts = api.countOf('GET /users/me/workouts');

    await tapTab(tester, Icons.person_outline); // Perfil
    await tapTab(tester, Icons.calendar_month_outlined); // Plan otra vez

    // La rutina sigue ahí y no se ha vuelto a pedir
    expect(find.text('PIERNA'), findsWidgets);
    expect(api.countOf('GET /users/me/workouts'), workouts);
  });

  testWidgets('borrar una rutina en Plan la quita y refresca en silencio Entrenar', (tester) async {
    final api = await _pumpHome(tester);
    final before = api.countOf('GET /users/me/workouts');

    await openRoutines(tester);

    await tester.tap(find.byKey(const Key('routine-Pierna')));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Borrar la rutina'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(TextButton, 'Borrar'));
    await tester.pumpAndSettle();

    expect(api.countOf('DELETE /users/me/workouts/w1'), 1);
    // La rutina ya no se enseña en Plan
    expect(find.text('PIERNA'), findsNothing);
    // Plan se recarga sola y, además, Entrenar se refresca en silencio (cambio real
    // de datos, no un simple cambio de pestaña): dos peticiones nuevas de rutinas
    expect(api.countOf('GET /users/me/workouts'), before + 2);
  });

  testWidgets('Ver semanas anteriores lleva a Progreso y pide su historial', (tester) async {
    await _pumpHome(tester);
    final before = historyRequests.value;
    await tapTab(tester, Icons.calendar_month_outlined);

    await tester.ensureVisible(find.text('Ver semanas anteriores'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ver semanas anteriores'));
    await tester.pumpAndSettle();

    expect(isNavSelected(tester, 'progreso'), isTrue);
    expect(historyRequests.value, before + 1);
  });

  testWidgets('la barra de abajo mantiene las cinco pestañas en español y marca la elegida', (tester) async {
    await _pumpHome(tester);

    // La barra no lleva etiquetas a la vista: cada destino se anuncia con su tooltip en español
    for (final label in [
      'Entrenar: lo que toca hoy',
      'Plan: rutinas y calendario',
      'Progreso: tu evolución y logros',
      'Comidas: calorías y macros del día',
      'Perfil: tu cuenta y ajustes',
    ]) {
      expect(find.byTooltip(label), findsOneWidget, reason: label);
    }

    // El elegido es Entrenar (y solo él); tras tocar Plan, pasa a serlo Plan
    expect(isNavSelected(tester, 'entrenar'), isTrue);
    expect(isNavSelected(tester, 'plan'), isFalse);

    await tapTab(tester, Icons.calendar_month_outlined);
    expect(isNavSelected(tester, 'plan'), isTrue);
    expect(isNavSelected(tester, 'entrenar'), isFalse);
  });
}
