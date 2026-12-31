import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/progress.dart';
import '../models/workout.dart';
import '../providers/auth_provider.dart';
import '../services/http_client.dart';
import '../services/share_service.dart';
import '../services/usage_tracker.dart';
import '../utils/session_stats.dart';
import '../widgets/session_detail_exercise.dart';
import '../widgets/session_detail_stats.dart';
import '../widgets/session_photos.dart';
import '../widgets/session_tracks.dart';

import '../widgets/chrome_scaffold.dart';
const _months = ['enero', 'febrero', 'marzo', 'abril', 'mayo', 'junio', 'julio', 'agosto', 'septiembre', 'octubre', 'noviembre', 'diciembre'];

// Detalle de un entrenamiento: sus ejercicios con las series que se hicieron.
// Recibe el entrenamiento ya cargado, porque la lista de la API ya trae los ejercicios y las series.
class SessionDetailScreen extends StatefulWidget {
  final TrainingSession session;
  final String routineName;
  // Los entrenamientos ya cargados, para comparar con la última vez de la misma rutina
  final List<TrainingSession> allSessions;
  // Cómo se abre el menú de compartir con el enlace. Por defecto el del móvil; los tests ponen el suyo
  final LinkSharer linkSharer;
  // Se llama con el nuevo estado justo después de compartir o dejar de compartir (no si falla ni si se
  // cancela), para que quien abrió el detalle lo recuerde al volver a abrirlo
  final ValueChanged<bool>? onSharedChanged;

  const SessionDetailScreen(
      {super.key,
      required this.session,
      required this.routineName,
      this.allSessions = const [],
      this.linkSharer = shareLinkWithPhone,
      this.onSharedChanged});

  @override
  State<SessionDetailScreen> createState() => _SessionDetailScreenState();
}

class _SessionDetailScreenState extends State<SessionDetailScreen> {
  TrainingSession get session => widget.session;

  // Empieza con lo que dice la API ("shared"), así un entrenamiento ya compartido se abre con
  // Dejar de compartir aunque se haya reiniciado la app. Luego cambia con lo que se hace en esta pantalla
  late bool _shared = widget.session.shared;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    UsageTracker.instance.screen('Detalle del entreno');
  }

  void _say(String message) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));

  Future<void> _share() async {
    final auth = context.read<AuthProvider>();
    setState(() => _busy = true);
    try {
      await ShareService.shareLink(auth, session.id, sharer: widget.linkSharer);
      widget.onSharedChanged?.call(true);
      if (mounted) setState(() => _shared = true);
    } on ApiException catch (e) {
      if (mounted) _say('No se ha podido compartir: ${e.message}');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _unshare() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Dejar de compartir'),
        content: const Text('El enlace que mandaste dejará de funcionar.'),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(false), child: const Text('Cancelar')),
          TextButton(onPressed: () => Navigator.of(context).pop(true), child: const Text('Dejar de compartir')),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    final auth = context.read<AuthProvider>();
    setState(() => _busy = true);
    try {
      await ShareService.unshare(auth, session.id);
      widget.onSharedChanged?.call(false);
      if (!mounted) return;
      setState(() => _shared = false);
      _say('Has dejado de compartir este entrenamiento');
    } on ApiException catch (e) {
      if (mounted) _say('No se ha podido dejar de compartir: ${e.message}');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final minutes = sessionMinutes(session);
    final start = session.startedAt;
    // "Miércoles 9 de diciembre", y la duración al lado si se conoce
    final dateText = '${weekDays[start.weekday - 1].$2} ${start.day} de ${_months[start.month - 1]}';
    final dateLine = minutes == null ? dateText : '$dateText · $minutes min';
    // Sin AuthProvider (el detalle pintado suelto, como en algunos tests) no hay nada que compartir
    AuthProvider? auth;
    try {
      auth = context.read<AuthProvider>();
    } catch (_) {
      auth = null;
    }
    final canShare = auth != null;

    return ChromeScaffold(
      appBar: AppBar(
        title: Text(widget.routineName.toUpperCase(),
            style: const TextStyle(fontWeight: FontWeight.w800, letterSpacing: 0.5)),
        actions: [
          if (canShare)
            IconButton(
              tooltip: _shared ? 'Dejar de compartir' : 'Compartir',
              icon: Icon(_shared ? Icons.link_off : Icons.share),
              onPressed: _busy ? null : (_shared ? _unshare : _share),
            ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(dateLine, style: const TextStyle(fontSize: 14)),
          if (session.location != null) ...[
            const SizedBox(height: 6),
            Row(
              children: [
                Icon(Icons.place_outlined, size: 18, color: Theme.of(context).colorScheme.primary),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    session.location!,
                    style: TextStyle(fontSize: 14, fontWeight: FontWeight.w500, color: Theme.of(context).colorScheme.onSurfaceVariant),
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: 12),
          SessionDetailStats(session: session),
          if (session.note != null) ...[
            const SizedBox(height: 12),
            Row(children: [
              const Text('Nota:', style: TextStyle(fontWeight: FontWeight.bold)),
              const SizedBox(width: 4),
              Expanded(child: Text(session.note!)),
            ]),
          ],
          const SizedBox(height: 16),
          // Las fotos del entrenamiento
          SessionPhotos(sessionId: session.id),
          const SizedBox(height: 16),
          // Las canciones que sonaron, si el entrenamiento tiene
          if (session.tracks.isNotEmpty) ...[
            SessionTracks(tracks: session.tracks),
            const SizedBox(height: 16),
          ],
          SessionDetailExercises(session: session),
        ],
      ),
    );
  }
}
