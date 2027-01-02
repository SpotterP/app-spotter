import 'package:app_spotter/models/progress.dart';
import 'package:app_spotter/screens/pet_screen.dart';
import 'package:app_spotter/utils/streak_pet.dart';
import 'package:app_spotter/widgets/mascot_art.dart';
import 'package:app_spotter/widgets/streak_pet.dart';
import 'package:app_spotter/widgets/week_goal_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

// La mascota que crece con la racha semanal: la etapa según las semanas, la especie elegida, el progreso
// hacia la siguiente etapa y la fila resumen de la mascota.
void main() {
  ProgressSummary summary(int weeks, {int sessions = 2, int goal = 3}) =>
      ProgressSummary(streak: 0, weeklyStreak: weeks, weekSessions: sessions, weeklyGoal: goal, records: [], weeks: []);

  Widget app(Widget child, {bool reduceMotion = false, double textScale = 1}) => MaterialApp(
        builder: (context, c) => MediaQuery(
          data: MediaQuery.of(context).copyWith(disableAnimations: reduceMotion, textScaler: TextScaler.linear(textScale)),
          child: c!,
        ),
        home: Scaffold(body: SingleChildScrollView(child: child)),
      );

  Future<void> pump(WidgetTester tester, ProgressSummary summary, {String? userId}) async {
    await tester.pumpWidget(app(StreakPet(summary: summary, userId: userId)));
    await tester.pumpAndSettle();
  }

  MascotIllustration mascot(WidgetTester tester) => tester.widget<MascotIllustration>(find.byType(MascotIllustration));

  group('etapa según las semanas de racha', () {
    test('0 huevo, 1 cachorro, 2-3 novato, 4-7 atleta, 8 o más campeón', () {
      expect([0, 1, 2, 3, 4, 7, 8, 20].map(petStage), [
        PetStage.egg,
        PetStage.baby,
        PetStage.young,
        PetStage.young,
        PetStage.adult,
        PetStage.adult,
        PetStage.champion,
        PetStage.champion,
      ]);
      expect(PetStage.values.map((s) => petNames[s]), ['Huevo', 'Cachorro', 'Novato', 'Atleta', 'Campeón']);
    });

    test('solo hay aviso si pasa a una etapa mayor y ya se había visto la mascota', () {
      expect(petGrew(PetStage.young, PetStage.adult), isTrue);
      expect(petGrew(PetStage.young, PetStage.young), isFalse);
      expect(petGrew(PetStage.adult, PetStage.egg), isFalse);
      expect(petGrew(null, PetStage.adult), isFalse);
    });

    test('semanas que faltan y avance dentro de la etapa', () {
      expect([0, 1, 2, 3, 4, 7, 8].map(weeksToNextStage), [1, 1, 2, 1, 4, 1, null]);
      expect([0, 1, 2, 3, 4, 6, 8, 20].map(petProgress), [0, 0, 0, 0.5, 0, 0.5, 1, 1]);
    });
  });

  group('especie guardada', () {
    setUp(() => SharedPreferences.setMockInitialValues({}));

    test('por defecto es Osi, también con un valor desconocido', () async {
      expect(await loadPetSpecies('u1'), PetSpecies.osi);
      SharedPreferences.setMockInitialValues({'petSpecies.u1': 'tiburon'});
      expect(await loadPetSpecies('u1'), PetSpecies.osi);
    });

    test('se guarda por usuario', () async {
      await savePetSpecies('u1', PetSpecies.michi);

      expect(await loadPetSpecies('u1'), PetSpecies.michi);
      expect(await loadPetSpecies('u2'), PetSpecies.osi);
      expect((await SharedPreferences.getInstance()).getString('petSpecies.u1'), 'michi');
    });
  });

  // La fila resumen: lo demás de la mascota se prueba en pet_screen_test y pet_growth_test
  group('en pantalla', () {
    setUp(() => SharedPreferences.setMockInitialValues({}));

    testWidgets('con 3 semanas veo a Osi novato y mi racha', (tester) async {
      await pump(tester, summary(3));

      expect(mascot(tester).species, PetSpecies.osi);
      expect(mascot(tester).stage, PetStage.young);
      expect(find.text('Osi'), findsOneWidget);
      expect(find.text('Novato'), findsOneWidget);
      expect(find.text('Llevas 3 semanas de racha'), findsOneWidget);
    });

    testWidgets('sin racha veo el huevo', (tester) async {
      await pump(tester, summary(0, sessions: 0));

      expect(mascot(tester).stage, PetStage.egg);
      expect(find.text('Huevo'), findsOneWidget);
      expect(find.textContaining('0 semanas de racha'), findsOneWidget);
    });

    testWidgets('las 5 etapas de las 31 especies se dibujan sin desbordar, con texto a 2x', (tester) async {
      tester.view.physicalSize = const Size(320, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      for (final species in PetSpecies.values) {
        SharedPreferences.setMockInitialValues({'petSpecies.u1': species.name});
        for (final weeks in [0, 1, 2, 4, 8]) {
          await tester.pumpWidget(app(StreakPet(key: ValueKey('$species$weeks'), summary: summary(weeks), userId: 'u1'), textScale: 2));
          await tester.pumpAndSettle();

          expect(mascot(tester).species, species);
          expect(mascot(tester).stage, petStage(weeks));
          expect(tester.takeException(), isNull);
        }
      }
    });

    testWidgets('al tocarla se abre «Tu mascota» y el cambio de compañero se ve al volver', (tester) async {
      await pump(tester, summary(3), userId: 'u1');
      await tester.tap(find.byType(StreakPet));
      await tester.pumpAndSettle();
      expect(find.byType(PetScreen), findsOneWidget);

      final cell = find.byKey(const ValueKey('pet-tigre'));
      await tester.ensureVisible(cell);
      await tester.pumpAndSettle();
      await tester.tap(cell);
      await tester.pumpAndSettle();
      await tester.pageBack();
      await tester.pumpAndSettle();

      expect(mascot(tester).species, PetSpecies.tigre);
      expect(await loadPetSpecies('u1'), PetSpecies.tigre);
    });

    testWidgets('no apunta la etapa como vista: eso lo hace la pantalla de evolución', (tester) async {
      SharedPreferences.setMockInitialValues({'petStage.u1': 'young'});
      await pump(tester, summary(4), userId: 'u1');

      expect((await SharedPreferences.getInstance()).getString('petStage.u1'), 'young');
    });

    testWidgets('el lector de pantalla oye especie, etapa, racha y lo que falta', (tester) async {
      final handle = tester.ensureSemantics();
      await pump(tester, summary(3));

      expect(
        find.bySemanticsLabel(RegExp('Osi, etapa Novato. 3 semanas de racha. Te falta 1 semana para evolucionar a Atleta')),
        findsOneWidget,
      );
      handle.dispose();
    });
  });

  group('en la tarjeta de Entrenar', () {
    setUp(() => SharedPreferences.setMockInitialValues({}));

    testWidgets('sale la mascota pequeña y quieta, Osi por defecto', (tester) async {
      await tester.pumpWidget(app(WeekGoalCard(done: 2, goal: 4, onChange: () {}, weeklyStreak: 3)));
      await tester.pumpAndSettle();

      expect(mascot(tester).species, PetSpecies.osi);
      expect(mascot(tester).stage, PetStage.young);
      expect(mascot(tester).size, 72);
      expect(mascot(tester).animate, isFalse);
      expect(find.textContaining('Osi, Novato'), findsOneWidget);
    });

    testWidgets('usa la especie guardada y se entera si cambia', (tester) async {
      SharedPreferences.setMockInitialValues({'petSpecies.u1': 'zori'});
      await tester.pumpWidget(app(WeekGoalCard(done: 2, goal: 4, onChange: () {}, weeklyStreak: 3, userId: 'u1')));
      await tester.pumpAndSettle();
      expect(mascot(tester).species, PetSpecies.zori);

      await savePetSpecies('u1', PetSpecies.michi);
      await tester.pumpAndSettle();
      expect(mascot(tester).species, PetSpecies.michi);
    });
  });
}
