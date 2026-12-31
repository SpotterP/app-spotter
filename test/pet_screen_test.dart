import 'package:app_spotter/models/progress.dart';
import 'package:app_spotter/screens/pet_screen.dart';
import 'package:app_spotter/theme/app_theme.dart';
import 'package:app_spotter/utils/streak_pet.dart';
import 'package:app_spotter/widgets/mascot_art.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

// «Tu mascota»: la elegida, cómo crece y la rejilla por familias
void main() {
  ProgressSummary summary(int weeks, {int sessions = 2, int goal = 4}) =>
      ProgressSummary(streak: 0, weeklyStreak: weeks, weekSessions: sessions, weeklyGoal: goal, records: [], weeks: []);

  Future<void> pump(WidgetTester tester, ProgressSummary s, {String? userId = 'u1', bool reduce = false, double text = 1}) async {
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.dark(),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(disableAnimations: reduce, textScaler: TextScaler.linear(text)),
        child: child!,
      ),
      home: PetScreen(summary: s, userId: userId),
    ));
    await tester.pumpAndSettle();
  }

  MascotIllustration hero(WidgetTester tester) => tester.widget<MascotIllustration>(find.byType(MascotIllustration).first);

  Future<void> tapVisible(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('veo la elegida, su etapa, la racha y lo que falta', (tester) async {
    SharedPreferences.setMockInitialValues({'petSpecies.u1': 'lobo'});
    await pump(tester, summary(3));

    expect(hero(tester).species, PetSpecies.lobo);
    expect(hero(tester).stage, PetStage.young);
    expect(find.text('LOBO'), findsOneWidget);
    expect(find.text('Novato, 3 semanas seguidas'), findsOneWidget);
    expect(find.text('Con 2 entrenos más esta semana pasa a Atleta.'), findsOneWidget);
    expect(find.textContaining('tu objetivo de 4 días'), findsOneWidget);
  });

  testWidgets('los textos de crecimiento según lo que falte', (tester) async {
    await pump(tester, summary(0, sessions: 3));
    expect(find.text('Huevo, esperando su primera semana'), findsOneWidget);
    expect(find.text('Con 1 entreno más esta semana pasa a Cachorro.'), findsOneWidget);

    await pump(tester, summary(1));
    expect(find.text('Cachorro, 1 semana seguida'), findsOneWidget);

    await pump(tester, summary(4));
    expect(find.text('Le faltan 4 semanas para ser Campeón.'), findsOneWidget);

    await pump(tester, summary(3, sessions: 4));
    expect(find.text('Le falta 1 semana para ser Atleta.'), findsOneWidget);

    await pump(tester, summary(8));
    expect(find.text('Ha llegado a lo más alto.'), findsOneWidget);
  });

  testWidgets('las cinco etapas en fila, con las que faltan apagadas', (tester) async {
    final handle = tester.ensureSemantics();
    await pump(tester, summary(3));

    double opacity(PetStage stage) => tester.widget<Opacity>(find.byKey(ValueKey('pet-step-${stage.name}'))).opacity;
    expect(PetStage.values.map(opacity), [1, 1, 1, .45, .45]);
    expect(find.bySemanticsLabel('Cachorro, 1 semana, conseguida'), findsOneWidget);
    expect(find.bySemanticsLabel('Novato, 2 semanas, la etapa de ahora'), findsOneWidget);
    expect(find.bySemanticsLabel('Campeón, 8 semanas, todavía no'), findsOneWidget);
    handle.dispose();
  });

  testWidgets('el lector de pantalla oye especie, etapa, racha y lo que falta', (tester) async {
    final handle = tester.ensureSemantics();
    await pump(tester, summary(3));

    expect(find.bySemanticsLabel(RegExp('Osi, etapa Novato. 3 semanas de racha. Te falta 1 semana para evolucionar a Atleta')), findsOneWidget);
    handle.dispose();
  });

  testWidgets('las tres familias enseñan las 31, cada una con su nombre y su frase', (tester) async {
    await pump(tester, summary(3));
    // Se abre por la familia de la elegida
    expect(find.byKey(const ValueKey('pet-osi')), findsOneWidget);

    for (final family in PetFamily.values) {
      await tapVisible(tester, find.byKey(ValueKey('family-${family.name}')));
      for (final species in petFamilies[family]!) {
        final cell = find.byKey(ValueKey('pet-${species.name}'));
        expect(cell, findsOneWidget, reason: species.name);
        expect(find.descendant(of: cell, matching: find.text(petSpeciesNames[species]!)), findsOneWidget);
        expect(find.descendant(of: cell, matching: find.text(petSpeciesDescriptions[species]!)), findsOneWidget);
      }
      final grid = find.byWidgetPredicate((w) => w.key is ValueKey && '${(w.key! as ValueKey).value}'.startsWith('pet-') && !'${(w.key! as ValueKey).value}'.startsWith('pet-step'));
      expect(grid, findsNWidgets(petFamilies[family]!.length));
    }
  });

  testWidgets('elegir una de otra familia la guarda, sube arriba y salta', (tester) async {
    await pump(tester, summary(3));
    await tapVisible(tester, find.byKey(const ValueKey('family-bold')));
    final cell = find.byKey(const ValueKey('pet-mapache'));
    await tester.ensureVisible(cell);
    await tester.pumpAndSettle();
    final scroll = tester.state<ScrollableState>(find.byType(Scrollable).first).position;
    expect(scroll.pixels, greaterThan(0));

    await tester.tap(cell);
    await tester.pumpAndSettle();

    expect(await loadPetSpecies('u1'), PetSpecies.mapache);
    expect(scroll.pixels, 0);
    expect(hero(tester).species, PetSpecies.mapache);
    expect(hero(tester).cheer, 1);
    expect(find.text('MAPACHE'), findsOneWidget);

    // Al volver a abrir se recupera por su id, con su familia
    await tester.pumpWidget(const SizedBox());
    await pump(tester, summary(3));
    expect(hero(tester).species, PetSpecies.mapache);
    expect(find.byKey(const ValueKey('pet-mapache')), findsOneWidget);
  });

  testWidgets('con movimiento reducido se elige sin animar', (tester) async {
    await pump(tester, summary(3), reduce: true);
    final cell = find.byKey(const ValueKey('pet-tigre'));
    await tester.ensureVisible(cell);
    await tester.tap(cell);
    await tester.pump();

    expect(tester.hasRunningAnimations, isFalse);
    expect(hero(tester).species, PetSpecies.tigre);
    expect(hero(tester).cheer, 0);
  });

  testWidgets('a 320 px y con letra al 130 % no se sale nada en ninguna familia', (tester) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await pump(tester, summary(3), text: 1.3);
    for (final family in PetFamily.values) {
      await tapVisible(tester, find.byKey(ValueKey('family-${family.name}')));
      expect(tester.takeException(), isNull, reason: family.name);
    }
  });
}
