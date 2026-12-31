import 'package:app_spotter/main.dart';
import 'package:app_spotter/models/user.dart';
import 'package:app_spotter/providers/auth_provider.dart';
import 'package:app_spotter/providers/theme_provider.dart';
import 'package:app_spotter/providers/usage_provider.dart';
import 'package:app_spotter/screens/profile_screen.dart';
import 'package:app_spotter/widgets/usage_question.dart';
import 'package:app_spotter/widgets/kit/kit.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

// La pregunta de si se comparten los datos de uso y su interruptor en Perfil
void main() {
  const title = '¿Nos ayudas a mejorar Spotter?';

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
  });

  Future<bool?> saved() async => (await SharedPreferences.getInstance()).getBool('shareUsage');

  // Abre la pantalla principal (aquí, un texto) como si se acabara de abrir la app
  Future<UsageProvider> openApp(WidgetTester tester) async {
    final usage = UsageProvider();
    await tester.pumpWidget(
      ChangeNotifierProvider<UsageProvider>.value(
        value: usage,
        // Con una clave nueva cada vez, la app se abre desde cero
        child: MaterialApp(key: UniqueKey(), home: const UsageQuestion(child: Scaffold(body: Text('Entrenar')))),
      ),
    );
    await usage.loadChoice();
    await tester.pumpAndSettle();
    return usage;
  }

  Future<UsageProvider> openProfile(WidgetTester tester) async {
    tester.view.physicalSize = const Size(800, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final user = {'_id': 'u1', 'name': 'Marta', 'email': 'marta@example.com', 'role': 'USER'};
    final auth = AuthProvider(httpRequest: (path, {method = 'GET', body, token}) async => {'user': user});
    addTearDown(auth.dispose);
    auth.user = User.fromJson(user);
    final usage = UsageProvider();
    await usage.loadChoice();

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<AuthProvider>.value(value: auth),
          ChangeNotifierProvider(create: (_) => ThemeProvider()),
          ChangeNotifierProvider<UsageProvider>.value(value: usage),
        ],
        child: const MaterialApp(home: ProfileScreen()),
      ),
    );
    await tester.pumpAndSettle();
    return usage;
  }

  Finder shareSwitch() => find.descendant(of: find.widgetWithText(KitRow, 'Compartir datos de uso'), matching: find.byType(Switch));

  testWidgets('la primera vez pregunta, con dos botones igual de visibles', (tester) async {
    final usage = await openApp(tester);

    expect(find.text(title.toUpperCase()), findsOneWidget);
    final yes = find.widgetWithText(MetalButton, 'Sí, compartir');
    final no = find.widgetWithText(MetalButton, 'No, gracias');
    expect(tester.getSize(yes), tester.getSize(no));
    expect(usage.canShare, isFalse);
  });

  testWidgets('si digo que no, no se comparte nada y no vuelve a preguntar', (tester) async {
    final usage = await openApp(tester);

    await tester.tap(find.text('No, gracias'));
    await tester.pumpAndSettle();

    expect(find.text(title.toUpperCase()), findsNothing);
    expect(find.text('Entrenar'), findsOneWidget);
    expect(usage.canShare, isFalse);
    expect(await saved(), isFalse);

    // Al abrir la app otra vez
    await openApp(tester);
    expect(find.text(title.toUpperCase()), findsNothing);
  });

  testWidgets('si digo que sí, se recuerda al volver a abrir la app', (tester) async {
    await openApp(tester);

    await tester.tap(find.text('Sí, compartir'));
    await tester.pumpAndSettle();

    final reopened = await openApp(tester);
    expect(find.text(title.toUpperCase()), findsNothing);
    expect(reopened.canShare, isTrue);
  });

  testWidgets('si cierro la pregunta sin contestar no se comparte, y pregunta la próxima vez', (tester) async {
    final usage = await openApp(tester);

    await tester.tapAt(const Offset(5, 5));
    await tester.pumpAndSettle();

    expect(find.text(title.toUpperCase()), findsNothing);
    expect(usage.canShare, isFalse);
    expect(await saved(), isNull);

    await openApp(tester);
    expect(find.text(title.toUpperCase()), findsOneWidget);
  });

  testWidgets('sin sesión no se pregunta', (tester) async {
    await tester.pumpWidget(const MyApp());
    await tester.pumpAndSettle();

    expect(find.text(title.toUpperCase()), findsNothing);
  });

  testWidgets('en Perfil sale desactivado si todavía no he contestado', (tester) async {
    await openProfile(tester);

    expect(tester.widget<Switch>(shareSwitch()).value, isFalse);
  });

  testWidgets('en Perfil puedo cambiar de idea y se guarda', (tester) async {
    SharedPreferences.setMockInitialValues({'shareUsage': true});
    final usage = await openProfile(tester);
    expect(tester.widget<Switch>(shareSwitch()).value, isTrue);

    await tester.tap(shareSwitch());
    await tester.pumpAndSettle();

    expect(tester.widget<Switch>(shareSwitch()).value, isFalse);
    expect(usage.canShare, isFalse);
    expect(await saved(), isFalse);
  });
}
