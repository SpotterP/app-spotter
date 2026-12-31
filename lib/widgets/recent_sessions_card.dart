import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/progress.dart';
import '../providers/auth_provider.dart';
import '../screens/my_sessions_screen.dart';
import '../services/http_client.dart';
import '../services/progress_service.dart';
import 'chrome_card.dart';
import 'session_tile.dart';

// "Mis entrenos" en el Perfil: los tres últimos y un botón para verlos todos
class RecentSessionsCard extends StatefulWidget {
  // Cambia cada vez que se vuelve al Perfil, para pedirlos otra vez (puede haber un entreno nuevo)
  final int reload;

  const RecentSessionsCard({super.key, this.reload = 0});

  @override
  State<RecentSessionsCard> createState() => _RecentSessionsCardState();
}

class _RecentSessionsCardState extends State<RecentSessionsCard> {
  static const _shown = 3;

  // null mientras cargan
  List<TrainingSession>? _sessions;
  Map<String, String> _workoutNames = {};
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(RecentSessionsCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.reload != widget.reload) _load();
  }

  Future<void> _load() async {
    final auth = context.read<AuthProvider>();

    try {
      final pager = SessionsPager(auth, limit: MySessionsScreen.perPage);
      await pager.loadNext();
      // Sin entrenamientos no hace falta pedir los nombres de las rutinas
      final names = pager.sessions.isEmpty
          ? <String, String>{}
          : await ProgressService.workoutNames(auth);
      if (!mounted) return;
      setState(() {
        _sessions = pager.sessions;
        _workoutNames = names;
        _error = null;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _error = e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final sessions = _sessions;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text('Mis entrenos', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
        const SizedBox(height: 8),
        if (_error != null) ...[
          Text('No se han podido cargar tus entrenos: $_error',
              style: TextStyle(color: scheme.error)),
          TextButton(onPressed: _load, child: const Text('Reintentar')),
        ] else if (sessions == null)
          const Center(child: CircularProgressIndicator())
        else if (sessions.isEmpty)
          Text('Todavía no has hecho ningún entrenamiento. ¡Anímate a empezar uno!',
              style: TextStyle(color: scheme.onSurfaceVariant))
        else ...[
          for (final session in sessions.take(_shown))
            SessionTile(session: session, workoutNames: _workoutNames, allSessions: sessions),
          if (sessions.length > _shown)
            TextButton(
                onPressed: () => Navigator.of(context)
                    .push(MaterialPageRoute(builder: (_) => const MySessionsScreen())),
                child: const Text('Ver todos mis entrenos')),
        ],
      ],
    );
  }
}
