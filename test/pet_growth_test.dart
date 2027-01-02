import 'package:app_spotter/models/progress.dart';
import 'package:app_spotter/screens/pet_growth_screen.dart';
import 'package:app_spotter/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

// La pantalla de evolución: una vez por etapa, y nunca sin haber visto antes la mascota
void main() {
  ProgressSummary summary(int weeks) => ProgressSummary(streak: 0, weeklyStreak: weeks, weekSessions: 0, weeklyGoal: 3, records: [], weeks: []);

  Future<void> show(WidgetTester tester, int weeks, {String? userId = 'u1', bool reduce = false}) async {
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.dark(),
      builder: (context, child) => MediaQuery(data: MediaQuery.of(context).copyWith(disableAnimations: reduce), child: child!),
      home: Builder(
        builder: (context) => TextButton(onPressed: () => showPetGrowthIfNeeded(context, summary: summary(weeks), userId: userId), child: const Text('abrir')),
      ),
    ));
    await tester.tap(find.text('abrir'));
    // Sin pumpAndSettle: se quiere ver la animación a medias
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
  }

  Future<String?> saved() async => (await SharedPreferences.getInstance()).getString('petStage.u1');

  setUp(() => SharedPreferences.setMockInitialValues({'petStage.u1': 'young'}));

  testWidgets('al crecer sale, con «Saltar» durante la animación, y solo una vez', (tester) async {
    await show(tester, 4);

    expect(find.text('Saltar'), findsOneWidget);
    expect(find.text('Seguir').hitTestable(), findsNothing);
    expect(await saved(), 'adult');
    // El oro llena la pantalla también mientras dura la animación
    await tester.pump(const Duration(milliseconds: 100));
    expect(tester.getSize(find.byKey(const ValueKey('pet-growth-background'))), const Size(800, 600));

    await tester.tap(find.text('Saltar'));
    await tester.pumpAndSettle();
    expect(find.text('OSI YA ES ATLETA'), findsOneWidget);
    expect(find.text('Has cumplido tu objetivo 4 semanas seguidas.'), findsOneWidget);
    expect(find.text('Saltar'), findsNothing);

    await tester.tap(find.text('Seguir'));
    await tester.pumpAndSettle();
    expect(find.text('abrir'), findsOneWidget);
    expect(find.text('Seguir'), findsNothing);

    await tester.tap(find.text('abrir'));
    await tester.pumpAndSettle();
    expect(find.text('Seguir'), findsNothing);
  });

  testWidgets('sin saltar, el final llega solo', (tester) async {
    await show(tester, 4);
    await tester.pumpAndSettle();

    expect(find.text('Seguir').hitTestable(), findsOneWidget);
    expect(find.text('Saltar'), findsNothing);
  });

  testWidgets('del huevo sale «Ha nacido»', (tester) async {
    SharedPreferences.setMockInitialValues({'petStage.u1': 'egg', 'petSpecies.u1': 'koala'});
    await show(tester, 1);
    await tester.pumpAndSettle();

    expect(find.text('HA NACIDO KOALA'), findsOneWidget);
    expect(find.text('Has cumplido tu primera semana.'), findsOneWidget);
  });

  testWidgets('la primera vez se apunta y no sale', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await show(tester, 4);
    await tester.pumpAndSettle();

    expect(find.text('Seguir'), findsNothing);
    expect(await saved(), 'adult');
  });

  testWidgets('si la racha baja se apunta la etapa nueva sin enseñar nada', (tester) async {
    await show(tester, 0);
    await tester.pumpAndSettle();

    expect(find.text('Seguir'), findsNothing);
    expect(await saved(), 'egg');
  });

  testWidgets('con la misma etapa o sin usuario no sale', (tester) async {
    await show(tester, 2);
    await tester.pumpAndSettle();
    expect(find.text('Seguir'), findsNothing);

    await show(tester, 8, userId: null);
    await tester.pumpAndSettle();
    expect(find.text('Seguir'), findsNothing);
    expect(await saved(), 'young');
  });

  testWidgets('si lo guardado no se puede leer no falla', (tester) async {
    SharedPreferences.setMockInitialValues({'petStage.u1': 7});
    await show(tester, 4);
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('Seguir'), findsNothing);
  });

  testWidgets('con movimiento reducido sale el final, quieto', (tester) async {
    await show(tester, 4, reduce: true);
    await tester.pump();

    expect(find.text('Seguir').hitTestable(), findsOneWidget);
    expect(find.text('Saltar'), findsNothing);
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets('a 320 px y con letra grande no se sale nada', (tester) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 1.3;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

    await show(tester, 4);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
