import 'package:app_spotter/models/user.dart';
import 'package:app_spotter/providers/auth_provider.dart';
import 'package:app_spotter/providers/theme_provider.dart';
import 'package:app_spotter/screens/pet_screen.dart';
import 'package:app_spotter/screens/training_screen.dart';
import 'package:app_spotter/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

// La mascota en Entrenar: la celebración al crecer y la fila de "Tu semana" que la abre
void main() {
  setUp(() => SharedPreferences.setMockInitialValues({'petStage.u1': 'egg'}));

  Future<void> open(WidgetTester tester, {required bool visible}) async {
    final auth = AuthProvider(httpRequest: (path, {method = 'GET', body, token}) async {
      if (path == '/users/me/progress/summary') {
        return {'summary': {'streak': 0, 'weeklyStreak': 1, 'records': <dynamic>[], 'weeks': <dynamic>[]}};
      }
      return {'workouts': <dynamic>[], 'sessions': <dynamic>[], 'days': <dynamic>[]};
    });
    auth.user = User(id: 'u1', name: 'Marta', email: 'marta@example.com', role: 'USER');
    auth.token = 't';
    auth.refreshToken = 'r';

    await tester.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider<AuthProvider>.value(value: auth),
        ChangeNotifierProvider(create: (_) => ThemeProvider()),
      ],
      child: MaterialApp(theme: AppTheme.dark(), home: Scaffold(body: TrainingScreen(visible: visible))),
    ));
    await tester.pumpAndSettle();
  }

  testWidgets('con otra pestaña delante no celebra; al volver a Entrenar, sí', (tester) async {
    await open(tester, visible: false);
    expect(find.text('Seguir'), findsNothing);

    await open(tester, visible: true);
    expect(find.textContaining('HA NACIDO'), findsOneWidget);
  });

  testWidgets('al llegar el resumen con Entrenar delante, celebra', (tester) async {
    await open(tester, visible: true);

    expect(find.textContaining('HA NACIDO'), findsOneWidget);
  });

  testWidgets('tocar la mascota de Tu semana abre su pantalla', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await open(tester, visible: true);

    await tester.ensureVisible(find.textContaining('Te faltan'));
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('Te faltan'));
    await tester.pumpAndSettle();

    expect(find.byType(PetScreen), findsOneWidget);
  });
}
