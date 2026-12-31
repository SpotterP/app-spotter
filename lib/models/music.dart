// Una playlist de la app de música del usuario
class MusicPlaylist {
  final String id;
  final String name;
  // Número de canciones. Viene en GET /users/me/music/playlists; en el resumen de la conexión puede faltar
  final int tracks;

  const MusicPlaylist({required this.id, required this.name, this.tracks = 0});

  factory MusicPlaylist.fromJson(Map<String, dynamic> json) => MusicPlaylist(
        id: json['id'] as String? ?? '',
        name: json['name'] as String? ?? '',
        tracks: (json['tracks'] as num?)?.toInt() ?? 0,
      );
}

// Una canción que sonó durante un entrenamiento
class MusicTrack {
  final String title;
  final String artist;
  // Cuándo sonó. Puede faltar si la API no lo manda
  final DateTime? playedAt;

  const MusicTrack({required this.title, required this.artist, this.playedAt});

  factory MusicTrack.fromJson(Map<String, dynamic> json) {
    final raw = json['playedAt'];

    return MusicTrack(
      title: json['title'] as String? ?? '',
      artist: json['artist'] as String? ?? '',
      playedAt: raw is String ? DateTime.tryParse(raw)?.toLocal() : null,
    );
  }

  // La lista de canciones que manda la API. Si falta o no es una lista, queda vacía
  static List<MusicTrack> listFromJson(Object? value) =>
      [for (final t in (value as List? ?? [])) if (t is Map) MusicTrack.fromJson(Map<String, dynamic>.from(t))];
}

// Cómo está la cuenta de música del usuario, tal y como lo dice GET /users/me/music.
// Los tokens de Spotify viven solo en el servidor: la app solo ve si está conectada, con qué
// cuenta y qué playlist tiene elegida para el entreno.
class MusicStatus {
  final bool connected;
  final String? accountName;
  final MusicPlaylist? playlist;

  const MusicStatus({required this.connected, this.accountName, this.playlist});

  const MusicStatus.disconnected()
      : connected = false,
        accountName = null,
        playlist = null;

  // La API manda { "music": null } si no hay cuenta, o { "music": { provider, accountName, playlist } }
  factory MusicStatus.fromJson(Map<String, dynamic> json) {
    final music = json['music'];
    if (music is! Map) return const MusicStatus.disconnected();

    return MusicStatus(
      connected: true,
      accountName: music['accountName'] as String?,
      playlist: music['playlist'] is Map ? MusicPlaylist.fromJson(Map<String, dynamic>.from(music['playlist'] as Map)) : null,
    );
  }
}
