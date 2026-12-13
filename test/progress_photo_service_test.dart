import 'package:app_spotter/models/progress_photo.dart';
import 'package:app_spotter/providers/auth_provider.dart';
import 'package:app_spotter/services/http_client.dart';
import 'package:app_spotter/services/progress_photo_service.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

// El servicio de las fotos de progreso, con la API falsa
void main() {
  late List<String> calls;
  late Map<String, dynamic>? uploadArgs;
  late AuthProvider auth;

  Map<String, dynamic> json(String id, String date) =>
      {'_id': id, 'date': date, 'contentType': 'image/png', 'createdAt': date};

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({'token': 't', 'refreshToken': 'r'});
    calls = [];
    uploadArgs = null;

    auth = AuthProvider(
      httpRequest: (path, {method = 'GET', body, token}) async {
        calls.add('$method $path');
        if (method == 'DELETE') return null;
        // La lista llega desordenada para comprobar que sale la más reciente primero
        return {
          'photos': [
            json('vieja', '2026-01-01T10:00:00.000Z'),
            json('nueva', '2026-03-01T10:00:00.000Z'),
            json('media', '2026-02-01T10:00:00.000Z'),
          ]
        };
      },
      httpUpload: (path, {method = 'PUT', required bytes, required filename, required contentType, field = 'file', token}) async {
        calls.add('$method $path');
        uploadArgs = {'bytes': bytes, 'filename': filename, 'contentType': contentType, 'token': token};
        return {'photo': json('creada', '2026-04-01T10:00:00.000Z')};
      },
      httpDownload: (path, {token}) async {
        calls.add('GET $path token=$token');
        return [1, 2, 3];
      },
    );
    auth.token = 't';
    auth.refreshToken = 'r';
  });

  test('lee una foto de la API', () {
    final photo = ProgressPhoto.fromJson(json('a', '2026-03-01T10:00:00.000Z'));

    expect(photo.id, 'a');
    expect(photo.contentType, 'image/png');
    expect(photo.date, DateTime.parse('2026-03-01T10:00:00.000Z'));
    expect(photo.createdAt, DateTime.parse('2026-03-01T10:00:00.000Z'));
  });

  test('la lista sale con la más reciente primero', () async {
    final photos = await ProgressPhotoService.list(auth);

    expect(calls, ['GET /users/me/progress-photos']);
    expect(photos.map((p) => p.id), ['nueva', 'media', 'vieja']);
  });

  test('sube la foto como multipart con el tipo de la imagen', () async {
    final photo = await ProgressPhotoService.add(auth, bytes: [9, 9], filename: 'Yo.JPG');

    expect(calls, ['POST /users/me/progress-photos']);
    expect(uploadArgs!['bytes'], [9, 9]);
    expect(uploadArgs!['filename'], 'Yo.JPG');
    expect(uploadArgs!['contentType'], 'image/jpeg');
    expect(uploadArgs!['token'], 't');
    expect(photo.id, 'creada');
  });

  test('un PNG también vale', () async {
    await ProgressPhotoService.add(auth, bytes: [1], filename: 'frente.png');

    expect(uploadArgs!['contentType'], 'image/png');
  });

  test('un PDF se rechaza sin hacer ninguna petición', () async {
    await expectLater(
      ProgressPhotoService.add(auth, bytes: [1], filename: 'informe.pdf'),
      throwsA(isA<ApiException>().having((e) => e.message, 'message', 'Solo valen fotos (JPG o PNG)')),
    );

    expect(calls, isEmpty);
    expect(uploadArgs, isNull);
  });

  test('un WebP no vale (el avatar sí, esto no)', () {
    expect(ProgressPhotoService.validate('foto.webp', 10), 'Solo valen fotos (JPG o PNG)');
  });

  test('más de 10 MB se rechaza sin hacer ninguna petición', () async {
    final big = List<int>.filled(maxProgressPhotoBytes + 1, 0);

    await expectLater(
      ProgressPhotoService.add(auth, bytes: big, filename: 'gorda.jpg'),
      throwsA(isA<ApiException>().having((e) => e.message, 'message', 'La foto pesa más de 10 MB')),
    );

    expect(calls, isEmpty);
    expect(ProgressPhotoService.validate('ok.jpg', maxProgressPhotoBytes), isNull);
  });

  test('la imagen se pide con la sesión del dueño', () async {
    final bytes = await ProgressPhotoService.image(auth, 'abc');

    expect(bytes, [1, 2, 3]);
    expect(calls, ['GET /users/me/progress-photos/abc token=t']);
  });

  test('borra la foto', () async {
    await ProgressPhotoService.delete(auth, 'abc');

    expect(calls, ['DELETE /users/me/progress-photos/abc']);
  });
}
