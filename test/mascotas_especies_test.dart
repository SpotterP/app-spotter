import 'dart:ui' as ui;

import 'package:app_spotter/models/progress.dart';
import 'package:app_spotter/utils/streak_pet.dart';
import 'package:app_spotter/widgets/mascot_art.dart';
import 'package:app_spotter/widgets/streak_pet.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

// Las 31 especies del catálogo (las 11 originales y las 20 del artboard):
// cada una tiene nombre, frase y familia, se dibuja en las 5 etapas sin excepción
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
    'Osi', 'Zori', 'Michi', 'Dragón', 'Panda', 'Perro', 'Gato', 'Tigre', 'Fénec', 'Lobo', 'Conejo',
    'León', 'Elefante', 'Jirafa', 'Gorila', 'Rana', 'Tortuga', 'Búho', 'Pingüino', 'Ballena', 'Delfín',
    'Pulpo', 'Abeja', 'Mariposa', 'Dinosaurio', 'Unicornio', 'Koala', 'Hipopótamo', 'Canguro', 'Erizo', 'Mapache',
  ];
  // Las frases de mascotas.md
  const phrases = {
    'osi': 'Bruto y buenazo', 'tigre': 'Siempre una más', 'leon': 'Se mira en todos los espejos', 'lobo': 'No falla un día',
    'dragon': 'Calienta echando fuego', 'mono': 'Vive en la barra', 'hipopotamo': 'Pocas palabras, muchos kilos',
    'elefante': 'No olvida una marca', 'dinosaurio': 'De la vieja escuela', 'canguro': 'Boxea y salta',
    'zori': 'Siempre tiene un plan', 'michi': 'Viene, cumple y se va', 'perro': 'Se apunta a todo', 'buho': 'Entrena de noche',
    'erizo': 'Duro por fuera', 'pulpo': 'Ocho series a la vez', 'rana': 'Hoy toca pierna', 'tortuga': 'Sin prisa, sin pausa',
    'delfin': 'Viene a pasarlo bien', 'mapache': 'Entrena a escondidas', 'ballena': 'Respira y empuja', 'gato': 'A su aire',
    'zorro': 'Lo oye todo', 'conejo': 'Puro nervio', 'panda': 'Entrena por la merienda', 'koala': 'Le cuesta arrancar',
    'pinguino': 'Haga frío o calor', 'unicornio': 'Con purpurina', 'mariposa': 'Cada semana, distinta',
    'abeja': 'Poquito cada día', 'jirafa': 'Estira antes y después',
  };

  group('catálogo de 31 especies', () {
    test('los 31 id, nombre y descripción de cada especie', () {
      expect(PetSpecies.values.map((s) => s.name).toList(), ids);
      expect(PetSpecies.values.map((s) => petSpeciesNames[s]).toList(), names);
      for (final species in PetSpecies.values) {
        expect(petSpeciesDescriptions[species], isNotNull);
        expect(petSpeciesDescriptions[species]!, isNotEmpty);
      }
    });

    test('cada una tiene su frase', () {
      expect({for (final s in PetSpecies.values) s.name: petSpeciesDescriptions[s]}, phrases);
    });

    test('tres familias de 10, 10 y 11, sin repetir ni dejar ninguna fuera', () {
      expect(petFamilyNames.values, ['Monas', 'Fuertes', 'Con carácter']);
      expect(PetFamily.values.map((f) => petFamilies[f]!.length), [10, 10, 11]);
      expect(petFamilies.values.expand((list) => list).toSet(), PetSpecies.values.toSet());
      expect(petFamily(PetSpecies.mono), PetFamily.strong);
      expect(petFamily(PetSpecies.zorro), PetFamily.cute);
      expect(petFamily(PetSpecies.zori), PetFamily.bold);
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
    test('las 31 en las 5 etapas, sus caras y sus gestos se pintan sin excepción', () {
      for (final species in PetSpecies.values) {
        for (final stage in PetStage.values) {
          final recorder = ui.PictureRecorder();
          final canvas = Canvas(recorder);
          paintMascot(canvas, species: species, stage: stage);
          for (final eyes in MascotEyes.values) {
            paintMascot(canvas, species: species, stage: stage, pose: MascotPose(eyes: eyes, mouth: MascotMouth.values[eyes.index % MascotMouth.values.length], arms: const Offset(36, 26)));
          }
          for (var mood = 1; mood <= 5; mood++) {
            paintMascotFace(canvas, species: species, stage: stage, mood: mood, side: 44);
          }
          recorder.endRecording().dispose();
        }
      }
    });

    test('la barra y el salto se quedan dentro del lienzo', () {
      for (final species in PetSpecies.values) {
        for (final stage in PetStage.values) {
          final (load, top) = mascotBarHeights(species, stage);
          expect(load, lessThanOrEqualTo(26));
          expect(top, lessThanOrEqualTo(load));
          expect(top, greaterThanOrEqualTo(-31));
          expect(mascotJump(species, stage), inInclusiveRange(5, 15));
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

  group('vida', () {
    const osi = MascotIllustration(species: PetSpecies.osi, stage: PetStage.adult);

    testWidgets('al tocarla salta y vuelve a pararse', (tester) async {
      await tester.pumpWidget(app(osi));
      await tester.pumpAndSettle();

      await tester.tap(find.byType(MascotIllustration));
      await tester.pump(const Duration(milliseconds: 300));
      expect(tester.hasRunningAnimations, isTrue);
      await tester.pumpAndSettle();
      expect(tester.hasRunningAnimations, isFalse);
      expect(tester.takeException(), isNull);
    });

    testWidgets('dormida también se para sola', (tester) async {
      await tester.pumpWidget(app(const MascotIllustration(species: PetSpecies.koala, stage: PetStage.adult, mood: MascotMood.asleep)));
      await tester.pump(const Duration(seconds: 1));
      expect(tester.hasRunningAnimations, isTrue);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });

    testWidgets('quieta no se mueve ni se puede tocar', (tester) async {
      for (final still in [
        const MascotIllustration(species: PetSpecies.osi, stage: PetStage.adult, mood: MascotMood.still),
        const MascotIllustration(species: PetSpecies.osi, stage: PetStage.adult, animate: false),
      ]) {
        await tester.pumpWidget(app(still));
        expect(tester.hasRunningAnimations, isFalse);
        expect(find.descendant(of: find.byType(MascotIllustration), matching: find.byType(GestureDetector)), findsNothing);
      }
    });

    testWidgets('la cara sola mide lo que se le pide y solo se lee si tiene etiqueta', (tester) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(app(const Center(child: MascotFace(species: PetSpecies.gato, stage: PetStage.egg, mood: 5, size: 40, semanticLabel: 'Ánimo de Marta'))));
      expect(tester.getSize(find.byType(MascotFace)), const Size(40, 40));
      expect(find.bySemanticsLabel('Ánimo de Marta'), findsOneWidget);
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
