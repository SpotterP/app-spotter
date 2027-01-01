import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/music.dart';
import '../providers/auth_provider.dart';
import '../services/http_client.dart';
import '../services/music_service.dart';
import '../services/spotify_sign_in_service.dart';
import 'kit/kit.dart';
import 'profile/connection_row.dart';

// La tarjeta de música del Perfil: conectar la cuenta (Spotify), ver cuál está conectada, elegir la
// playlist del entreno y desconectar. Los tokens viven solo en el servidor.
// Si algo falla, enseña el error y un botón para reintentarlo.
class MusicCard extends StatefulWidget {
  // Cómo se abre Spotify al conectar. Por defecto, el navegador del móvil; los tests ponen el suyo
  final SpotifyBrowser? browser;

  const MusicCard({super.key, this.browser});

  @override
  State<MusicCard> createState() => _MusicCardState();
}

class _MusicCardState extends State<MusicCard> {
  MusicStatus? _status;
  // true mientras se pide el estado a la API
  bool _loading = true;
  // true mientras se conecta, se desconecta o se cambia la playlist
  bool _busy = false;
  // El error que se enseña, y la acción que lo reintenta
  String? _error;
  VoidCallback? _retry;

  @override
  void initState() {
    super.initState();
    // Esperamos a que termine de construirse la tarjeta antes de llamar a la API
    Future.microtask(_load);
  }

  // Un mensaje claro para el error. Los de la API ya vienen en español
  String _messageOf(Object error) {
    if (error is ApiException) return error.message;
    return 'No se ha podido completar la acción con la música. Inténtalo de nuevo.';
  }

  // Pide si hay cuenta de música conectada (GET /users/me/music)
  Future<void> _load() async {
    if (!mounted) return;
    final auth = context.read<AuthProvider>();
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final status = await MusicService.status(auth);
      if (!mounted) return;
      setState(() {
        _status = status;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = _messageOf(e);
        _retry = _load;
      });
    }
  }

  // Abre Spotify, espera el código y lo manda a la API (POST /users/me/music/spotify).
  // Si la persona cancela el permiso, no pasa nada: se queda sin conectar y sin error
  Future<void> _connect() async {
    final auth = context.read<AuthProvider>();

    setState(() {
      _busy = true;
      _error = null;
    });

    try {
      final code = await SpotifySignInService.askForCode(browser: widget.browser);
      if (code == null) {
        if (mounted) setState(() => _busy = false);
        return;
      }

      final status = await MusicService.connect(auth, code, SpotifySignInService.redirectUri);
      if (!mounted) return;
      setState(() {
        _busy = false;
        _status = status;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = _messageOf(e);
        _retry = _connect;
      });
    }
  }

  // Pide las playlists a Spotify (GET /users/me/music/playlists) y las enseña para elegir una
  Future<void> _choosePlaylist() async {
    final auth = context.read<AuthProvider>();

    setState(() {
      _busy = true;
      _error = null;
    });

    try {
      final playlists = await MusicService.playlists(auth);
      if (!mounted) return;
      setState(() => _busy = false);

      final chosen = await showKitSheet<MusicPlaylist>(
        context,
        title: 'Tus playlists',
        builder: (sheetContext) => playlists.isEmpty
            ? const Padding(padding: EdgeInsets.all(8), child: Text('No tienes playlists en Spotify.'))
            : Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (final p in playlists)
                    KitRow(
                      leading: const Icon(Icons.queue_music),
                      title: p.name,
                      subtitle: '${p.tracks} canciones',
                      trailing: p.id == _status?.playlist?.id ? const Icon(Icons.check) : null,
                      onTap: () => Navigator.of(sheetContext).pop(p),
                    ),
                ],
              ),
      );
      if (chosen == null || !mounted) return;

      setState(() => _busy = true);
      final status = await MusicService.selectPlaylist(auth, chosen.id);
      if (!mounted) return;
      setState(() {
        _busy = false;
        _status = status;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = _messageOf(e);
        _retry = _choosePlaylist;
      });
    }
  }

  // Pide confirmación antes de desconectar: si la persona dice que no, no se toca nada
  Future<void> _confirmDisconnect() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('¿Desconectar tu cuenta de música?'),
        content: const Text('Spotter dejará de usar tu música en los entrenamientos.'),
        actions: [
          TextButton(onPressed: () => Navigator.of(dialogContext).pop(false), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.of(dialogContext).pop(true), child: const Text('Desconectar')),
        ],
      ),
    );

    if (confirmed == true) await _disconnect();
  }

  // Borra la conexión (DELETE /users/me/music) y vuelve a pedir el estado
  Future<void> _disconnect() async {
    final auth = context.read<AuthProvider>();

    setState(() {
      _busy = true;
      _error = null;
    });

    try {
      await MusicService.disconnect(auth);
      if (!mounted) return;
      setState(() => _busy = false);
      await _load();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = _messageOf(e);
        _retry = _disconnect;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final status = _status;
    final connected = status?.connected ?? false;
    final playlist = status?.playlist;

    final String info;
    if (_loading) {
      info = 'Cargando…';
    } else if (_busy) {
      info = 'Un momento…';
    } else if (connected) {
      info = 'Conectado como ${status!.accountName ?? 'tu cuenta de música'}';
    } else if (!SpotifySignInService.configured && _error == null) {
      // Sin claves en el servidor, un texto entendible: sin nombres de variables de entorno (#356)
      info = 'Spotify aún no está disponible en esta app.';
    } else {
      info = 'Pon música a tus entrenos';
    }

    // Con un error pendiente no hay interruptor: ya está «Reintentar»
    final usable = !_loading && _error == null && (connected || SpotifySignInService.configured);

    return ConnectionRow(
      icon: Icons.music_note_outlined,
      title: 'Spotify',
      status: info,
      connected: usable ? connected : null,
      onChanged: _busy ? null : (on) => on ? _connect() : _confirmDisconnect(),
      notice: _error,
      onRetry: _error == null || _busy ? null : _retry,
      children: [
        if (!_loading && connected && _error == null)
          KitRow(
            title: playlist == null ? 'Elegir playlist' : 'Cambiar playlist',
            subtitle: playlist == null ? 'Aún no has elegido playlist para el entreno' : 'Playlist del entreno: ${playlist.name}',
            trailing: const Icon(Icons.chevron_right),
            onTap: _busy ? null : _choosePlaylist,
            last: true,
          ),
      ],
    );
  }
}
