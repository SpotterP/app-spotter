import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/friend.dart';
import '../models/friend_session.dart';
import '../models/progress.dart';
import '../providers/auth_provider.dart';
import '../services/friend_service.dart';
import '../services/http_client.dart';
import '../services/usage_tracker.dart';
import '../theme/app_palette.dart';
import '../widgets/chrome_scaffold.dart';
import '../widgets/friend_tile.dart';
import '../widgets/kit/kit.dart';
import '../widgets/profile/friend_comparison.dart';
import '../widgets/profile/friend_routines.dart';
import 'friend_session_screen.dart';

// La ficha de un amigo: cómo vais esta semana, sus entrenos y sus rutinas.
// Desde el menú de arriba se le puede quitar de amigos.
class FriendProfileScreen extends StatefulWidget {
  final Friend friend;

  const FriendProfileScreen({super.key, required this.friend});

  @override
  State<FriendProfileScreen> createState() => _FriendProfileScreenState();
}

class _FriendProfileScreenState extends State<FriendProfileScreen> {
  final _sessions = <FriendSession>[];

  int _nextPage = 1;
  bool _hasMore = true;
  bool _loading = false;
  // Cuántos entrenos se enseñan; «Ver más» enseña otros tantos
  int _shown = 3;
  // La API contesta 404 cuando ya no son amigas
  bool _gone = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    UsageTracker.instance.screen('Perfil de un amigo');
    _loadMore();
  }

  Future<void> _loadMore() async {
    if (_loading || !_hasMore || _gone) return;
    final auth = context.read<AuthProvider>();
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final page = await FriendService.sessions(auth, widget.friend.id, _nextPage);
      // Sin repetidos: si mientras tanto entrena, las filas se desplazan de página
      final known = {for (final item in _sessions) item.session.id};
      _sessions.addAll(page.sessions.where((item) => !known.contains(item.session.id)));
      _hasMore = page.hasNextPage;
      _nextPage++;
    } on ApiException catch (e) {
      if (e.status == 404) {
        _gone = true;
        _sessions.clear();
      } else {
        _error = e.message;
      }
    }

    if (mounted) setState(() => _loading = false);
  }

  void _showMore() {
    setState(() => _shown += 3);
    if (_shown > _sessions.length) _loadMore();
  }

  // Pide confirmación antes de dejar de ser amigos
  Future<void> _remove() async {
    final name = widget.friend.name;
    final confirmed = await showKitSheet<bool>(
      context,
      title: name,
      builder: (sheetContext) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Si dejáis de ser amigos, ninguno verá los entrenos del otro.',
              style: TextStyle(color: sheetContext.palette.inkMuted)),
          const SizedBox(height: 14),
          MetalButton(label: 'Quitar de amigos', kind: MetalButtonKind.danger, onPressed: () => Navigator.of(sheetContext).pop(true)),
          MetalButton(label: 'Cancelar', onPressed: () => Navigator.of(sheetContext).pop(false)),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    try {
      await FriendService.remove(context.read<AuthProvider>(), widget.friend.id);
      if (!mounted) return;
      showNotice(context, '$name ya no está en tus amigos');
      Navigator.of(context).pop();
    } catch (e) {
      if (mounted) showNotice(context, e is ApiException ? e.message : 'No se ha podido quitar a $name', icon: Icons.error_outline);
    }
  }

  // Mejor serie de un ejercicio por peso (y a igualdad, más repeticiones)
  static SessionSet? _bestSet(SessionExercise ex) {
    SessionSet? best;
    for (final s in ex.sets) {
      if (best == null || s.weight > best.weight || (s.weight == best.weight && s.reps > best.reps)) best = s;
    }
    return best;
  }

  static String _setsText(int count) => count == 1 ? '1 serie' : '$count series';

  static String _exerciseLine(SessionExercise ex) {
    final best = _bestSet(ex);
    final sets = _setsText(ex.sets.length);
    return best == null ? sets : '$sets, mejor ${formatWeight(best.weight)} kg × ${best.reps}';
  }

  @override
  Widget build(BuildContext context) {
    final friend = widget.friend;
    final p = context.palette;
    final muted = TextStyle(color: p.inkMuted);
    final more = _sessions.length > _shown || _hasMore;

    return ChromeScaffold(
      appBar: AppBar(
        title: Text(friend.name, maxLines: 1, softWrap: false, overflow: TextOverflow.fade, style: displayStyle(context, size: 24)),
        actions: [
          if (!_gone)
            PopupMenuButton<String>(
              tooltip: 'Opciones',
              icon: const Icon(Icons.more_horiz),
              onSelected: (_) => _remove(),
              itemBuilder: (_) => const [PopupMenuItem(value: 'remove', child: Text('Dejar de ser amigos'))],
            ),
        ],
      ),
      body: ListView(
        padding: EdgeInsets.fromLTRB(16, 8, 16, 24 + MediaQuery.paddingOf(context).bottom),
        children: [
          Row(
            children: [
              // El mismo Hero que la fila de la lista: el avatar vuela de una a otra
              if (friend.id.isEmpty)
                FriendAvatar(name: friend.name)
              else
                Hero(tag: 'friend-avatar-${friend.id}', child: FriendAvatar(name: friend.name)),
              const SizedBox(width: 12),
              if (friend.username != null) Expanded(child: Text('@${friend.username}', style: muted)),
            ],
          ),
          if (_gone)
            Padding(
              padding: const EdgeInsets.only(top: 16),
              child: Text('No puedes ver el perfil de ${friend.name} porque ya no está entre tus amigos.'),
            )
          else ...[
            // Lo demás se pide cuando sus entrenos han cargado: así un fallo de conexión se dice una sola vez
            if (_nextPage > 1) FriendComparison(friend: friend),
            const SectionTitle('Sus entrenos'),
            for (final item in _sessions.take(_shown)) _sessionCard(item),
            if (_loading) const Center(child: Padding(padding: EdgeInsets.all(16), child: CircularProgressIndicator())),
            if (_error != null) ...[
              Text(_error!, textAlign: TextAlign.center, style: TextStyle(color: p.danger)),
              const SizedBox(height: 8),
              MetalButton(label: 'Reintentar', height: 44, onPressed: _loadMore),
            ],
            if (!_loading && _error == null && _sessions.isEmpty)
              Text('${friend.name} todavía no ha hecho ningún entrenamiento.', style: muted),
            if (!_loading && _error == null && more && _sessions.isNotEmpty)
              MetalButton(label: 'Ver más', height: 44, onPressed: _showMore),
            const SizedBox(height: 8),
            Text('Solo ves las fotos que ${friend.name} comparte con sus amigos.',
                style: TextStyle(fontSize: 13, color: p.inkMuted)),
            if (_nextPage > 1) FriendRoutines(friend: friend),
          ],
        ],
      ),
    );
  }

  Widget _sessionCard(FriendSession item) {
    final p = context.palette;
    final muted = TextStyle(fontSize: 14, color: p.inkMuted);
    final totalSets = item.session.exercises.fold<int>(0, (sum, e) => sum + e.sets.length);
    final photos = item.photoIds.length;

    return MetalSurface(
      metal: Metal.steel,
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      onTap: () => Navigator.of(context).push(MaterialPageRoute(
        builder: (_) => FriendSessionScreen(friend: widget.friend, sessionId: item.session.id, title: item.title),
      )),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(item.title, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: p.ink)),
                    Text('${formatDate(item.session.startedAt)}, ${_setsText(totalSets)}', style: muted),
                  ],
                ),
              ),
              if (photos > 0) ...[
                Icon(Icons.photo_outlined, size: 16, color: p.inkMuted, semanticLabel: 'Tiene fotos'),
                const SizedBox(width: 4),
                Text(photos == 1 ? '1 foto' : '$photos fotos', style: muted),
              ],
              Icon(Icons.chevron_right, color: p.inkMuted),
            ],
          ),
          for (final ex in item.session.exercises.take(2)) ...[
            const SizedBox(height: 8),
            Text(ex.displayName(), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: p.ink)),
            Text(_exerciseLine(ex), style: muted),
          ],
        ],
      ),
    );
  }
}
