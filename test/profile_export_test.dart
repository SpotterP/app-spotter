// Este archivo usa widgets de material.dart, que Flutter 3.50 marca como obsoleto (el mismo aviso que
// tiene el resto de la app). Se silencia aquí para que este test no sume incidencias nuevas.
// ignore_for_file: deprecated_member_use

import 'dart:convert';

import 'package:app_spotter/models/user.dart';
import 'package:app_spotter/providers/auth_provider.dart';
import 'package:app_spotter/providers/theme_provider.dart';
import 'package:app_spotter/providers/usage_provider.dart';
import 'package:app_spotter/screens/profile_screen.dart';
import 'package:app_spotter/services/export_service.dart';
import 'package:app_spotter/services/http_client.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

// Descargar mis datos desde el perfil: elegir el formato, compartir el archivo y los errores (tarjeta #64)
void main() {
  late List<String> downloads;
  late List<ExportFile> shared;
  // Si no es null, la descarga falla con este error
  late ApiException? downloadFails;
  // Si es true, el menú de compartir del móvil falla
  late bool shareFails;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues(
        {'token': 't', 'refreshToken': 'r'});
    downloads = [];
    shared = [];
    downloadFails = null;
    shareFails = false;
  });

  final userJson = {
    '_id': 'u1',
    'name': 'Marta Pérez',
    'email': 'marta@example.com',
    'role': 'USER'
  };

  Future<void> open(WidgetTester tester) async {
    tester.view.physicalSize = const Size(800, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final auth = AuthProvider(
      httpRequest: (path, {method = 'GET', body, token}) async =>
          {'user': userJson},
      httpDownload: (path, {token}) async {
        downloads.add(path);
        if (downloadFails != null) throw downloadFails!;
        return utf8.encode(path.endsWith('csv')
            ? 'fecha,ejercicio,repeticiones,peso\n'
            : '{"profile":{}}');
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
        child: MaterialApp(
          home: ProfileScreen(shareFile: (file) async {
            if (shareFails) throw Exception('sin menú de compartir');
            shared.add(file);
          }),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> choose(WidgetTester tester, String format) async {
    await tester.tap(find.text('Descargar mis datos'));
    await tester.pumpAndSettle();
    await tester.tap(find.text(format));
    await tester.pumpAndSettle();
  }

  testWidgets(
      'Marta elige JSON: se descarga todo y se comparte como spotter-mis-datos.json',
      (tester) async {
    await open(tester);

    await choose(tester, 'JSON');

    expect(downloads, ['/users/me/export?format=json']);
    expect(shared.single.filename, 'spotter-mis-datos.json');
    expect(shared.single.mimeType, 'application/json');
    expect(utf8.decode(shared.single.bytes), '{"profile":{}}');
  });

  testWidgets(
      'Marta elige CSV: se descargan los entrenamientos como spotter-mis-datos.csv',
      (tester) async {
    await open(tester);

    await choose(tester, 'CSV');

    expect(downloads, ['/users/me/export?format=csv']);
    expect(shared.single.filename, 'spotter-mis-datos.csv');
    expect(shared.single.mimeType, 'text/csv');
  });

  testWidgets('si cierra el selector sin elegir, no se descarga nada',
      (tester) async {
    await open(tester);

    await tester.tap(find.text('Descargar mis datos'));
    await tester.pumpAndSettle();
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();

    expect(downloads, isEmpty);
    expect(shared, isEmpty);
  });

  testWidgets('sin conexión sale un mensaje y puede volver a intentarlo',
      (tester) async {
    downloadFails = ApiException('No se puede conectar con la API', 0);
    await open(tester);

    await choose(tester, 'JSON');

    expect(
        find.textContaining(
            'No se han podido descargar tus datos: No se puede conectar'),
        findsOneWidget);
    expect(shared, isEmpty);
    // El botón sigue ahí y vuelve a funcionar cuando hay red
    downloadFails = null;
    await tester.pump(const Duration(seconds: 5));
    await choose(tester, 'JSON');

    expect(downloads.length, 2);
    expect(shared.length, 1);
  });

  testWidgets('si el móvil no puede abrir el menú de compartir, lo dice',
      (tester) async {
    shareFails = true;
    await open(tester);

    await choose(tester, 'JSON');

    expect(find.textContaining('no se ha podido compartir el archivo'),
        findsOneWidget);
  });
}
