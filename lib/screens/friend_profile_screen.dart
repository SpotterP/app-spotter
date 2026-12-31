import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/friend.dart';
import '../models/friend_session.dart';
import '../models/progress.dart';
import '../providers/auth_provider.dart';
import '../services/friend_service.dart';
import '../services/http_client.dart';
import '../services/usage_tracker.dart';
import '../widgets/friend_tile.dart';
import 'compare_screen.dart';
import 'friend_session_screen.dart';
import 'friend_workouts_screen.dart';

import '../widgets/chrome_card.dart';
import '../widgets/chrome_scaffold.dart';
// El perfil de una amiga: cabecera con nombre, @usuario, total de entrenos, botón Comparar conmigo
// y Sus entrenos con fotos y mejores series. Solo se mira, no se cambia nada.
class FriendProfileScreen extends StatefulWidget {
  final Friend friend;

  const FriendProfileScreen({super.key, required this.friend});

  @override
  State<FriendProfileScreen> createState() => _FriendProfileScreenState();
}

class _FriendProfileScreenState extends State<FriendProfileScreen> {
  final _scroll = ScrollController();
  final _sessions = <FriendSession>[];

  int _nextPage = 1;
  bool _hasMore = true;
  bool _loading = false;
  // La API contesta 404 cuando ya no son amigas
  bool _gone = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    UsageTracker.instance.screen('Perfil de un amigo');
    _scroll.addListener(_onScroll);
    _loadMore();
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  // Cerca del final se pide la página siguiente. Tras un error se espera a que se pulse Reintentar
  void _onScroll() {
    if (_error == null && _scroll.position.extentAfter < 300) _loadMore();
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

    if (!mounted) return;
    setState(() => _loading = false);

    // En una pantalla alta la primera página puede no llenarla: sin scroll no habría forma de pedir más
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _scroll.hasClients) _onScroll();
    });
  }

  // Mejor serie de un ejercicio por peso (y a igualdad, más repeticiones)
  static SessionSet? _bestSet(SessionExercise ex) {
    SessionSet? best;
    for (final s in ex.sets) {
      if (best == null || s.weight > best.weight || (s.weight == best.weight && s.reps > best.reps)) best = s;
    }
    return best;
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final username = widget.friend.username;
    final countText = _sessions.length == 1 ? '1 entreno' : '${_sessions.length} entrenos';
    final subtitle = username != null ? '@$username · $countText' : countText;

    return ChromeScaffold(
      appBar: AppBar(title: Text(widget.friend.name)),
      body: ListView(
        controller: _scroll,
        padding: const EdgeInsets.all(16),
        children: [
          ChromeCard(
            margin: EdgeInsets.zero,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  // El mismo Hero que la ficha en la lista: el avatar vuela de una a otra
                  widget.friend.id.isEmpty
                      ? FriendAvatar(name: widget.friend.name)
                      : Hero(tag: 'friend-avatar-${widget.friend.id}', child: FriendAvatar(name: widget.friend.name)),
                  const SizedBox(height: 10),
                  Text(widget.friend.name, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 2),
                  Text(subtitle, style: TextStyle(color: scheme.onSurfaceVariant)),
                  if (!_gone) ...[
                    const SizedBox(height: 12),
                    FilledButton(
                      onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute(builder: (_) => CompareScreen(friend: widget.friend)),
                      ),
                      child: const Text('Comparar conmigo'),
                    ),
                    const SizedBox(height: 8),
                    // Sus rutinas: verlas y copiarlas a las mías
                    OutlinedButton.icon(
                      onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute(builder: (_) => FriendWorkoutsScreen(friend: widget.friend)),
                      ),
                      icon: const Icon(Icons.fitness_center_outlined),
                      label: const Text('Sus rutinas'),
                    ),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: 20),
          if (!_gone) ...[
            const Text('Sus entrenos', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
          ],
          for (final item in _sessions) _sessionCard(context, item),
          if (_loading)
            const Padding(
              padding: EdgeInsets.all(16),
              child: Center(child: CircularProgressIndicator()),
            ),
          if (_error != null) ...[
            Text(_error!, textAlign: TextAlign.center, style: TextStyle(color: scheme.error)),
            TextButton(onPressed: _loadMore, child: const Text('Reintentar')),
          ],
          if (_gone) Text('Ya no puedes ver el perfil de ${widget.friend.name}: no sois amigas.'),
          if (!_loading && !_gone && _error == null && _sessions.isEmpty)
            Text('${widget.friend.name} todavía no ha hecho ningún entrenamiento.'),
          if (!_gone) ...[
            const SizedBox(height: 12),
            Text(
              'Solo ves las fotos que ${widget.friend.name} comparte con sus amigos.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
            ),
          ],
        ],
      ),
    );
  }

  Widget _sessionCard(BuildContext context, FriendSession item) {
    final scheme = Theme.of(context).colorScheme;
    final totalSets = item.session.exercises.fold<int>(0, (sum, e) => sum + e.sets.length);
    final preview = item.session.exercises.take(2).toList();

    return ChromeCard(
      margin: const EdgeInsets.only(bottom: 10),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => Navigator.of(context).push(MaterialPageRoute(
          builder: (_) => FriendSessionScreen(friend: widget.friend, sessionId: item.session.id, title: item.title),
        )),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(item.title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                        Text(
                          '${formatDate(item.session.startedAt)} · $totalSets series',
                          style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
                        ),
                      ],
                    ),
                  ),
                  if (item.photoIds.isNotEmpty) ...[
                    const Icon(Icons.photo_outlined, size: 16, semanticLabel: 'Tiene fotos'),
                    const SizedBox(width: 4),
                    Text(
                      '${item.photoIds.length} ${item.photoIds.length == 1 ? 'foto' : 'fotos'}',
                      style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
                    ),
                  ],
                  const Icon(Icons.chevron_right),
                ],
              ),
              if (preview.isNotEmpty) ...[
                const SizedBox(height: 8),
                for (final ex in preview)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Row(
                      children: [
                        Expanded(child: Text(ex.displayName(), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13))),
                        const SizedBox(width: 8),
                        Text(
                          _exerciseLine(ex),
                          style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
                        ),
                      ],
                    ),
                  ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  static String _exerciseLine(SessionExercise ex) {
    final best = _bestSet(ex);
    final setsLabel = ex.sets.length == 1 ? '1 serie' : '${ex.sets.length} series';
    return best == null ? setsLabel : '$setsLabel · mejor ${formatWeight(best.weight)} kg × ${best.reps}';
  }
}
