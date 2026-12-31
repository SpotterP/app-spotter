import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/auth_provider.dart';
import '../services/http_client.dart';
import '../services/progress_service.dart';
import '../services/usage_tracker.dart';
import '../widgets/session_tile.dart';
import '../widgets/state_view.dart';
import '../widgets/chrome_scaffold.dart';

// Todos mis entrenamientos, el más reciente primero. Se piden de 20 en 20: al llegar al final salen más
class MySessionsScreen extends StatefulWidget {
  const MySessionsScreen({super.key});

  static const perPage = 20;

  @override
  State<MySessionsScreen> createState() => _MySessionsScreenState();
}

class _MySessionsScreenState extends State<MySessionsScreen> {
  late final _pager = SessionsPager(context.read<AuthProvider>(), limit: MySessionsScreen.perPage);
  final _scroll = ScrollController();

  Map<String, String> _workoutNames = {};
  bool _loading = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    UsageTracker.instance.screen('Mis entrenos');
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
    if (_loading || !_pager.hasMore) return;
    final auth = context.read<AuthProvider>();
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      // Los nombres de las rutinas solo hace falta pedirlos una vez
      if (_workoutNames.isEmpty) _workoutNames = await ProgressService.workoutNames(auth);
      await _pager.loadNext();
    } on ApiException catch (e) {
      _error = e.message;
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
    final sessions = _pager.sessions;

    return ChromeScaffold(
      appBar: AppBar(title: const Text('Mis entrenos')),
      body: ListView(
        controller: _scroll,
        padding: const EdgeInsets.all(16),
        children: [
          for (final session in sessions)
            SessionTile(session: session, workoutNames: _workoutNames, allSessions: sessions),
          if (_loading)
            const Padding(
              padding: EdgeInsets.all(16),
              child: Center(child: CircularProgressIndicator()),
            ),
          if (_error != null)
            Center(child: StateView.error(message: _error, onRetry: _loadMore)),
          if (!_loading && _error == null && sessions.isEmpty)
            const Center(
              child: StateView.empty(
                title: 'Todavía no has hecho ningún entrenamiento',
                message: '¡Anímate a empezar uno!',
              ),
            ),
        ],
      ),
    );
  }
}
