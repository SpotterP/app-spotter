import 'package:app_spotter/models/progress.dart';
import 'package:app_spotter/utils/streak_pet.dart';
import 'package:app_spotter/widgets/mascot_art.dart';
import 'package:app_spotter/widgets/streak_pet.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

// Las 8 especies nuevas del catálogo: cada una tiene nombre y descripción,
// se dibuja en las 5 etapas sin excepción y aparece en el selector de compañero.
void main() {
  Widget app(Widget child) => MaterialApp(home: Scaffold(body: SingleChildScrollView(child: child)));

  ProgressSummary summary(int weeks, {int sessions = 2, int goal = 3}) =>
      ProgressSummary(streak: 0, weeklyStreak: weeks, weekSessions: sessions, weeklyGoal: goal, records: [], weeks: []);

  group('catálogo de 11 especies', () {
    test('los 11 id, nombre y descripción de cada especie', () {
      expect(PetSpecies.values.map((s) => s.name).toList(), [
        'osi', 'zori', 'michi', 'dragon', 'panda', 'perro', 'gato', 'tigre', 'zorro', 'lobo', 'conejo',
      ]);
      expect(PetSpecies.values.map((s) => petSpeciesNames[s]).toList(), [
        'Osi', 'Zori', 'Michi', 'Dragón', 'Panda', 'Perro', 'Gato', 'Tigre', 'Zorro', 'Lobo', 'Conejo',
      ]);
      for (final species in PetSpecies.values) {
        expect(petSpeciesDescriptions[species], isNotNull);
        expect(petSpeciesDescriptions[species]!, isNotEmpty);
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
    testWidgets('las 11 especies en las 5 etapas se dibujan sin excepción', (tester) async {
      for (final species in PetSpecies.values) {
        for (final stage in PetStage.values) {
          await tester.pumpWidget(
            app(MascotIllustration(key: ValueKey('$species$stage'), species: species, stage: stage, animate: false)),
          );
          expect(tester.takeException(), isNull, reason: '${species.name} en ${petNames[stage]}');
        }
      }
    });

    testWidgets('la etiqueta semántica lleva el nombre de la especie', (tester) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(app(const MascotIllustration(species: PetSpecies.dragon, stage: PetStage.adult, animate: false)));
      expect(find.bySemanticsLabel('Dragón, Atleta'), findsOneWidget);
      handle.dispose();
    });
  });

  group('selector de compañero', () {
    setUp(() => SharedPreferences.setMockInitialValues({}));

    testWidgets('la hoja lista las 11 con nombre, descripción y dibujo', (tester) async {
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
      expect(find.descendant(of: sheet, matching: find.byType(ListTile)), findsNWidgets(11));
      expect(find.descendant(of: sheet, matching: find.byType(MascotIllustration)), findsNWidgets(11));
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
  });
}
