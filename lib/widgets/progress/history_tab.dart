import 'package:flutter/material.dart';

import '../../models/progress.dart';
import '../../theme/app_palette.dart';
import '../../utils/exercise_groups.dart';
import '../../utils/month_weeks.dart';
import '../kit/kit.dart';
import '../session_tile.dart';
import '../state_view.dart';
import 'history_search.dart';
import 'month_calendar.dart';

// Progreso > Historial: un mes cada vez y una semana abierta debajo, nunca la lista entera.
// Las sesiones llegan por páginas: si el mes pedido aún no está cargado, se pide
class HistoryTab extends StatefulWidget {
  // Del más reciente al más antiguo
  final List<TrainingSession> sessions;
  final Map<String, String> workoutNames;
  final bool hasMore;
  final bool loadingMore;
  final String? loadError;
  final VoidCallback onLoadMore;
  final VoidCallback onStart;
  // El día de hoy. Los tests ponen el suyo
  final DateTime? now;

  const HistoryTab({
    super.key,
    required this.sessions,
    required this.workoutNames,
    required this.hasMore,
    required this.loadingMore,
    required this.loadError,
    required this.onLoadMore,
    required this.onStart,
    this.now,
  });

  @override
  State<HistoryTab> createState() => _HistoryTabState();
}

class _HistoryTabState extends State<HistoryTab> {
  late DateTime _month = DateTime(_today.year, _today.month);
  // El lunes de la semana abierta; null es la última del mes con entrenos
  DateTime? _week;
  bool _searching = false;

  DateTime get _today => widget.now ?? DateTime.now();

  // Cargado: ya no hay más páginas o la última sesión es anterior a la primera semana del mes
  bool get _loaded =>
      !widget.hasMore || (widget.sessions.isNotEmpty && widget.sessions.last.startedAt.isBefore(mondayOf(_month)));

  void _changeMonth(int delta) => setState(() {
        _month = DateTime(_month.year, _month.month + delta);
        _week = null;
      });

  @override
  Widget build(BuildContext context) {
    final sessions = widget.sessions;
    if (sessions.isEmpty) {
      return StateView.empty(
        icon: Icons.calendar_today_outlined,
        title: 'Todavía no has entrenado',
        message: 'Cuando termines un entreno, aparecerá aquí.',
        actionLabel: 'Empezar entreno',
        onAction: widget.onStart,
      );
    }
    if (_searching) {
      return HistorySearch(
        sessions: sessions,
        workoutNames: widget.workoutNames,
        hasMore: widget.hasMore,
        loadingMore: widget.loadingMore,
        loadError: widget.loadError,
        onLoadMore: widget.onLoadMore,
        onClose: () => setState(() => _searching = false),
      );
    }

    // Se pide la página siguiente mientras falte algo del mes. Con un error espera al botón Reintentar
    if (!_loaded && !widget.loadingMore && widget.loadError == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) widget.onLoadMore();
      });
    }

    final byDay = <String, List<TrainingSession>>{};
    for (final session in sessions) {
      byDay.putIfAbsent(localDay(session.startedAt), () => []).add(session);
    }
    List<TrainingSession> ofWeek(DateTime monday) => [
          for (var i = 0; i < 7; i++) ...?byDay[localDay(DateTime(monday.year, monday.month, monday.day + i))],
        ];

    final weeks = weeksOfMonth(_month);
    final selected = _week ??
        weeks.lastWhere((w) => ofWeek(w).isNotEmpty, orElse: () => weeks.firstWhere((w) => sameDay(w, mondayOf(_today)), orElse: () => weeks.first));
    final inMonth = sessions.where((s) => s.startedAt.year == _month.year && s.startedAt.month == _month.month).length;
    final canGoBack = widget.hasMore || sessions.last.startedAt.isBefore(_month);
    final canGoOn = DateTime(_month.year, _month.month + 1).isBefore(_today);
    final name = monthNames[_month.month - 1];
    final title = '${name[0].toUpperCase()}${name.substring(1)}${_month.year == _today.year ? '' : ' ${_month.year}'}';
    final muted = context.palette.inkMuted;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            IconButton(icon: const Icon(Icons.chevron_left_rounded), tooltip: 'Mes anterior', onPressed: canGoBack ? () => _changeMonth(-1) : null),
            Expanded(
              child: Column(
                children: [
                  Semantics(header: true, child: FittedBox(fit: BoxFit.scaleDown, child: Text(title, style: displayStyle(context, size: 24)))),
                  if (_loaded)
                    Text(inMonth == 0 ? 'Sin entrenos' : (inMonth == 1 ? '1 entreno' : '$inMonth entrenos'), style: TextStyle(color: muted)),
                ],
              ),
            ),
            IconButton(icon: const Icon(Icons.chevron_right_rounded), tooltip: 'Mes siguiente', onPressed: canGoOn ? () => _changeMonth(1) : null),
            IconButton(icon: const Icon(Icons.search_rounded), tooltip: 'Buscar en el historial', onPressed: () => setState(() => _searching = true)),
          ],
        ),
        const SizedBox(height: 8),
        if (!_loaded && widget.loadError != null)
          StateView.error(message: widget.loadError, onRetry: widget.onLoadMore)
        else if (!_loaded)
          const Padding(padding: EdgeInsets.symmetric(vertical: 40), child: StateView.loading())
        else ...[
          MonthCalendar(month: _month, today: _today, byDay: byDay, selected: selected, onSelect: (w) => setState(() => _week = w)),
          const SizedBox(height: 20),
          SectionTitle(sameDay(selected, mondayOf(_today)) ? 'Esta semana' : weekRange(selected)),
          if (ofWeek(selected).isEmpty) Padding(padding: const EdgeInsets.all(4), child: Text('Esa semana no entrenaste.', style: TextStyle(color: muted))),
          // La más reciente primero
          for (final session in ofWeek(selected)..sort((a, b) => b.startedAt.compareTo(a.startedAt)))
            SessionTile(key: ValueKey(session.id), session: session, workoutNames: widget.workoutNames, allSessions: sessions, history: true),
        ],
      ],
    );
  }
}

// El nombre de la rutina de un entrenamiento
String routineNameOf(TrainingSession session, Map<String, String> names) =>
    session.workoutId == null ? 'Entrenamiento libre' : (names[session.workoutId] ?? 'Rutina borrada');

// Todo lo que se puede buscar de un entrenamiento, ya sin tildes
String searchTextOf(TrainingSession session, Map<String, String> names) => foldText([
      routineNameOf(session, names),
      formatDate(session.startedAt),
      '${monthNames[session.startedAt.month - 1]} ${session.startedAt.year}',
      session.note ?? '',
      for (final exercise in session.exercises) exercise.displayName(),
    ].join(' '));
