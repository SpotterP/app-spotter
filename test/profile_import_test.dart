// Este archivo usa widgets de material.dart, que Flutter 3.50 marca como obsoleto (el mismo aviso que
// tiene el resto de la app). Se silencia aquí para que este test no sume incidencias nuevas.
// ignore_for_file: deprecated_member_use

import 'dart:convert';

import 'package:app_spotter/models/user.dart';
import 'package:app_spotter/providers/auth_provider.dart';
import 'package:app_spotter/providers/theme_provider.dart';
import 'package:app_spotter/providers/usage_provider.dart';
import 'package:app_spotter/screens/profile_screen.dart';
import 'package:app_spotter/services/http_client.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

// Importar mis datos desde el perfil: elegir el archivo, el aviso y los errores (tarjeta #123)
void main() {
  late List<Map<String, dynamic>> imports;
  // Si no es null, la API rechaza la importación con este error
  late ApiException? importFails;
  // El archivo que "elige" el usuario; null es cerrar el selector sin elegir
  late List<int>? pickedFile;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({'token': 't', 'refreshToken': 'r'});
    imports = [];
    importFails = null;
    pickedFile = utf8.encode('{"routines":[{"name":"Pierna"}],"sessions":[],"bodyWeights":[]}');
  });

  final userJson = {'_id': 'u1', 'name': 'Marta Pérez', 'email': 'marta@example.com', 'role': 'USER'};

  Future<void> open(WidgetTester tester) async {
    tester.view.physicalSize = const Size(800, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final auth = AuthProvider(
      httpRequest: (path, {method = 'GET', body, token}) async {
        if (path == '/users/me/import') {
          imports.add(body!);
          if (importFails != null) throw importFails!;

          return {'routines': 1, 'sessions': 0, 'bodyWeights': 0};
        }

        return {'user': userJson};
      },
    );
    auth.user = User.fromJson(userJson);
    auth.token = 't';
    auth.refreshToken = 'r';

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<AuthProvider>.value(value: auth),
          ChangeNotifierProvider(create: (_) => ThemeProvider()),
          ChangeNotifierProvider(create: (_) => UsageProvider()),
        ],
        child: MaterialApp(home: ProfileScreen(pickImport: () async => pickedFile)),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> tapImport(WidgetTester tester) async {
    await tester.tap(find.text('Importar mis datos'));
    await tester.pumpAndSettle();
  }

  testWidgets('Marta elige su archivo y ve lo que se ha importado', (tester) async {
    await open(tester);

    await tapImport(tester);

    expect(imports.single, {'routines': [{'name': 'Pierna'}], 'sessions': [], 'bodyWeights': []});
    expect(find.text('Importado: 1 rutina, 0 entrenamientos y 0 pesos'), findsOneWidget);
    // El botón vuelve a estar listo
    expect(find.text('Importar mis datos'), findsOneWidget);
  });

  testWidgets('si cierra el selector sin elegir, no pasa nada', (tester) async {
    pickedFile = null;
    await open(tester);

    await tapImport(tester);

    expect(imports, isEmpty);
    expect(find.byType(SnackBar), findsNothing);
  });

  testWidgets('un archivo que no es de Spotter sale con su motivo y no llega a la API', (tester) async {
    pickedFile = utf8.encode('esto no es json');
    await open(tester);

    await tapImport(tester);

    expect(imports, isEmpty);
    expect(find.text('No se han podido importar tus datos: El archivo no es un JSON de Spotter'), findsOneWidget);
  });

  testWidgets('si la API lo rechaza, sale el motivo y se puede volver a intentar', (tester) async {
    importFails = ApiException('El ejercicio "Sentadilla fantasma" no existe', 422);
    await open(tester);

    await tapImport(tester);

    expect(find.textContaining('Sentadilla fantasma'), findsOneWidget);
    expect(find.text('Importar mis datos'), findsOneWidget);

    importFails = null;
    await tester.pump(const Duration(seconds: 5));
    await tapImport(tester);

    expect(imports.length, 2);
  });
}
