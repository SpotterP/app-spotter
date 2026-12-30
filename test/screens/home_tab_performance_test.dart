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
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:skeletonizer/skeletonizer.dart';

// app-spotter#261 / S1: el coste de cambiar de pestaña debe ser cero. Estas
// pruebas de rendimiento fijan que recorrer las cinco pestañas no remonta States,
// no repite peticiones de la API, no vuelve a los esqueletos de carga y conserva
// el estado vivo de cada pestaña (por ejemplo, la vista Mes de Plan).

const _pierna = {'_id': 'w1', 'name': 'Pierna', 'days': <String>[], 'exercises': <dynamic>[]};

class _Api {
  final Map<String, int> counts = {};

  Future<Map<String, dynamic>> handle(String method, String path) async {
    final base = path.split('?').first;
    counts['$method $base'] = (counts['$method $base'] ?? 0) + 1;

    return switch (base) {
      '/users/me/workouts' => {'workouts': [_pierna]},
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

Future<void> tapTab(WidgetTester tester, IconData icon) async {
  await tester.tap(find.descendant(of: find.byType(NavigationBar), matching: find.byIcon(icon)));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('recorrer las cinco pestañas dos veces no remonta ningún State ni repite peticiones', (tester) async {
    final api = await _pumpHome(tester);

    final elements = <State>[];
    for (final type in [TrainingScreen, PlanScreen, ProgressScreen, MealsScreen, ProfileScreen]) {
      elements.add(tester.state(find.byType(type, skipOffstage: false)));
    }
    final stackElement = tester.element(find.byType(IndexedStack));
    final before = Map<String, int>.of(api.counts);

    for (var round = 0; round < 2; round++) {
      await tapTab(tester, Icons.person_outline);
      await tapTab(tester, Icons.restaurant_outlined);
      await tapTab(tester, Icons.bar_chart_outlined);
      await tapTab(tester, Icons.calendar_month_outlined);
      await tapTab(tester, Icons.fitness_center_outlined);
    }

    // Mismos States y misma pila: nada se ha desmontado
    expect(tester.element(find.byType(IndexedStack)), same(stackElement));
    expect(tester.state(find.byType(TrainingScreen, skipOffstage: false)), same(elements[0]));
    expect(tester.state(find.byType(PlanScreen, skipOffstage: false)), same(elements[1]));
    expect(tester.state(find.byType(ProgressScreen, skipOffstage: false)), same(elements[2]));
    expect(tester.state(find.byType(MealsScreen, skipOffstage: false)), same(elements[3]));
    expect(tester.state(find.byType(ProfileScreen, skipOffstage: false)), same(elements[4]));

    // Y ninguna petición nueva en todo el recorrido
    expect(api.counts, before);
  });

  testWidgets('al cambiar de pestaña ninguna pestaña vuelve al esqueleto de carga', (tester) async {
    await _pumpHome(tester);

    for (final icon in [
      Icons.person_outline,
      Icons.restaurant_outlined,
      Icons.bar_chart_outlined,
      Icons.calendar_month_outlined,
      Icons.fitness_center_outlined,
    ]) {
      await tester.tap(find.descendant(of: find.byType(NavigationBar), matching: find.byIcon(icon)));
      // Un solo cuadro tras el toque: los datos ya cargados siguen ahí, sin esqueletos
      await tester.pump(const Duration(milliseconds: 16));
      expect(
        find.byWidgetPredicate((w) => w is Skeletonizer && w.enabled),
        findsNothing,
        reason: 'cambiando a la pestaña $icon ha aparecido un esqueleto de carga',
      );
      await tester.pumpAndSettle();
    }
  });

  testWidgets('el modo Mes de Plan sobrevive al cambiar de pestaña y volver', (tester) async {
    await _pumpHome(tester);

    await tapTab(tester, Icons.calendar_month_outlined); // Plan
    await tester.tap(find.descendant(of: find.byType(SegmentedButton<bool>), matching: find.text('Mes')));
    await tester.pumpAndSettle();
    expect(tester.widget<SegmentedButton<bool>>(find.byType(SegmentedButton<bool>)).selected, {true});

    await tapTab(tester, Icons.person_outline); // Perfil
    await tapTab(tester, Icons.calendar_month_outlined); // Plan otra vez

    // El estado vivo de Plan sigue: sigue en la vista Mes
    expect(tester.widget<SegmentedButton<bool>>(find.byType(SegmentedButton<bool>)).selected, {true});
  });
}