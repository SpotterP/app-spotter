import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/friend.dart';
import '../models/friend_session.dart';
import '../providers/auth_provider.dart';
import '../services/friend_service.dart';
import '../services/http_client.dart';
import '../services/usage_tracker.dart';
import '../theme/app_palette.dart';
import '../widgets/chrome_scaffold.dart';
import '../widgets/kit/kit.dart';
import '../widgets/session_detail_exercise.dart';
import '../widgets/session_detail_stats.dart';

// Un entrenamiento de un amigo, contado como los míos: la mancuerna de ese día, las fotos que
// comparte y sus ejercicios con las series. Solo se mira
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
        borderRadius: BorderRadius.circular(18),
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

  List<Widget> _content(FriendSession item) => [
        Text(sessionDateLine(item.session), style: TextStyle(fontSize: 14, color: context.palette.inkMuted)),
        const SizedBox(height: 12),
        SessionDetailStats(session: item.session),
        const SizedBox(height: 14),
        if (_images.isNotEmpty) ...[
          const SectionTitle('Sus fotos'),
          Wrap(spacing: 8, runSpacing: 8, children: [for (final image in _images.values) _photo(image)]),
        ],
        const SectionTitle('Lo que hizo'),
        SessionDetailExercises(session: item.session),
      ];

  @override
  Widget build(BuildContext context) {
    final session = _session;

    return ChromeScaffold(
      appBar: AppBar(title: Text(widget.title, maxLines: 1, softWrap: false, overflow: TextOverflow.fade, style: displayStyle(context, size: 24))),
      body: ListView(
        padding: EdgeInsets.fromLTRB(16, 4, 16, 32 + MediaQuery.paddingOf(context).bottom),
        children: [
          Text('Entreno de ${widget.friend.name}', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Text(_error!, style: TextStyle(color: context.palette.danger)),
            )
          else if (session == null)
            const Padding(padding: EdgeInsets.all(24), child: Center(child: CircularProgressIndicator()))
          else
            ..._content(session),
        ],
      ),
    );
  }
}
