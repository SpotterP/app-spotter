import 'package:app_spotter/models/progress.dart';
import 'package:app_spotter/utils/streak_pet.dart';
import 'package:app_spotter/widgets/streak_pet.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

// La mascota que crece con la racha semanal: la etapa según las semanas, el aviso de que ha crecido
// (una sola vez, con la etapa vista guardada en el móvil) y lo que se lee en la pantalla.
void main() {
  ProgressSummary summary(int weeks, {int sessions = 2, int goal = 3}) =>
      ProgressSummary(streak: 0, weeklyStreak: weeks, weekSessions: sessions, weeklyGoal: goal, records: [], weeks: []);

  Future<void> pump(WidgetTester tester, ProgressSummary summary, {String? userId}) async {
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: StreakPet(summary: summary, userId: userId))));
    await tester.pumpAndSettle();
  }

  group('etapa según las semanas de racha', () {
    test('0 huevo, 1 cría, 2-3 joven, 4-7 adulta, 8 o más campeona', () {
      expect(petStage(0), PetStage.egg);
      expect(petStage(1), PetStage.baby);
      expect(petStage(2), PetStage.young);
      expect(petStage(3), PetStage.young);
      expect(petStage(4), PetStage.adult);
      expect(petStage(7), PetStage.adult);
      expect(petStage(8), PetStage.champion);
      expect(petStage(20), PetStage.champion);
    });

    test('solo hay aviso si pasa a una etapa mayor y ya se había visto la mascota', () {
      expect(petGrew(PetStage.young, PetStage.adult), isTrue);
      expect(petGrew(PetStage.young, PetStage.young), isFalse);
      expect(petGrew(PetStage.adult, PetStage.egg), isFalse);
      expect(petGrew(null, PetStage.adult), isFalse);
    });
  });

  group('en pantalla', () {
    setUp(() => SharedPreferences.setMockInitialValues({}));

    testWidgets('con 3 semanas veo la mascota joven y mi racha', (tester) async {
      await pump(tester, summary(3));

      expect(find.text('🐥'), findsOneWidget);
      expect(find.text('Joven'), findsOneWidget);
      expect(find.text('Llevas 3 semanas de racha'), findsOneWidget);
      expect(find.text('Esta semana: 2 de 3 entrenos'), findsOneWidget);
    });

    testWidgets('una semana se lee en singular', (tester) async {
      await pump(tester, summary(1));

      expect(find.text('Llevas 1 semana de racha'), findsOneWidget);
    });

    testWidgets('sin racha veo el huevo y un mensaje que me anima', (tester) async {
      await pump(tester, summary(0, sessions: 0));

      expect(find.text('🥚'), findsOneWidget);
      expect(find.textContaining('Cumple tu objetivo'), findsOneWidget);
    });

    testWidgets('si había visto la mascota joven y ahora es adulta, sale el aviso', (tester) async {
      SharedPreferences.setMockInitialValues({'petStage.u1': 'young'});
      await pump(tester, summary(4), userId: 'u1');

      expect(find.text('🐓'), findsOneWidget);
      expect(find.text('¡Tu mascota ha crecido! Ahora es adulta'), findsOneWidget);
    });

    testWidgets('el aviso sale una sola vez', (tester) async {
      SharedPreferences.setMockInitialValues({'petStage.u1': 'young'});
      await pump(tester, summary(4), userId: 'u1');
      expect(find.textContaining('ha crecido'), findsOneWidget);

      // Al volver a abrir la pantalla ya se guardó que vio la adulta
      await tester.pumpWidget(const SizedBox());
      await pump(tester, summary(4), userId: 'u1');
      expect(find.textContaining('ha crecido'), findsNothing);
    });

    testWidgets('la primera vez que ve la mascota no hay aviso', (tester) async {
      await pump(tester, summary(4), userId: 'u1');

      expect(find.textContaining('ha crecido'), findsNothing);
    });

    testWidgets('si pierde la racha vuelve a ser un huevo sin aviso', (tester) async {
      SharedPreferences.setMockInitialValues({'petStage.u1': 'adult'});
      await pump(tester, summary(0, sessions: 0), userId: 'u1');

      expect(find.text('🥚'), findsOneWidget);
      expect(find.text('Llevas 0 semanas de racha'), findsNothing);
      expect(find.textContaining('ha crecido'), findsNothing);
    });

    testWidgets('si crece con la pantalla abierta, sale el aviso', (tester) async {
      await pump(tester, summary(3), userId: 'u1');
      expect(find.textContaining('ha crecido'), findsNothing);

      await pump(tester, summary(4), userId: 'u1');
      expect(find.text('¡Tu mascota ha crecido! Ahora es adulta'), findsOneWidget);
    });
  });
}
