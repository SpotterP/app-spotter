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
      // Respuesta realista a una renovación de tokens: si faltara, la sesión no
      // sobreviviría a un 401 y Entrenar se quedaría sin cuenta
      if (path == '/auth/refresh') {
        return {'token': 'renovado'};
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
    // Cuenta nueva sin rutinas: el mock responde realista a las rutas que consulta Entrenar.
    // La sesión debe sobrevivir: si el mock contestara basura (p. ej. a /auth/refresh), el
    // 401 de la sesión cerrada (#347) desmontaría la pestaña y la fila no llegaría a verse
    SharedPreferences.setMockInitialValues({});
    await open(tester, visible: true);

    // Con el ánimo arriba (cuenta nueva), «Tu semana» queda debajo del viewport del ListView:
    // se baja hasta el final para construirla y tocar su mascota
    final scrollable = find.descendant(of: find.byType(ListView), matching: find.byType(Scrollable)).first;
    await tester.drag(scrollable, const Offset(0, -600));
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.textContaining('Te faltan'));
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('Te faltan'));
    await tester.pumpAndSettle();

    expect(find.byType(PetScreen), findsOneWidget);
  });
}
