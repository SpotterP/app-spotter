import 'package:flutter/material.dart';
import 'package:flutter_rating_bar/flutter_rating_bar.dart';
import 'package:provider/provider.dart';

import '../models/progress.dart';
import '../models/soreness.dart';
import '../providers/auth_provider.dart';
import '../services/http_client.dart';
import '../services/share_service.dart';
import '../theme/app_colors.dart';
import '../utils/session_stats.dart';
import '../widgets/session_exercises.dart';
import '../widgets/session_photos.dart';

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
    final comparison = comparisonText(session, widget.allSessions);
    // Sin sesión (el detalle pintado suelto, como en algunos tests) no hay nada que compartir
    final canShare = context.read<AuthProvider?>() != null;

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.routineName),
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
          Text(
            '${formatDate(session.startedAt)} ${formatTime(session.startedAt)}${minutes == null ? '' : ' · $minutes min'}',
            style: const TextStyle(fontSize: 16),
          ),
          const SizedBox(height: 8),
          Text('Total levantado: ${formatWeight(sessionVolume(session))} kg',
              style: const TextStyle(fontWeight: FontWeight.bold)),
          if (comparison != null) Text(comparison),
          // Las estrellas y la nota, solo si el entrenamiento las tiene (los antiguos no)
          if (session.rating != null) ...[
            const SizedBox(height: 8),
            RatingBarIndicator(
              rating: session.rating!.toDouble(),
              itemCount: 5,
              itemSize: 24,
              itemBuilder: (_, __) =>
                  const Icon(Icons.star, color: AppColors.spot),
            ),
          ],
          if (session.note != null) ...[
            const SizedBox(height: 8),
            Text(session.note!),
          ],
          // Las molestias que anotó al terminar, solo si el entrenamiento las tiene (los antiguos no)
          if (session.soreness.isNotEmpty) ...[
            const SizedBox(height: 8),
            const Text('Molestias', style: TextStyle(fontWeight: FontWeight.bold)),
            for (final item in sortedSoreness(session.soreness)) Text('${sorenessGroupName(item.category)} ${item.level} de 5'),
          ],
          const SizedBox(height: 8),
          // Las calorías son aproximadas. Sin el peso del usuario no se pueden calcular, y se le avisa
          if (session.caloriesBurned != null)
            Text('${session.caloriesBurned} kcal (aproximadas)',
                style: const TextStyle(fontWeight: FontWeight.bold))
          else
            const Text(
                'Pon tu peso en el perfil para ver las calorías de tus entrenos'),
          const SizedBox(height: 16),
          // Las fotos del entrenamiento
          SessionPhotos(sessionId: session.id),
          const SizedBox(height: 16),
          SessionExercises(session: session),
        ],
      ),
    );
  }
}
