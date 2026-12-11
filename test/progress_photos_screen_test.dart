import 'dart:convert';

import 'package:app_spotter/models/progress.dart';
import 'package:app_spotter/providers/auth_provider.dart';
import 'package:app_spotter/screens/progress_photos_screen.dart';
import 'package:app_spotter/screens/progress_screen.dart';
import 'package:app_spotter/services/http_client.dart';
import 'package:app_spotter/services/progress_photo_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

// Un PNG de 1x1 píxel, para que la imagen se pueda pintar
final _png = base64Decode(
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhWpEjwAAAABJRU5ErkJggg==');

// La pantalla "Fotos de progreso", con la API y la galería falsas
void main() {
  late List<Map<String, dynamic>> stored;
  late List<String> calls;
  late String pickedName;
  late List<String> downloads;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({'token': 't', 'refreshToken': 'r'});
    stored = [];
    calls = [];
    pickedName = 'yo.jpg';
    downloads = [];
  });

  Map<String, dynamic> photo(String id, String date) =>
      {'_id': id, 'date': date, 'contentType': 'image/jpeg', 'createdAt': '${date}T10:00:00.000Z'};

  AuthProvider fakeAuth() {
    final auth = AuthProvider(
      httpRequest: (path, {method = 'GET', body, token}) async {
        calls.add('$method $path');
        if (method == 'DELETE') {
          stored.removeWhere((p) => p['_id'] == path.split('/').last);
          return null;
        }
        return {'photos': [for (final p in stored) {...p}]};
      },
      httpUpload: (path, {method = 'PUT', required bytes, required filename, required contentType, field = 'file', token}) async {
        calls.add('$method $path');
        final now = DateTime.now();
        final today = '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
        final created = photo('nueva', today);
        stored.add(created);
        return {'photo': created};
      },
      httpDownload: (path, {token}) async {
        downloads.add(path);
        return _png;
      },
    );
    auth.token = 't';
    auth.refreshToken = 'r';
    return auth;
  }

  Future<void> open(WidgetTester tester) async {
    tester.view.physicalSize = const Size(400, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(ChangeNotifierProvider.value(
      value: fakeAuth(),
      child: MaterialApp(
        home: ProgressPhotosScreen(pick: () async => PickedProgressPhoto(bytes: _png, name: pickedName)),
      ),
    ));
    await tester.pumpAndSettle();
  }

  testWidgets('subo una foto y sale en mi lista con la fecha de hoy', (tester) async {
    await open(tester);
    expect(find.byType(Image), findsNothing);

    await tester.tap(find.text('Subir foto'));
    await tester.pumpAndSettle();

    expect(calls, contains('POST /users/me/progress-photos'));
    expect(find.byType(Image), findsOneWidget);
    expect(find.text(formatDate(DateTime.now())), findsOneWidget);
  });

  testWidgets('veo mis fotos de la más reciente a la más antigua', (tester) async {
    // La API las manda al revés para comprobar el orden
    stored = [photo('sep', '2026-09-15'), photo('dic', '2026-12-03')];
    await open(tester);

    expect(find.byType(Image), findsNWidgets(2));
    final december = tester.getTopLeft(find.text('3/12/2026')).dy;
    final september = tester.getTopLeft(find.text('15/9/2026')).dy;
    expect(december, lessThan(september));
  });

  testWidgets('sin fotos me animo a subir la primera', (tester) async {
    await open(tester);

    expect(find.textContaining('Sube la primera'), findsOneWidget);
    expect(find.byType(Image), findsNothing);
  });

  testWidgets('un archivo que no es foto no se sube y se dice por qué', (tester) async {
    pickedName = 'informe.pdf';
    await open(tester);

    await tester.tap(find.text('Subir foto'));
    await tester.pumpAndSettle();

    expect(find.text('Solo valen fotos (JPG o PNG)'), findsOneWidget);
    expect(calls.where((c) => c.startsWith('POST')), isEmpty);
    expect(find.byType(Image), findsNothing);
  });

  testWidgets('borro una foto tras confirmar', (tester) async {
    stored = [photo('a', '2026-12-03')];
    await open(tester);
    expect(find.byType(Image), findsOneWidget);

    await tester.tap(find.byTooltip('Borrar foto'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Borrar'));
    await tester.pumpAndSettle();

    expect(calls, contains('DELETE /users/me/progress-photos/a'));
    expect(find.byType(Image), findsNothing);
    expect(find.text('3/12/2026'), findsNothing);
  });

  testWidgets('si cancelo el borrado la foto se queda', (tester) async {
    stored = [photo('a', '2026-12-03')];
    await open(tester);

    await tester.tap(find.byTooltip('Borrar foto'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancelar'));
    await tester.pumpAndSettle();

    expect(calls.where((c) => c.startsWith('DELETE')), isEmpty);
    expect(find.byType(Image), findsOneWidget);
    expect(find.text('3/12/2026'), findsOneWidget);
  });

  testWidgets('las fotos se piden con la sesión y se pintan desde memoria, nunca por URL', (tester) async {
    stored = [photo('a', '2026-12-03')];
    await open(tester);

    expect(downloads, ['/users/me/progress-photos/a']);
    expect(tester.widget<Image>(find.byType(Image)).image, isA<MemoryImage>());
  });

  testWidgets('desde Progreso se entra a Fotos de progreso', (tester) async {
    tester.view.physicalSize = const Size(400, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final auth = AuthProvider(
      httpRequest: (path, {method = 'GET', body, token}) async {
        // Solo responde lo que necesita la pantalla; las tarjetas de abajo reciben un error y se apañan solas
        if (path == '/users/me/progress') return {'progress': {'totalSessions': 0, 'trainedDays': [], 'exercises': []}};
        if (path.startsWith('/users/me/sessions?')) return {'sessions': [], 'pagination': {'hasNextPage': false}};
        if (path == '/users/me/workouts') return {'workouts': []};
        if (path == '/users/me/progress-photos') return {'photos': []};
        throw ApiException('Sin datos', 500);
      },
      httpDownload: (path, {token}) async => _png,
    );
    auth.token = 't';
    auth.refreshToken = 'r';

    await tester.pumpWidget(ChangeNotifierProvider.value(value: auth, child: const MaterialApp(home: ProgressScreen())));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 300));

    await tester.ensureVisible(find.text('Medidas'));
    await tester.tap(find.text('Medidas'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Fotos de progreso'));
    await tester.pumpAndSettle();

    expect(find.byType(ProgressPhotosScreen), findsOneWidget);
  });
}
