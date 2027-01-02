import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:skeletonizer/skeletonizer.dart';

import '../models/progress.dart';
import '../providers/auth_provider.dart';
import '../services/http_client.dart';
import '../services/progress_service.dart';
import '../services/socket_service.dart';
import '../services/training_draft_store.dart';
import '../theme/app_palette.dart';
import '../utils/month_weeks.dart';
import '../widgets/chrome_scaffold.dart';
import '../widgets/kit/kit.dart';
import '../widgets/progress/body_tab.dart';
import '../widgets/progress/history_tab.dart';
import '../widgets/progress/measures_tab.dart';
import '../widgets/progress/strength_tab.dart';
import '../widgets/state_view.dart';
import 'training_session_screen.dart';

// Las secciones de Progreso
enum ProgressSection {
  fuerza('Fuerza'),
  cuerpo('Cuerpo'),
  medidas('Medidas'),
  historial('Historial');

  final String label;
  const ProgressSection(this.label);
}

// Pestaña "Progreso": fuerza, cuerpo, medidas e historial, cada dato en un solo sitio
class ProgressScreen extends StatefulWidget {
  const ProgressScreen({super.key});

  @override
  State<ProgressScreen> createState() => _ProgressScreenState();
}

class _ProgressScreenState extends State<ProgressScreen> {
  Progress? _progress;
  ProgressSummary? _summary;
  List<TrainingSession> _sessions = [];
  // Nombre de cada rutina por su id, para enseñar la rutina de cada entrenamiento
  Map<String, String> _workoutNames = {};
  String? _error;
  ProgressSection _section = ProgressSection.fuerza;
  // Cambia en cada carga para que las pestañas vuelvan a pedir lo suyo
  int _loads = 0;

  // Historial paginado: pide las páginas al backend y las junta sin repetir ni perder sesiones
  SessionsPager? _pager;
  // true mientras se trae la página siguiente (para no pedirla dos veces a la vez)
  bool _loadingMore = false;
  // Error al traer más entrenamientos: se enseña junto al botón, sin tirar la lista que ya hay
  String? _loadMoreError;

  // Conexión en tiempo real: avisa cuando se guarda un entrenamiento nuevo
  final _socket = SocketService();

  @override
  void initState() {
    super.initState();
    _startRealtime();
  }

  @override
  void dispose() {
    // Al cerrar sesión se quita la pantalla principal y con ella esta pantalla: cerramos la conexión
    _socket.disconnect();
    super.dispose();
  }

  // Carga los datos y despues abre la conexion en tiempo real.
  // Esperamos a la primera carga porque si el token habia caducado, aqui se renueva
  // y asi el socket se conecta ya con un token que vale.
  Future<void> _startRealtime() async {
    final auth = context.read<AuthProvider>();

    await _load();
    if (!mounted) return;

    // Cuando llega un entrenamiento nuevo, volvemos a pedir el resumen y la lista
    _socket.connect(() => auth.token, _load);
  }

