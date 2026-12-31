import 'package:flutter/material.dart';

import '../models/music.dart';
import 'kit/kit.dart';

// Las canciones que sonaron durante un entrenamiento, bajo "Canciones del entreno".
// Solo se pinta si el entrenamiento tiene alguna
class SessionTracks extends StatelessWidget {
  final List<MusicTrack> tracks;

  const SessionTracks({super.key, required this.tracks});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionTitle('Canciones del entreno'),
        for (var i = 0; i < tracks.length; i++)
          KitRow(
            leading: const Icon(Icons.music_note),
            title: tracks[i].title,
            subtitle: tracks[i].artist,
            last: i == tracks.length - 1,
          ),
      ],
    );
  }
}
