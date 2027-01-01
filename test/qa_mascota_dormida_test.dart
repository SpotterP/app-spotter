// ignore_for_file: deprecated_member_use

import 'package:app_spotter/models/user.dart';
import 'package:app_spotter/providers/auth_provider.dart';
import 'package:app_spotter/theme/app_theme.dart';
import 'package:app_spotter/utils/streak_pet.dart';
import 'package:app_spotter/widgets/home/home_states.dart';
import 'package:app_spotter/widgets/mascot_art.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

// app-spotter#348 (S2): con «Hoy descansas» visible en Entrenar (la mascota durmiendo de
// home_states.dart), cambiar de compañero en Perfil y volver a Entrenar sin reiniciar la app
// debe enseñar la mascota dormida nueva, no la de antes.
void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  AuthProvider authWithUser() {
    final auth = AuthProvider(
        httpRequest: (path, {method = 'GET', body, token}) async =>
            throw StateError('Este test no usa la API: $method $path'));
    auth.user = User(id: 'u1', name: 'Marta', email: 'marta@example.com', role: 'USER');
    return auth;
  }

  MascotIllustration sleepingPet(WidgetTester tester) =>
      tester.widget<MascotIllustration>(find.byType(MascotIllustration));

  testWidgets('tras cambiar de mascota en Perfil, la dormida de Entrenar es la nueva', (tester) async {
    SharedPreferences.setMockInitialValues({'petSpecies.u1': 'osi'});
    final auth = authWithUser();
    addTearDown(auth.dispose);

    await tester.pumpWidget(ChangeNotifierProvider<AuthProvider>.value(
      value: auth,
      child: MaterialApp(theme: AppTheme.dark(), home: const RestingPet(weeklyStreak: 3)),
    ));
    await tester.pumpAndSettle();

    expect(sleepingPet(tester).species, PetSpecies.osi);
    expect(sleepingPet(tester).mood, MascotMood.asleep);

    // Cambio de compañero como lo hace Perfil (profile/pet_card.dart usa savePetSpecies)
    await savePetSpecies('u1', PetSpecies.mono);
    await tester.pumpAndSettle();

    expect(sleepingPet(tester).species, PetSpecies.mono,
        reason: 'la mascota dormida debería ser la que se acaba de elegir');
    expect(sleepingPet(tester).mood, MascotMood.asleep);
  });
}