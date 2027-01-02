import 'package:flutter/material.dart';

import '../models/progress.dart';
import '../screens/session_detail_screen.dart';
import '../services/share_service.dart';
import '../theme/app_palette.dart';
import '../utils/month_weeks.dart';
import '../utils/session_stats.dart';
import 'chrome_card.dart';
import 'kit/kit.dart';
import 'session_detail_stats.dart';

// Un entrenamiento en una lista: su rutina y su fecha. Al tocarlo se abre el detalle
class SessionTile extends StatefulWidget {
  final TrainingSession session;
  // Nombre de cada rutina por su id
  final Map<String, String> workoutNames;
  // Los entrenamientos cargados, para que el detalle compare con la última vez
  final List<TrainingSession> allSessions;
  // Cómo abre el detalle el menú de compartir. Por defecto el del móvil; los tests ponen el suyo
  final LinkSharer linkSharer;
  // true en el Historial de Progreso: fila sin tarjeta, con el día en grande y sus cifras
  final bool history;
  // En la búsqueda del historial, el mes en vez del día de la semana
  final bool showMonth;

  const SessionTile({
    super.key,
    required this.session,
    required this.workoutNames,
    required this.allSessions,
    this.linkSharer = shareLinkWithPhone,
    this.history = false,
    this.showMonth = false,
  });

  @override
  State<SessionTile> createState() => _SessionTileState();
}

class _SessionTileState extends State<SessionTile> {
  // Lo último que se sabe de si está compartido. Empieza con lo que dice la API y cambia cuando se
  // comparte o se deja de compartir en el detalle, así al volver a abrirlo sale bien sin recargar la lista
  late bool _shared = widget.session.shared;

  @override
  void didUpdateWidget(SessionTile oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Si la lista se ha recargado llega otro entrenamiento: manda lo que dice la API
    if (!identical(oldWidget.session, widget.session)) _shared = widget.session.shared;
  }

  String get _routineName {
    if (widget.session.workoutId == null) return 'Entrenamiento libre';
    return widget.workoutNames[widget.session.workoutId] ?? 'Rutina borrada';
  }

  void _open() {
    Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => SessionDetailScreen(
        session: widget.session.withShared(_shared),
        routineName: _routineName,
        allSessions: widget.allSessions,
        linkSharer: widget.linkSharer,
        onSharedChanged: (shared) {
          if (mounted) setState(() => _shared = shared);
        },
      ),
    ));
  }

  // "48 min, 3.040 kg, 1 récord": solo lo que se sabe
  String get _summary {
    final minutes = sessionMinutes(widget.session);
    final kg = sessionVolume(widget.session);
    final records = widget.session.exercises.expand((e) => e.sets).where((s) => s.isRecord).length;
    return [
      if (minutes != null) '$minutes min',
      if (kg > 0) '${formatThousands(kg)} kg',
      if (records > 0) records == 1 ? '1 récord' : '$records récords',
      if (minutes == null && kg == 0) formatDate(widget.session.startedAt),
      if (widget.session.location != null) widget.session.location!,
    ].join(', ');
  }

  @override
  Widget build(BuildContext context) {
    if (widget.history) {
      final date = widget.session.startedAt;
      return KitRow(
        leading: SizedBox(
          width: 40,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              FittedBox(fit: BoxFit.scaleDown, child: Text('${date.day}', style: displayStyle(context, size: 24))),
              Text(widget.showMonth ? shortMonth(date.month) : weekdayShort[date.weekday - 1], style: TextStyle(fontSize: 13, color: context.palette.inkMuted)),
            ],
          ),
        ),
        title: _routineName,
        subtitle: _summary,
        trailing: const Icon(Icons.chevron_right_rounded),
        onTap: _open,
      );
    }

    return ChromeCard(
      child: ListTile(
        title: Text(_routineName, maxLines: 1, overflow: TextOverflow.ellipsis),
        subtitle: Text(
          [formatDate(widget.session.startedAt), if (widget.session.location != null) widget.session.location!].join(', '),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        trailing: const Icon(Icons.chevron_right),
        onTap: _open,
      ),
    );
  }
}
