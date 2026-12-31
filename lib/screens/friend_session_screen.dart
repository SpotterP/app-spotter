import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/friend.dart';
import '../models/friend_session.dart';
import '../models/progress.dart';
import '../providers/auth_provider.dart';
import '../services/friend_service.dart';
import '../services/http_client.dart';
import '../services/usage_tracker.dart';
import '../utils/session_stats.dart';
import '../widgets/session_exercises.dart';
import '../widgets/chrome_scaffold.dart';
import '../widgets/kit/kit.dart';

// Un entrenamiento de una amiga: las fotos que comparte y sus ejercicios con las series. Solo se mira
class FriendSessionScreen extends StatefulWidget {
  final Friend friend;
  final String sessionId;
  final String title;

  const FriendSessionScreen({super.key, required this.friend, required this.sessionId, required this.title});

  @override
  State<FriendSessionScreen> createState() => _FriendSessionScreenState();
}

class _FriendSessionScreenState extends State<FriendSessionScreen> {
  FriendSession? _session;
  // Las imágenes, por id de foto
  final _images = <String, Future<List<int>>>{};
  String? _error;

  @override
  void initState() {
    super.initState();
    UsageTracker.instance.screen('Entreno de un amigo');
    _load();
  }

  Future<void> _load() async {
    final auth = context.read<AuthProvider>();

    try {
      final session = await FriendService.session(auth, widget.friend.id, widget.sessionId);
      for (final id in session.photoIds) {
        _images[id] = FriendService.photo(auth, widget.friend.id, widget.sessionId, id);
      }
      if (!mounted) return;
      setState(() => _session = session);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _error = e.status == 404 ? 'Ya no puedes ver este entrenamiento.' : e.message);
    }
  }

  Widget _photo(Future<List<int>> image) => ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: SizedBox(
          width: 160,
          height: 160,
          child: FutureBuilder<List<int>>(
            future: image,
            builder: (_, snapshot) {
              if (snapshot.hasError) return const Icon(Icons.broken_image_outlined);
              if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());

              return Image.memory(Uint8List.fromList(snapshot.data!),
                  fit: BoxFit.cover,
                  semanticLabel: 'Foto de ${widget.friend.name}',
                  errorBuilder: (_, __, ___) => const Icon(Icons.broken_image_outlined));
            },
          ),
        ),
      );

  List<Widget> _content(FriendSession item) {
    final session = item.session;
    final minutes = sessionMinutes(session);

    return [
      Text('${formatDate(session.startedAt)} ${formatTime(session.startedAt)}', style: const TextStyle(fontSize: 16)),
      if (minutes != null) Text('$minutes min'),
      const SizedBox(height: 8),
      Text('Total levantado: ${formatWeight(sessionVolume(session))} kg',
          style: const TextStyle(fontWeight: FontWeight.bold)),
      const SizedBox(height: 16),
      if (_images.isNotEmpty) ...[
        Wrap(spacing: 8, runSpacing: 8, children: [for (final image in _images.values) _photo(image)]),
        const SizedBox(height: 16),
      ],
      SessionExercises(session: session),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final session = _session;

    return ChromeScaffold(
      appBar: AppBar(title: Text(widget.title, maxLines: 1, softWrap: false, overflow: TextOverflow.fade, style: displayStyle(context, size: 24))),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text('De ${widget.friend.name}'),
          const SizedBox(height: 8),
          if (_error != null)
            Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error))
          else if (session == null)
            const Center(child: CircularProgressIndicator())
          else
            ..._content(session),
        ],
      ),
    );
  }
}
