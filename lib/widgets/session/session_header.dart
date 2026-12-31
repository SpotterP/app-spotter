import 'package:flutter/material.dart';

import '../../theme/app_palette.dart';
import '../elapsed_time.dart';
import '../kit/kit.dart';

// La cabecera del entreno: minimizar, el nombre con el tiempo que lleva, la música, todos los
// ejercicios y Acabar
class SessionHeader extends StatelessWidget {
  const SessionHeader({
    super.key,
    required this.name,
    required this.startedAt,
    required this.saving,
    required this.onMinimize,
    required this.onList,
    required this.onFinish,
    this.onMusic,
  });

  final String name;
  final DateTime startedAt;
  final bool saving;
  final VoidCallback onMinimize;
  final VoidCallback onList;
  final VoidCallback onFinish;
  // Es null si no hay playlist
  final VoidCallback? onMusic;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;

    return Padding(
      padding: const EdgeInsets.fromLTRB(6, 6, 12, 6),
      child: Row(
        children: [
          IconButton(icon: const Icon(Icons.keyboard_arrow_down, size: 28), tooltip: 'Minimizar', onPressed: onMinimize),
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: p.ink)),
                ElapsedTime(since: startedAt, style: TextStyle(fontSize: 13, color: p.inkMuted)),
              ],
            ),
          ),
          if (onMusic != null) IconButton(icon: const Icon(Icons.music_note), tooltip: 'Música', onPressed: onMusic),
          IconButton(icon: const Icon(Icons.format_list_bulleted), tooltip: 'Todos los ejercicios', onPressed: onList),
          const SizedBox(width: 4),
          MetalButton(label: saving ? 'Guardando…' : 'Acabar', expand: false, height: 44, fontSize: 14, onPressed: saving ? null : onFinish),
        ],
      ),
    );
  }
}
