import 'package:app_spotter/models/progress.dart';
import 'package:app_spotter/utils/streak_pet.dart';
import 'package:app_spotter/widgets/mascot_art.dart';
import 'package:app_spotter/widgets/streak_pet.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

// Las 31 especies del catálogo (las 11 originales y las 20 del artboard):
// cada una tiene nombre y descripción, se dibuja en las 5 etapas sin excepción
// y aparece en el selector de compañero.
void main() {
  Widget app(Widget child) => MaterialApp(home: Scaffold(body: SingleChildScrollView(child: child)));

  ProgressSummary summary(int weeks, {int sessions = 2, int goal = 3}) =>
      ProgressSummary(streak: 0, weeklyStreak: weeks, weekSessions: sessions, weeklyGoal: goal, records: [], weeks: []);

  const ids = [
    'osi', 'zori', 'michi', 'dragon', 'panda', 'perro', 'gato', 'tigre', 'zorro', 'lobo', 'conejo',
    'leon', 'elefante', 'jirafa', 'mono', 'rana', 'tortuga', 'buho', 'pinguino', 'ballena', 'delfin',
    'pulpo', 'abeja', 'mariposa', 'dinosaurio', 'unicornio', 'koala', 'hipopotamo', 'canguro', 'erizo', 'mapache',
  ];
  const names = [
    'Osi', 'Zori', 'Michi', 'Dragón', 'Panda', 'Perro', 'Gato', 'Tigre', 'Zorro', 'Lobo', 'Conejo',
    'León', 'Elefante', 'Jirafa', 'Mono', 'Rana', 'Tortuga', 'Búho', 'Pingüino', 'Ballena', 'Delfín',
    'Pulpo', 'Abeja', 'Mariposa', 'Dinosaurio', 'Unicornio', 'Koala', 'Hipopótamo', 'Canguro', 'Erizo', 'Mapache',
  ];
  // Las 20 especies nuevas del artboard
  const nuevas = [
    'leon', 'elefante', 'jirafa', 'mono', 'rana', 'tortuga', 'buho', 'pinguino', 'ballena', 'delfin',
    'pulpo', 'abeja', 'mariposa', 'dinosaurio', 'unicornio', 'koala', 'hipopotamo', 'canguro', 'erizo', 'mapache',
  ];

  group('catálogo de 31 especies', () {
    test('los 31 id, nombre y descripción de cada especie', () {
      expect(PetSpecies.values.map((s) => s.name).toList(), ids);
      expect(PetSpecies.values.map((s) => petSpeciesNames[s]).toList(), names);
      for (final species in PetSpecies.values) {
        expect(petSpeciesDescriptions[species], isNotNull);
        expect(petSpeciesDescriptions[species]!, isNotEmpty);
      }
    });

    test('las 20 especies nuevas llevan su nombre en español y descripción corta', () {
      for (final id in nuevas) {
        final species = PetSpecies.values.asNameMap()[id];
        expect(species, isNotNull, reason: 'falta la especie $id');
        expect(petSpeciesNames[species!], isNotNull);
        expect(petSpeciesDescriptions[species], isNotNull);
        expect(petSpeciesDescriptions[species]!.length, lessThanOrEqualTo(24), reason: 'descripción larga para $id');
      }
    });

    test('cada especie se guarda y se carga por usuario', () async {
      SharedPreferences.setMockInitialValues({});
      for (final species in PetSpecies.values) {
        await savePetSpecies('u1', species);
        expect(await loadPetSpecies('u1'), species);
        expect((await SharedPreferences.getInstance()).getString('petSpecies.u1'), species.name);
      }
    });
  });

  group('dibujo', () {
    testWidgets('las 31 especies en las 5 etapas se dibujan sin excepción', (tester) async {
      for (final species in PetSpecies.values) {
        for (final stage in PetStage.values) {
          await tester.pumpWidget(
            app(MascotIllustration(key: ValueKey('$species$stage'), species: species, stage: stage, animate: false)),
          );
          expect(tester.takeException(), isNull, reason: '${species.name} en ${petNames[stage]}');
        }
      }
    });

    testWidgets('una especie nueva se dibuja también con movimiento reducido', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: MediaQuery(
            data: MediaQueryData(disableAnimations: true),
            child: Scaffold(body: MascotIllustration(species: PetSpecies.unicornio, stage: PetStage.champion)),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });

    testWidgets('la etiqueta semántica lleva el nombre de la especie', (tester) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(app(const MascotIllustration(species: PetSpecies.dragon, stage: PetStage.adult, animate: false)));
      expect(find.bySemanticsLabel('Dragón, Atleta'), findsOneWidget);
      await tester.pumpWidget(app(const MascotIllustration(species: PetSpecies.leon, stage: PetStage.adult, animate: false)));
      expect(find.bySemanticsLabel('León, Atleta'), findsOneWidget);
      handle.dispose();
    });
  });

  group('selector de compañero', () {
    setUp(() => SharedPreferences.setMockInitialValues({}));

    testWidgets('la hoja lista las 31 con nombre, descripción y dibujo', (tester) async {
      await tester.pumpWidget(app(StreakPet(summary: summary(3), userId: 'u1')));
      await tester.pumpAndSettle();

      await tester.tap(find.widgetWithText(OutlinedButton, 'Cambiar compañero'));
      await tester.pumpAndSettle();

      final sheet = find.byType(BottomSheet);
      expect(find.descendant(of: sheet, matching: find.text('Elige tu compañero')), findsOneWidget);
      for (final species in PetSpecies.values) {
        expect(
          find.descendant(of: sheet, matching: find.text(petSpeciesNames[species]!)),
          findsOneWidget,
          reason: 'falta ${petSpeciesNames[species]} en la hoja',
        );
        expect(
          find.descendant(of: sheet, matching: find.text(petSpeciesDescriptions[species]!)),
          findsOneWidget,
          reason: 'falta la descripción de ${petSpeciesNames[species]}',
        );
      }
      expect(find.descendant(of: sheet, matching: find.byType(ListTile)), findsNWidgets(31));
      expect(find.descendant(of: sheet, matching: find.byType(MascotIllustration)), findsNWidgets(31));
    });

    testWidgets('se puede elegir una especie nueva y queda guardada', (tester) async {
      await tester.pumpWidget(app(StreakPet(summary: summary(3), userId: 'u1')));
      await tester.pumpAndSettle();

      await tester.tap(find.widgetWithText(OutlinedButton, 'Cambiar compañero'));
      await tester.pumpAndSettle();
      await tester.tap(find.descendant(of: find.byType(BottomSheet), matching: find.text('Dragón')));
      await tester.pumpAndSettle();

      expect(await loadPetSpecies('u1'), PetSpecies.dragon);
      expect(find.text('Dragón'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('se puede elegir una de las 20 nuevas y se recupera por su id', (tester) async {
      await tester.pumpWidget(app(StreakPet(summary: summary(3), userId: 'u1')));
      await tester.pumpAndSettle();

      await tester.tap(find.widgetWithText(OutlinedButton, 'Cambiar compañero'));
      await tester.pumpAndSettle();
      final tile = find.descendant(of: find.byType(BottomSheet), matching: find.text('Mapache'));
      await tester.ensureVisible(tile);
      await tester.pumpAndSettle();
      await tester.tap(tile);
      await tester.pumpAndSettle();

      expect(await loadPetSpecies('u1'), PetSpecies.mapache);
      expect(find.text('Mapache'), findsOneWidget);
      expect(tester.takeException(), isNull);

      // Al volver a abrir, la especie guardada se recupera por su id
      SharedPreferences.setMockInitialValues({'petSpecies.u1': 'mapache'});
      await tester.pumpWidget(app(StreakPet(key: const ValueKey('recarga'), summary: summary(3), userId: 'u1')));
      await tester.pumpAndSettle();
      expect(tester.widget<MascotIllustration>(find.byType(MascotIllustration)).species, PetSpecies.mapache);
      expect(find.text('Mapache'), findsOneWidget);
    });
  });
}
