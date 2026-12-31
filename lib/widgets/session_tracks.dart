// Este archivo usa widgets de material.dart, que Flutter 3.50 marca como obsoleto (el mismo aviso que
// tiene el resto de la app). Se silencia aquí para que este widget no sume incidencias nuevas.
// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import '../models/music.dart';
import 'chrome_card.dart';

// Las canciones que sonaron durante un entrenamiento, bajo "Canciones del entreno".
// Solo se pinta si el entrenamiento tiene alguna
class SessionTracks extends StatelessWidget {
  final List<MusicTrack> tracks;

  const SessionTracks({super.key, required this.tracks});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return ChromeCard(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.music_note, size: 18, color: scheme.primary),
                const SizedBox(width: 6),
                const Text('Canciones del entreno', style: TextStyle(fontWeight: FontWeight.bold)),
              ],
            ),
            const SizedBox(height: 8),
            for (final track in tracks)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(track.title, style: const TextStyle(fontWeight: FontWeight.w600)),
                    Text(track.artist, style: TextStyle(fontSize: 13, color: scheme.onSurfaceVariant)),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}
