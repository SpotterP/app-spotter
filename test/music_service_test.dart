// Cuenta de música: modelos de la respuesta de /users/me/music, llamadas a la API y vuelta por Spotify.
// Ni Spotify ni la API son de verdad: la API es una falsa que recuerda cada petición.
import 'package:app_spotter/config/environment.dart';
import 'package:app_spotter/models/music.dart';
import 'package:app_spotter/providers/auth_provider.dart';
import 'package:app_spotter/services/http_client.dart';
import 'package:app_spotter/services/music_service.dart';
import 'package:app_spotter/services/spotify_sign_in_service.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  setUp(() {
    Environment.spotifyClientIdOverride = 'cid-marta';
    Environment.spotifyRedirectUriOverride = 'spotter://callback';
  });

  tearDown(() {
    Environment.spotifyClientIdOverride = null;
    Environment.spotifyRedirectUriOverride = null;
  });

  group('modelos de música', () {
    test('sin cuenta conectada la respuesta trae music null', () {
      final status = MusicStatus.fromJson({'music': null});

      expect(status.connected, isFalse);
      expect(status.accountName, isNull);
      expect(status.playlist, isNull);
    });

    test('con cuenta conectada lee el nombre y la playlist del entreno', () {
      final status = MusicStatus.fromJson({
        'music': {
          'provider': 'spotify',
          'accountName': 'Marta',
          'playlist': {'id': 'p1', 'name': 'Pierna del lunes'},
        },
      });

      expect(status.connected, isTrue);
      expect(status.accountName, 'Marta');
      expect(status.playlist?.id, 'p1');
      expect(status.playlist?.name, 'Pierna del lunes');
    });

    test('una cuenta conectada sin playlist se queda sin playlist', () {
      final status = MusicStatus.fromJson({
        'music': {'provider': 'spotify', 'accountName': 'Marta', 'playlist': null},
      });

      expect(status.connected, isTrue);
      expect(status.playlist, isNull);
    });

    test('las playlists traen el número de canciones si viene', () {
      final conCanciones = MusicPlaylist.fromJson({'id': 'p1', 'name': 'Pierna', 'tracks': 12});
      final sinCanciones = MusicPlaylist.fromJson({'id': 'p2', 'name': 'Cardio'});

      expect(conCanciones.tracks, 12);
      expect(sinCanciones.tracks, 0);
    });

    test('las canciones de un entreno leen título, artista y hora', () {
      final tracks = MusicTrack.listFromJson([
        {'title': 'La vida es un carnaval', 'artist': 'Celia Cruz', 'playedAt': '2026-12-01T10:15:00.000Z'},
        {'title': 'Eye of the Tiger', 'artist': 'Survivor'},
        'basura',
      ]);

      expect(tracks.length, 2);
      expect(tracks.first.title, 'La vida es un carnaval');
      expect(tracks.first.artist, 'Celia Cruz');
      expect(tracks.first.playedAt, DateTime.utc(2026, 12, 1, 10, 15).toLocal());
      expect(tracks[1].title, 'Eye of the Tiger');
      expect(tracks[1].playedAt, isNull);
    });

    test('sin lista de canciones queda vacía', () {
      expect(MusicTrack.listFromJson(null), isEmpty);
    });
  });

  group('llamadas a la API de música', () {
    late List<String> calls;
    late List<Map<String, dynamic>?> bodies;
    late Future<dynamic> Function(String method, String path, Map<String, dynamic>? body) answer;

    AuthProvider session() {
      calls = [];
      bodies = [];
      final auth = AuthProvider(httpRequest: (path, {method = 'GET', body, token}) async {
        calls.add('$method $path');
        bodies.add(body);
        return answer(method, path, body);
      });
      auth.token = 't';
      auth.refreshToken = 'r';
      return auth;
    }

    test('status pide GET /users/me/music y lee la cuenta conectada y su playlist', () async {
      answer = (method, path, body) async => {
            'music': {
              'provider': 'spotify',
              'accountName': 'Marta',
              'playlist': {'id': 'p1', 'name': 'Pierna del lunes'},
            }
          };

      final status = await MusicService.status(session());

      expect(calls, ['GET /users/me/music']);
      expect(status.connected, isTrue);
      expect(status.accountName, 'Marta');
      expect(status.playlist?.name, 'Pierna del lunes');
    });

    test('status sin cuenta conectada devuelve el estado desconectado', () async {
      answer = (method, path, body) async => {'music': null};

      final status = await MusicService.status(session());

      expect(status.connected, isFalse);
    });

    test('connect manda el código y la vuelta a la app con POST /users/me/music/spotify', () async {
      answer = (method, path, body) async => {
            'music': {
              'provider': 'spotify',
              'accountName': 'Marta',
              'playlist': null,
            }
          };

      final status = await MusicService.connect(session(), 'codigo-marta', 'spotter://callback');

      expect(calls, ['POST /users/me/music/spotify']);
      expect(bodies.single, {'code': 'codigo-marta', 'redirectUri': 'spotter://callback'});
      expect(status.connected, isTrue);
      expect(status.accountName, 'Marta');
    });

    test('disconnect pide DELETE /users/me/music', () async {
      answer = (method, path, body) async => null;

      await MusicService.disconnect(session());

      expect(calls, ['DELETE /users/me/music']);
    });

    test('playlists pide GET /users/me/music/playlists y lee cada playlist con sus canciones', () async {
      answer = (method, path, body) async => {
            'playlists': [
              {'id': 'p1', 'name': 'Pierna del lunes', 'tracks': 12},
              {'id': 'p2', 'name': 'Cardio', 'tracks': 5},
            ]
          };

      final playlists = await MusicService.playlists(session());

      expect(calls, ['GET /users/me/music/playlists']);
      expect(playlists.map((p) => p.name), ['Pierna del lunes', 'Cardio']);
      expect(playlists.first.tracks, 12);
    });

    test('selectPlaylist manda la playlist elegida con PUT /users/me/music/playlist', () async {
      answer = (method, path, body) async => {
            'music': {
              'provider': 'spotify',
              'accountName': 'Marta',
              'playlist': {'id': 'p1', 'name': 'Pierna del lunes'},
            }
          };

      final status = await MusicService.selectPlaylist(session(), 'p1');

      expect(calls, ['PUT /users/me/music/playlist']);
      expect(bodies.single, {'playlistId': 'p1'});
      expect(status.playlist?.name, 'Pierna del lunes');
    });

    test('attachSessionTracks pide las canciones del entreno con POST /users/me/sessions/:id/music', () async {
      answer = (method, path, body) async => {
            'session': {
              '_id': 's1',
              'tracks': [
                {'title': 'Eye of the Tiger', 'artist': 'Survivor', 'playedAt': '2026-12-01T10:15:00.000Z'}
              ]
            }
          };

      final tracks = await MusicService.attachSessionTracks(session(), 's1');

      expect(calls, ['POST /users/me/sessions/s1/music']);
      expect(tracks.single.title, 'Eye of the Tiger');
      expect(tracks.single.artist, 'Survivor');
    });

    test('si la API falla (por ejemplo Spotify caído) se lanza su error', () async {
      answer = (method, path, body) async => throw ApiException('Spotify no responde: inténtalo más tarde', 503);

      await expectLater(
        MusicService.status(session()),
        throwsA(isA<ApiException>().having((e) => e.status, 'status', 503)),
      );
    });
  });

  group('la vuelta por Spotify', () {
    test('la url de autorización pide código, la vuelta a la app y los permisos de música', () {
      final url = Uri.parse(SpotifySignInService.buildAuthorizeUrl(
        clientId: 'cid-marta',
        redirectUri: 'spotter://callback',
        state: 'estado-1',
      ));

      expect(url.host, 'accounts.spotify.com');
      expect(url.path, '/authorize');
      expect(url.queryParameters['client_id'], 'cid-marta');
      expect(url.queryParameters['response_type'], 'code');
      expect(url.queryParameters['redirect_uri'], 'spotter://callback');
      expect(url.queryParameters['state'], 'estado-1');
      expect(url.queryParameters['scope'], contains('user-read-recently-played'));
      expect(url.queryParameters['scope'], contains('playlist-read-private'));
    });

    test('con el permiso dado devuelve el código', () async {
      late Uri opened;
      final code = await SpotifySignInService.askForCode(browser: (url, scheme) async {
        opened = Uri.parse(url);
        expect(scheme, 'spotter');
        final state = opened.queryParameters['state'];
        return 'spotter://callback?code=codigo-marta&state=$state';
      });

      expect(code, 'codigo-marta');
      expect(opened.queryParameters['redirect_uri'], 'spotter://callback');
      expect(opened.queryParameters['client_id'], 'cid-marta');
    });

    test('cerrar el navegador sin volver devuelve null (cancelado, sin error)', () async {
      expect(
        await SpotifySignInService.askForCode(browser: (url, scheme) async => throw PlatformException(code: 'CANCELED')),
        isNull,
      );
    });

    test('cancelar el permiso en Spotify devuelve null (access_denied)', () async {
      expect(
        await SpotifySignInService.askForCode(browser: (url, scheme) async {
          final state = Uri.parse(url).queryParameters['state'];
          return 'spotter://callback?error=access_denied&state=$state';
        }),
        isNull,
      );
    });

    test('si el state no es el que salió de Spotter, falla (no es de esta conexión)', () async {
      await expectLater(
        SpotifySignInService.askForCode(
            browser: (url, scheme) async => 'spotter://callback?code=abc&state=otro'),
        throwsA(isA<FormatException>()),
      );
    });

    test('si Spotify vuelve sin código, falla', () async {
      await expectLater(
        SpotifySignInService.askForCode(browser: (url, scheme) async {
          final state = Uri.parse(url).queryParameters['state'];
          return 'spotter://callback?state=$state';
        }),
        throwsA(isA<FormatException>()),
      );
    });

    test('sin SPOTIFY_CLIENT_ID o sin SPOTIFY_REDIRECT_URI no está configurado y no abre nada', () async {
      Environment.spotifyClientIdOverride = null;
      Environment.spotifyRedirectUriOverride = null;

      expect(SpotifySignInService.configured, isFalse);
      expect(
        await SpotifySignInService.askForCode(browser: (url, scheme) async => throw StateError('no debería abrirse')),
        isNull,
      );

      Environment.spotifyClientIdOverride = 'cid-marta';
      expect(SpotifySignInService.configured, isFalse);
    });
  });
}
