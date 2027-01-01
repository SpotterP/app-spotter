import 'package:app_spotter/config/environment.dart';
import 'package:app_spotter/providers/auth_provider.dart';
import 'package:app_spotter/services/http_client.dart';
import 'package:app_spotter/services/share_service.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

// Compartir un entrenamiento con un enlace: crear, repetir, quitar y fallar sin conexión (issue #144)
void main() {
  late List<String> calls;
  late ApiException? apiFails;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({'token': 't', 'refreshToken': 'r'});
    calls = [];
    apiFails = null;
  });

  AuthProvider authProvider() => AuthProvider(
        httpRequest: (path, {method = 'GET', body, token}) async {
          calls.add('$method $path');
          if (apiFails != null) throw apiFails!;
          if (method == 'DELETE') return null;
          return {'token': 'abc123', 'url': '/shared/sessions/abc123'};
        },
      );

  test('crear el enlace pide POST y devuelve el enlace completo', () async {
    final link = await ShareService.share(authProvider(), 's1');

    expect(calls, ['POST /users/me/sessions/s1/share']);
    expect(link, '${Environment.apiUrl}/shared/sessions/abc123');
  });

  test('compartir dos veces devuelve el mismo enlace', () async {
    final auth = authProvider();

    final first = await ShareService.share(auth, 's1');
    final second = await ShareService.share(auth, 's1');

    expect(second, first);
  });

  test('quitar el enlace pide DELETE', () async {
    await ShareService.unshare(authProvider(), 's1');

    expect(calls, ['DELETE /users/me/sessions/s1/share']);
  });

  test('sin conexión el error llega con su mensaje y el menú no se abre', () async {
    apiFails = ApiException('No se puede conectar con la API', 0);
    final opened = <String>[];

    await expectLater(
      ShareService.shareLink(authProvider(), 's1', sharer: (link) async => opened.add(link)),
      throwsA(isA<ApiException>().having((e) => e.message, 'message', startsWith('No se puede conectar'))),
    );
    expect(opened, isEmpty);
  });

  test('shareLink abre el menú de compartir con el enlace', () async {
    final opened = <String>[];

    final result = await ShareService.shareLink(authProvider(), 's1', sharer: (link) async => opened.add(link));

    expect(opened, [result.link]);
    expect(result.copied, isFalse);
  });

  test('si el menú del sistema no está disponible, el enlace se copia al portapapeles', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    final clipboard = <MethodCall>[];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
      clipboard.add(call);
      return null;
    });
    addTearDown(() => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, null));

    final result = await ShareService.shareLink(
      authProvider(),
      's1',
      sharer: (link) async => throw ShareMenuUnavailable(),
    );

    expect(result.copied, isTrue);
    final setData = clipboard.where((c) => c.method == 'Clipboard.setData').single;
    expect((setData.arguments as Map)['text'], '${Environment.apiUrl}/shared/sessions/abc123');
  });
}