  // Pide el resumen, la primera página de entrenamientos y los nombres de las rutinas a la vez
  Future<void> _load() async {
    final auth = context.read<AuthProvider>();

    // Cada carga vuelve a empezar por la primera página: si refrescamos (o llega un entrenamiento
    // nuevo), la lista no puede quedarse a medias con lo que había antes
    final pager = SessionsPager(auth);

    try {
      final results = await Future.wait([
        ProgressService.progress(auth),
        pager.loadNext(),
        ProgressService.workoutNames(auth),
      ]);
      if (!mounted) return;

      setState(() {
        _progress = results[0] as Progress;
        _loads++;
        _pager = pager;
        _sessions = pager.sessions;
        _workoutNames = results[2] as Map<String, String>;
        _loadingMore = false;
        _loadMoreError = null;
        _error = null;
      });
      _loadSummary();
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _loadingMore = false;
        _error = e.message;
      });
    }
  }

  // Pide el resumen (racha, semana y volumen semanal) para la cabecera sin bloquear la carga principal
  Future<void> _loadSummary() async {
    final auth = context.read<AuthProvider>();
    try {
      final summary = await ProgressService.summary(auth);
      if (mounted) setState(() => _summary = summary);
    } catch (_) {}
  }

  // Trae la página siguiente del historial. Qué página toca lo decide el backend: el paginador
  // usa su "pagination", así que aquí no hay ningún contador de páginas que se pueda desincronizar.
  Future<void> _loadMore() async {
    final pager = _pager;
    if (pager == null || _loadingMore || !pager.hasMore) return;

    setState(() {
      _loadingMore = true;
      _loadMoreError = null;
    });

    try {
      await pager.loadNext();
      // Si mientras tanto la pantalla se ha recargado, esta página ya no vale para la lista nueva
      if (!mounted || !identical(_pager, pager)) return;

      setState(() {
        _sessions = pager.sessions;
        _loadingMore = false;
      });
    } on ApiException catch (e) {
      if (!mounted || !identical(_pager, pager)) return;
      setState(() {
        _loadMoreError = e.message;
        _loadingMore = false;
      });
    }
  }

  // Empieza un entrenamiento vacío; si hay uno a medias, lo continúa en vez de pisarlo
  Future<void> _startWorkout() async {
    final userId = context.read<AuthProvider>().user?.id;
    final draft = userId == null ? null : await TrainingDraftStore.load(userId);
    if (!mounted) return;

    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => TrainingSessionScreen(draft: draft)));
  }

  @override
  Widget build(BuildContext context) {
    final progress = _progress;

    return ChromeScaffold(
      body: SafeArea(
        bottom: false,
        child: _error != null
            ? Center(child: Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: StateView.error(message: _error, onRetry: _load)))
            : RefreshIndicator(
                onRefresh: _load,
                child: ListView(
                  // Margen inferior amplio para que la última fila nunca quede tapada por la barra inferior
                  padding: EdgeInsets.fromLTRB(16, 16, 16, 96 + MediaQuery.paddingOf(context).bottom),
                  children: [
                    _header(context, progress),
                    const SizedBox(height: 16),
                    PillSelector<ProgressSection>(
                      options: [for (final section in ProgressSection.values) PillOption(section, section.label)],
                      value: _section,
                      onChanged: (section) => setState(() => _section = section),
                      semanticLabel: 'Qué quieres ver',
                    ),
                    const SizedBox(height: 20),
                    // Mientras cargan se pinta un esqueleto
                    if (progress == null)
                      const Skeletonizer(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Cargando tu progreso'),
                            SizedBox(height: 16),
                            Text('Nombre del ejercicio'),
                            SizedBox(height: 16),
                            Text('Nombre del ejercicio'),
                          ],
                        ),
                      )
                    else
                      KeyedSubtree(key: ValueKey(_section), child: _body(progress)),
                  ],
                ),
              ),
      ),
    );
  }

  Widget _header(BuildContext context, Progress? progress) {
    final total = progress?.totalSessions ?? 0;
    final days = [...?progress?.trainedDays]..sort();
    final first = days.isEmpty ? null : DateTime.tryParse(days.first);
    final count = total == 1 ? '1 entreno' : '$total entrenos';
    final line = progress == null
        ? ''
        : total == 0
            ? 'Todavía sin entrenos'
            : first == null
                ? count
                : '$count desde el ${first.day} de ${monthNames[first.month - 1]}';

    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(line, style: TextStyle(color: context.palette.inkMuted)),
              const SizedBox(height: 4),
              Semantics(header: true, child: FittedBox(fit: BoxFit.scaleDown, child: Text('Tu progreso', style: displayStyle(context)))),
            ],
          ),
        ),
        IconButton(icon: const Icon(Icons.refresh_rounded), tooltip: 'Actualizar', onPressed: _load),
      ],
    );
  }

  Widget _body(Progress progress) {
    return switch (_section) {
      ProgressSection.fuerza => StrengthTab(
          progress: progress,
          summary: _summary,
          sessions: _sessions,
          workoutNames: _workoutNames,
          reload: _loads,
          onStart: _startWorkout,
        ),
      ProgressSection.cuerpo => BodyTab(refreshKey: progress, sessions: _sessions),
      ProgressSection.medidas => const MeasuresTab(),
      ProgressSection.historial => HistoryTab(
          sessions: _sessions,
          workoutNames: _workoutNames,
          hasMore: _pager?.hasMore ?? false,
          loadingMore: _loadingMore,
          loadError: _loadMoreError,
          onLoadMore: _loadMore,
          onStart: _startWorkout,
        ),
    };
  }
}
