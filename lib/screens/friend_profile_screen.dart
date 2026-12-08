import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/friend.dart';
import '../models/friend_session.dart';
import '../models/progress.dart';
import '../providers/auth_provider.dart';
import '../services/friend_service.dart';
import '../services/http_client.dart';
import 'friend_session_screen.dart';

// El perfil de una amiga: sus entrenamientos, el más reciente primero. Solo se mira, no se cambia nada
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

  @override
  Widget build(BuildContext context) {
    final username = widget.friend.username;

    return Scaffold(
      appBar: AppBar(title: Text(widget.friend.name)),
      body: ListView(
        controller: _scroll,
        padding: const EdgeInsets.all(16),
        children: [
          if (username != null) ...[
            Text('@$username'),
            const SizedBox(height: 12),
          ],
          for (final item in _sessions)
            Card(
              child: ListTile(
                title: Text(item.title),
                subtitle: Text(formatDate(item.session.startedAt)),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (item.photoIds.isNotEmpty)
                      const Icon(Icons.photo_outlined, size: 18, semanticLabel: 'Tiene fotos'),
                    const Icon(Icons.chevron_right),
                  ],
                ),
                onTap: () => Navigator.of(context).push(MaterialPageRoute(
                  builder: (_) => FriendSessionScreen(friend: widget.friend, sessionId: item.session.id, title: item.title),
                )),
              ),
            ),
          if (_loading)
            const Padding(
              padding: EdgeInsets.all(16),
              child: Center(child: CircularProgressIndicator()),
            ),
          if (_error != null) ...[
            Text(_error!,
                textAlign: TextAlign.center,
                style: TextStyle(color: Theme.of(context).colorScheme.error)),
            TextButton(onPressed: _loadMore, child: const Text('Reintentar')),
          ],
          if (_gone)
            Text('Ya no puedes ver el perfil de ${widget.friend.name}: no sois amigas.'),
          if (!_loading && !_gone && _error == null && _sessions.isEmpty)
            Text('${widget.friend.name} todavía no ha hecho ningún entrenamiento.'),
        ],
      ),
    );
  }
}
