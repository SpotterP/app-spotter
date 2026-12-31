import 'package:flutter/material.dart';

import '../models/progress.dart';
import '../screens/session_detail_screen.dart';
import '../services/share_service.dart';
import 'chrome_card.dart';

// Un entrenamiento en una lista: su rutina y su fecha. Al tocarlo se abre el detalle
class SessionTile extends StatefulWidget {
  final TrainingSession session;
  // Nombre de cada rutina por su id
  final Map<String, String> workoutNames;
  // Los entrenamientos cargados, para que el detalle compare con la última vez
  final List<TrainingSession> allSessions;
  // Cómo abre el detalle el menú de compartir. Por defecto el del móvil; los tests ponen el suyo
  final LinkSharer linkSharer;
  // true dentro de un grupo mensual de Progreso: fila compacta sin tarjeta propia
  final bool compact;

  const SessionTile({
    super.key,
    required this.session,
    required this.workoutNames,
    required this.allSessions,
    this.linkSharer = shareLinkWithPhone,
    this.compact = false,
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

  @override
  Widget build(BuildContext context) {
    final tile = ListTile(
      dense: widget.compact,
      visualDensity: widget.compact ? VisualDensity.compact : null,
      contentPadding: widget.compact ? const EdgeInsets.symmetric(horizontal: 14, vertical: 0) : null,
      title: Text(_routineName, maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: Text(
        widget.session.location == null
            ? formatDate(widget.session.startedAt)
            : '${formatDate(widget.session.startedAt)} · ${widget.session.location}',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      trailing: Icon(Icons.chevron_right, size: widget.compact ? 18 : 24),
      onTap: () => Navigator.of(context).push(MaterialPageRoute(
        builder: (_) => SessionDetailScreen(
          session: widget.session.withShared(_shared),
          routineName: _routineName,
          allSessions: widget.allSessions,
          linkSharer: widget.linkSharer,
          onSharedChanged: (shared) {
            if (mounted) setState(() => _shared = shared);
          },
        ),
      )),
    );

    if (widget.compact) return tile;
    // La tarjeta del historial es la chapa Cromo; en la lista compacta, no (ya va dentro de una fila)
    return ChromeCard(child: tile);
  }
}
