// Mismo aviso de obsoleto de material.dart que el resto de la app
// ignore_for_file: deprecated_member_use

import 'package:app_spotter/models/user.dart';
import 'package:app_spotter/providers/auth_provider.dart';
import 'package:app_spotter/providers/theme_provider.dart';
import 'package:app_spotter/providers/usage_provider.dart';
import 'package:app_spotter/screens/profile_screen.dart';
import 'package:app_spotter/services/http_client.dart';
import 'package:app_spotter/widgets/recent_sessions_card.dart';
import 'package:app_spotter/widgets/weekly_bars_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

// Perfil ordenado: grupos con cabecera, sin historial ni gráficas repetidas, y legible con letra grande
void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({'token': 't', 'refreshToken': 'r'});
  });

  Future<void> open(WidgetTester tester, {Size size = const Size(390, 3600), double textScale = 1}) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = textScale;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

    final userJson = {
      '_id': 'u1',
      'name': 'Marta Ruiz',
      'email': 'marta@example.com',
      'username': 'marta.entrena',
      'role': 'USER',
    };
    final auth = AuthProvider(httpRequest: (path, {method = 'GET', body, token}) async {
      if (path == '/users/me') return {'user': userJson};
      if (path.startsWith('/users/me/sessions')) {
        return {'sessions': [], 'pagination': {'hasNextPage': false}};
      }
      throw ApiException('Sin datos', 500);
    });
    auth.user = User.fromJson(userJson);
    auth.token = 't';
    auth.refreshToken = 'r';

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<AuthProvider>.value(value: auth),
          ChangeNotifierProvider<ThemeProvider>.value(value: ThemeProvider()),
          ChangeNotifierProvider(create: (_) => UsageProvider()),
        ],
        child: const MaterialApp(home: ProfileScreen()),
      ),
    );
    await tester.pumpAndSettle();
  }

  const headers = ['Amigos', 'Tus objetivos', 'Aspecto', 'Conexiones', 'Tu cuenta'];

  testWidgets('cada grupo tiene una cabecera accesible y van en orden', (tester) async {
    final handle = tester.ensureSemantics();
    await open(tester);

    var previous = 0.0;
    for (final title in headers) {
      expect(tester.getSemantics(find.text(title)), isSemantics(isHeader: true), reason: title);
      final top = tester.getTopLeft(find.text(title)).dy;
      expect(top, greaterThan(previous), reason: title);
      previous = top;
    }
    handle.dispose();
  });

  testWidgets('Cerrar sesión está en Tu cuenta y borrar la cuenta es lo último', (tester) async {
    await open(tester);

    final logout = tester.getTopLeft(find.text('Cerrar sesión')).dy;
    expect(logout, greaterThan(tester.getTopLeft(find.text('Tu cuenta')).dy));
    expect(tester.getTopLeft(find.text('Borrar la cuenta')).dy, greaterThan(logout));
  });

  testWidgets('no repite lo que está en otro sitio: ni cifras, ni historial, ni suplementos', (tester) async {
    await open(tester);

    expect(find.byType(WeeklyBarsCard), findsNothing);
    expect(find.byType(RecentSessionsCard), findsNothing);
    expect(find.text('Mis entrenos'), findsNothing);
    expect(find.text('Suplementos'), findsNothing);
  });

  testWidgets('el botón de la foto mide al menos 48x48', (tester) async {
    await open(tester);

    final size = tester.getSize(find.byTooltip('Cambiar foto'));
    expect(size.width, greaterThanOrEqualTo(48));
    expect(size.height, greaterThanOrEqualTo(48));
  });

  testWidgets('con letra a 1,5x no se desborda nada', (tester) async {
    await open(tester, size: const Size(360, 6000), textScale: 1.5);

    expect(tester.takeException(), isNull);
    expect(find.text('Borrar la cuenta'), findsOneWidget);
  });

  testWidgets('a 320 de ancho y letra a 1,3x no se desborda nada', (tester) async {
    await open(tester, size: const Size(320, 6000), textScale: 1.3);

    expect(tester.takeException(), isNull);
  });
}
