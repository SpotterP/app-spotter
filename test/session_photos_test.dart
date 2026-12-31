// El mismo aviso de material.dart que tiene el resto de la app
// ignore_for_file: deprecated_member_use

import 'dart:convert';

import 'package:app_spotter/providers/auth_provider.dart';
import 'package:app_spotter/services/http_client.dart';
import 'package:app_spotter/services/session_photo_picker.dart';
import 'package:app_spotter/widgets/session_photos.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

// Un PNG de 1x1 píxel, para que la imagen se pueda pintar
final _png = base64Decode(
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhWpEjwAAAABJRU5ErkJggg==');

// Las fotos del detalle de un entrenamiento
void main() {
  late List<Map<String, dynamic>> stored;
  late List<String> calls;
  late String picked;
  // El fallo al abrir la cámara, si lo hay
  PlatformException? pickError;
  late bool offline;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({'token': 't', 'refreshToken': 'r'});
    stored = [];
    calls = [];
    picked = 'gimnasio.jpg';
    pickError = null;
    offline = false;
  });

  Map<String, dynamic> photo(String id, [String visibility = 'ONLY_ME']) =>
      {'_id': id, 'visibility': visibility};

  Future<void> open(WidgetTester tester) async {
    tester.view.physicalSize = const Size(400, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final auth = AuthProvider(
      httpRequest: (path, {method = 'GET', body, token}) async {
        calls.add('$method $path${body == null ? '' : ' ${body['visibility']}'}');
        final id = path.split('/').last;
        if (method == 'PATCH') {
          stored.firstWhere((p) => p['_id'] == id)['visibility'] = body!['visibility'];
          return {'photo': {}};
        }
        if (method == 'DELETE') {
          stored.removeWhere((p) => p['_id'] == id);
          return null;
        }
        return {
          'session': {'photos': [for (final p in stored) {...p}]}
        };
      },
      httpUpload: (path, {method = 'PUT', required bytes, required filename, required contentType, field = 'file', token}) async {
        if (offline) throw ApiException('No hay conexión con el servidor', 0);
        calls.add('$method $path $contentType');
        stored.add(photo('nueva'));
        return {'photo': photo('nueva')};
      },
      httpDownload: (path, {token}) async => _png,
    );
    auth.token = 't';
    auth.refreshToken = 'r';

    await tester.pumpWidget(ChangeNotifierProvider.value(
      value: auth,
      child: MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: SessionPhotos(
                sessionId: 's1',
                pick: ({required camera}) async {
                  if (pickError != null) throw pickError!;
                  return PickedPhoto(bytes: _png, name: picked);
                }),
          ),
        ),
      ),
    ));
    await tester.pumpAndSettle();
  }

  Future<void> add(WidgetTester tester, {bool friends = false}) async {
    await tester.tap(find.text('Añadir foto'));
    await tester.pumpAndSettle();
    if (friends) {
      await tester.tap(find.text('Que la vean mis amigas'));
      await tester.pumpAndSettle();
    }
    await tester.tap(find.text('Elegir de la galería'));
    await tester.pumpAndSettle();
  }

  Future<void> menu(WidgetTester tester, String option) async {
    await tester.tap(find.byTooltip('Opciones de la foto'));
    await tester.pumpAndSettle();
    await tester.tap(find.text(option));
    await tester.pumpAndSettle();
  }

  testWidgets('añade una foto que por defecto solo veo yo', (tester) async {
    await open(tester);
    await add(tester);

    expect(calls, contains('POST /users/me/sessions/s1/photos image/jpeg'));
    expect(calls.where((c) => c.startsWith('PATCH')), isEmpty);
    expect(find.text('Solo yo'), findsOneWidget);
    expect(find.byType(Image), findsOneWidget);
  });

  testWidgets('la comparte con las amigas al añadirla', (tester) async {
    await open(tester);
    await add(tester, friends: true);

    expect(calls, contains('PATCH /users/me/sessions/s1/photos/nueva FRIENDS'));
    expect(find.text('Mis amigas'), findsOneWidget);
  });

  testWidgets('cambia quién la ve y la borra confirmando', (tester) async {
    stored = [photo('p1')];
    await open(tester);

    await menu(tester, 'Que la vean mis amigas');
    expect(find.text('Mis amigas'), findsOneWidget);

    await menu(tester, 'Borrar foto');
    await tester.tap(find.text('Borrar'));
    await tester.pumpAndSettle();

    expect(calls, contains('DELETE /users/me/sessions/s1/photos/p1'));
    expect(find.byType(Image), findsNothing);
  });

  testWidgets('sin permiso de cámara explica cómo darlo', (tester) async {
    pickError = PlatformException(code: 'camera_access_denied');
    await open(tester);
    await add(tester);

    expect(find.textContaining('no tiene permiso para usar la cámara'), findsOneWidget);
    expect(calls.where((c) => c.startsWith('POST')), isEmpty);
  });

  testWidgets('un PDF no se sube', (tester) async {
    picked = 'apuntes.pdf';
    await open(tester);
    await add(tester);

    expect(find.text('Solo valen fotos JPG o PNG'), findsOneWidget);
    expect(calls.where((c) => c.startsWith('POST')), isEmpty);
  });

  testWidgets('con 5 fotos avisa del máximo', (tester) async {
    stored = [for (var i = 0; i < 5; i++) photo('p$i')];
    await open(tester);

    await tester.tap(find.text('Añadir foto'));
    await tester.pumpAndSettle();

    expect(find.text('El máximo son 5 fotos por entrenamiento'), findsOneWidget);
    expect(find.text('Elegir de la galería'), findsNothing);
  });

  testWidgets('sin conexión enseña el error', (tester) async {
    offline = true;
    await open(tester);
    await add(tester);

    expect(find.text('No hay conexión con el servidor'), findsOneWidget);
  });
}
