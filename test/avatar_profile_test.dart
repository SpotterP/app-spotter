import 'package:app_spotter/models/user.dart';
import 'package:app_spotter/providers/auth_provider.dart';
import 'package:app_spotter/providers/theme_provider.dart';
import 'package:app_spotter/providers/usage_provider.dart';
import 'package:app_spotter/screens/profile_screen.dart';
import 'package:app_spotter/services/avatar_picker.dart';
import 'package:app_spotter/services/http_client.dart';
import 'package:app_spotter/utils/avatar_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

// La foto de perfil en la pantalla Perfil: elegirla, cambiarla y quitarla (los escenarios de la tarjeta #105)
void main() {
  group('comprobaciones de la foto', () {
    test('el tipo sale de la extensión, con mayúsculas o minúsculas', () {
      expect(avatarMimeType('foto.jpg'), 'image/jpeg');
      expect(avatarMimeType('FOTO.JPEG'), 'image/jpeg');
      expect(avatarMimeType('a.png'), 'image/png');
      expect(avatarMimeType('a.webp'), 'image/webp');
      expect(avatarMimeType('animada.gif'), isNull);
      expect(avatarMimeType('cv.pdf'), isNull);
      expect(avatarMimeType('sin_extension'), isNull);
    });

    test('vale una imagen de hasta 2 MB; un PDF, un GIF o una imagen más grande no', () {
      expect(avatarError('foto.jpg', 1024), isNull);
      expect(avatarError('foto.jpg', maxAvatarBytes), isNull);
      expect(avatarError('foto.jpg', maxAvatarBytes + 1), 'La foto no puede pasar de 2 MB');
      expect(avatarError('cv.pdf', 1024), 'Elige una imagen JPG, PNG o WebP');
      expect(avatarError('animada.gif', 1024), 'Elige una imagen JPG, PNG o WebP');
    });
  });

  group('pantalla Perfil', () {
    const photo = 'http://localhost:9000/exercise-media/avatar-u1-1.jpg';

    late List<String> called;
    // Lo que tiene el servidor ahora: la dirección de la foto
    late String? serverAvatar;
    // Si no es null, el servidor rechaza la subida con este mensaje
    late String? rejectWith;

    setUp(() {
      SharedPreferences.setMockInitialValues({});
      FlutterSecureStorage.setMockInitialValues({'token': 't', 'refreshToken': 'r'});
      called = [];
      serverAvatar = null;
      rejectWith = null;
    });

    Map<String, dynamic> userJson() => {'_id': 'u1', 'name': 'Marta Pérez', 'email': 'marta@example.com', 'role': 'USER', 'avatarUrl': serverAvatar};

    Future<void> open(WidgetTester tester, {String? avatarUrl, AvatarPicker? picker}) async {
      serverAvatar = avatarUrl;

      final auth = AuthProvider(
        httpRequest: (path, {method = 'GET', body, token}) async {
          called.add('$method $path');
          if (method == 'DELETE') serverAvatar = null;
          return {'user': userJson()};
        },
        httpUpload: (path, {method = 'PUT', required bytes, required filename, required contentType, field = 'file', token}) async {
          called.add('$method $path $filename $contentType');
          if (rejectWith != null) throw ApiException(rejectWith!, 422);
          serverAvatar = 'http://localhost:9000/exercise-media/avatar-u1-2.png';
          return {'user': userJson()};
        },
      );
      auth.user = User.fromJson(userJson());
      auth.token = 't';
      auth.refreshToken = 'r';

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<AuthProvider>.value(value: auth),
            ChangeNotifierProvider(create: (_) => ThemeProvider()),
            ChangeNotifierProvider(create: (_) => UsageProvider()),
          ],
          child: MaterialApp(home: ProfileScreen(pickAvatar: picker)),
        ),
      );
      await tester.pumpAndSettle();
    }

    // La foto que se está viendo (el Image con esa dirección)
    Finder photoWidget() => find.byWidgetPredicate((w) => w is Image && w.image is NetworkImage);

    Future<void> openOptions(WidgetTester tester) async {
      await tester.tap(find.byTooltip('Cambiar foto'));
      await tester.pumpAndSettle();
    }

    testWidgets('sin foto se ven las iniciales y solo se puede elegir una', (tester) async {
      await open(tester);

      expect(find.text('MP'), findsOneWidget);
      expect(photoWidget(), findsNothing);

      await openOptions(tester);

      expect(find.text('Elegir de la galería'), findsOneWidget);
      expect(find.text('Quitar foto'), findsNothing);
    });

    testWidgets('Marta elige un PNG de su galería: se sube y su foto es la nueva', (tester) async {
      await open(tester, picker: () async => PickedAvatar(bytes: List.filled(1024, 1), name: 'otra.png'));

      await openOptions(tester);
      await tester.tap(find.text('Elegir de la galería'));
      await tester.pumpAndSettle();

      expect(called, contains('PUT /users/me/avatar otra.png image/png'));
      expect(find.text('Foto actualizada'), findsOneWidget);
      expect(photoWidget(), findsOneWidget);
      expect((tester.widget<Image>(photoWidget()).image as NetworkImage).url, 'http://localhost:9000/exercise-media/avatar-u1-2.png');
    });

    testWidgets('si cierra la galería sin elegir, no pasa nada', (tester) async {
      await open(tester, picker: () async => null);

      await openOptions(tester);
      await tester.tap(find.text('Elegir de la galería'));
      await tester.pumpAndSettle();

      expect(called.where((c) => c.startsWith('PUT')), isEmpty);
      expect(photoWidget(), findsNothing);
    });

    testWidgets('un archivo que no es imagen sale con un aviso y no se sube', (tester) async {
      await open(tester, picker: () async => PickedAvatar(bytes: [1, 2, 3], name: 'cv.pdf'));

      await openOptions(tester);
      await tester.tap(find.text('Elegir de la galería'));
      await tester.pumpAndSettle();

      expect(find.text('Elige una imagen JPG, PNG o WebP'), findsOneWidget);
      expect(called.where((c) => c.startsWith('PUT')), isEmpty);
    });

    testWidgets('una foto de más de 2 MB sale con un aviso y no se sube', (tester) async {
      await open(tester, picker: () async => PickedAvatar(bytes: List.filled(maxAvatarBytes + 1, 1), name: 'grande.jpg'));

      await openOptions(tester);
      await tester.tap(find.text('Elegir de la galería'));
      await tester.pumpAndSettle();

      expect(find.text('La foto no puede pasar de 2 MB'), findsOneWidget);
      expect(called.where((c) => c.startsWith('PUT')), isEmpty);
    });

    testWidgets('si el servidor la rechaza, sale su mensaje y la foto de antes se queda', (tester) async {
      await open(tester, avatarUrl: photo, picker: () async => PickedAvatar(bytes: [1, 2, 3], name: 'foto.jpg'));
      rejectWith = 'La imagen no puede pasar de 2 MB';

      await openOptions(tester);
      await tester.tap(find.text('Elegir de la galería'));
      await tester.pumpAndSettle();

      expect(find.text('La imagen no puede pasar de 2 MB'), findsOneWidget);
      expect((tester.widget<Image>(photoWidget()).image as NetworkImage).url, photo);
    });

    testWidgets('con foto se ve la foto y se ofrece Quitar foto', (tester) async {
      await open(tester, avatarUrl: photo);

      expect(photoWidget(), findsOneWidget);

      await openOptions(tester);

      expect(find.text('Quitar foto'), findsOneWidget);
    });

    testWidgets('Quitar foto la borra y vuelven las iniciales', (tester) async {
      await open(tester, avatarUrl: photo);

      await openOptions(tester);
      await tester.tap(find.text('Quitar foto'));
      await tester.pumpAndSettle();

      expect(called, contains('DELETE /users/me/avatar'));
      expect(photoWidget(), findsNothing);
      expect(find.text('MP'), findsOneWidget);
      expect(find.text('Foto quitada'), findsOneWidget);
    });
  });
}
