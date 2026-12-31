import 'package:flutter/material.dart';

import '../../models/progress.dart';
import '../../theme/app_palette.dart';
import '../../utils/exercise_groups.dart';
import '../kit/kit.dart';
import '../session_tile.dart';
import 'history_tab.dart';

// La lupa del historial: busca por rutina, fecha, ejercicio o nota, y filtra por rutina.
// Salen seis y "Ver más"; lo más antiguo sin cargar se pide con un botón
class HistorySearch extends StatefulWidget {
  final List<TrainingSession> sessions;
  final Map<String, String> workoutNames;
  final bool hasMore;
  final bool loadingMore;
  final String? loadError;
  final VoidCallback onLoadMore;
  final VoidCallback onClose;

  const HistorySearch({
    super.key,
    required this.sessions,
    required this.workoutNames,
    required this.hasMore,
    required this.loadingMore,
    required this.loadError,
    required this.onLoadMore,
    required this.onClose,
  });

  @override
  State<HistorySearch> createState() => _HistorySearchState();
}

class _HistorySearchState extends State<HistorySearch> {
  static const _first = 6;

  String _query = '';
  String? _routine;
  int _shown = _first;

  @override
  Widget build(BuildContext context) {
    final names = widget.workoutNames;
    final routines = {for (final s in widget.sessions) routineNameOf(s, names)}.toList();
    final query = foldText(_query);
    final found = [
      for (final s in widget.sessions)
        if ((_routine == null || routineNameOf(s, names) == _routine) && (query.isEmpty || searchTextOf(s, names).contains(query))) s,
    ];
    final muted = context.palette.inkMuted;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: TextField(
                key: const ValueKey('history-search'),
                autofocus: true,
                decoration: const InputDecoration(hintText: 'Un ejercicio, un día o una nota'),
                onChanged: (value) => setState(() {
                  _query = value;
                  _shown = _first;
                }),
              ),
            ),
            IconButton(icon: const Icon(Icons.close_rounded), tooltip: 'Volver al calendario', onPressed: widget.onClose),
          ],
        ),
        if (routines.length > 1) ...[
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            children: [
              for (final routine in routines)
                ChoiceChip(
                  label: Text(routine),
                  selected: _routine == routine,
                  onSelected: (on) => setState(() {
                    _routine = on ? routine : null;
                    _shown = _first;
                  }),
                ),
            ],
          ),
        ],
        const SizedBox(height: 12),
        Text(found.isEmpty ? 'Ningún entreno coincide' : (found.length == 1 ? '1 entreno' : '${found.length} entrenos'), style: TextStyle(color: muted)),
        for (final session in found.take(_shown))
          SessionTile(key: ValueKey(session.id), session: session, workoutNames: names, allSessions: widget.sessions, history: true, showMonth: true),
        if (found.length > _shown) ...[
          const SizedBox(height: 12),
          MetalButton(label: 'Ver ${(found.length - _shown).clamp(0, 8)} más', onPressed: () => setState(() => _shown += 8)),
        ],
        if (widget.loadError != null)
          Padding(padding: const EdgeInsets.only(top: 8), child: Text(widget.loadError!, style: TextStyle(color: context.palette.danger))),
        if (widget.hasMore) ...[
          const SizedBox(height: 12),
          MetalButton(
            label: widget.loadError == null ? 'Buscar en entrenos más antiguos' : 'Reintentar',
            busy: widget.loadingMore,
            onPressed: widget.onLoadMore,
          ),
        ],
      ],
    );
  }
}
