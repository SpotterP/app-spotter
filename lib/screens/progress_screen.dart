import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:skeletonizer/skeletonizer.dart';

import '../models/progress.dart';
import '../providers/auth_provider.dart';
import '../services/http_client.dart';
import '../services/progress_service.dart';
import '../services/socket_service.dart';
import '../services/training_draft_store.dart';
import '../widgets/body_measurements_card.dart';
import '../widgets/body_weight_card.dart';
import '../widgets/bending_nav_indicator.dart';
import '../widgets/exercise_stats_panel.dart';
import '../widgets/muscle_ranks_card.dart';
import '../widgets/muscles_card.dart';
import '../widgets/progress_summary_card.dart';
import '../widgets/session_detail_stats.dart';
import '../widgets/session_tile.dart';
import '../widgets/soreness_card.dart';
import '../widgets/state_view.dart';
import '../widgets/trained_month.dart';
import '../widgets/weekly_bars_card.dart';
import 'achievements_screen.dart';
import 'heart_rate_screen.dart';
import 'progress_photos_screen.dart';
import 'training_session_screen.dart';

// Las cinco secciones de Progreso, en el orden del mockup
enum ProgressSection {
  resumen('Resumen'),
  cuerpo('Cuerpo'),
  fuerza('Fuerza'),
  medidas('Medidas'),
  historial('Historial');

  final String label;
  const ProgressSection(this.label);
}

// Datos de mentira. Solo sirven para dibujar el esqueleto mientras llegan los de verdad
final _fakeProgress = Progress(
  totalSessions: 0,
  trainedDays: [],
  exercises: [
    ProgressExercise(name: 'Nombre del ejercicio', timesDone: 1),
    ProgressExercise(name: 'Nombre del ejercicio', timesDone: 1),
  ],
);
// Tres entrenamientos en días distintos, para que el resumen tenga tres días entrenados
final _fakeSessions = [
  for (var day = 1; day <= 3; day++) TrainingSession(id: 'fake-$day', workoutId: null, startedAt: DateTime(2026, 1, day), exercises: []),
];

// Pestaña "Progreso": el resumen del usuario (entrenamientos, días y ejercicios)
// y la lista de entrenamientos realizados. Al tocar uno se ve su detalle.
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
  // La rutina elegida para filtrar la lista: null son todas, 'free' son los entrenamientos sin rutina
  String? _filter;
  ProgressSection _section = ProgressSection.resumen;
  // Calendario compacto de días entrenados en Progreso > Historial
  late DateTime _calendarMonth = DateTime(DateTime.now().year, DateTime.now().month);
  Set<String> _calendarDays = {};
  // Cambia en cada carga para que la gráfica de semanas vuelva a pedirse
  int _loads = 0;

  // Historial paginado: pide las páginas al backend y las junta sin repetir ni perder sesiones
  SessionsPager? _pager;
  // true mientras se trae la página siguiente (para no pedirla dos veces a la vez)
  bool _loadingMore = false;
  // Error al traer más entrenamientos: se enseña junto al botón, sin tirar la lista que ya hay
  String? _loadMoreError;

  // Claves de la fila de chips y de cada chip, para medir sus centros reales y que el indicador
  // flexionado se alinee con los chips (que no miden todos lo mismo)
  final _sectionRowKey = GlobalKey();
  final _sectionChipKeys = [for (final _ in ProgressSection.values) GlobalKey()];
  double _sectionBarWidth = 0;
  List<double> _sectionAnchors = const [];

  // Buscador de sesiones por fecha o rutina en Progreso > Historial
  final _historySearchController = TextEditingController();
  String _historySearch = '';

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
    _historySearchController.dispose();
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
      _loadCalendar();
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

  // Pide los días entrenados del mes que enseña el calendario compacto de Historial
  Future<void> _loadCalendar() async {
    final auth = context.read<AuthProvider>();
    final month = _calendarMonth;
    try {
      final days = await ProgressService.trainedDays(auth, monthKey(month));
      if (mounted && month == _calendarMonth) setState(() => _calendarDays = days);
    } catch (_) {}
  }

  void _changeCalendarMonth(int delta) {
    setState(() {
      _calendarMonth = DateTime(_calendarMonth.year, _calendarMonth.month + delta);
      _calendarDays = {};
    });
    _loadCalendar();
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

  // Mide los centros de los chips de sección y guarda su posición como fracción del ancho de la
  // fila, para que BendingNavIndicator flexione alrededor del chip activo aunque midan distinto.
  // Solo hace setState si los anchors cambiaron de verdad, para no girar en bucle.
  void _measureSectionBar() {
    final row = _sectionRowKey.currentContext?.findRenderObject();
    if (row is! RenderBox || !row.hasSize || row.size.width <= 0) return;
    final rowOrigin = row.localToGlobal(Offset.zero);
    final centers = <double>[];
    for (final key in _sectionChipKeys) {
      final box = key.currentContext?.findRenderObject();
      if (box is! RenderBox || !box.hasSize) return;
      centers.add(box.localToGlobal(Offset.zero).dx - rowOrigin.dx + box.size.width / 2);
    }
    final anchors = [for (final center in centers) center / row.size.width];
    if (row.size.width == _sectionBarWidth && listEquals(anchors, _sectionAnchors)) return;
    setState(() {
      _sectionBarWidth = row.size.width;
      _sectionAnchors = anchors;
    });
  }

  // Empieza un entrenamiento vacío; si hay uno a medias, lo continúa en vez de pisarlo
  Future<void> _startWorkout() async {
    final userId = context.read<AuthProvider>().user?.id;
    final draft = userId == null ? null : await TrainingDraftStore.load(userId);
    if (!mounted) return;

    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => TrainingSessionScreen(draft: draft)));
  }

  // Clave de filtro de un entrenamiento: su rutina, o 'free' si no tiene
  String _filterKey(TrainingSession session) => session.workoutId ?? 'free';

  @override
  Widget build(BuildContext context) {
    final progress = _progress;
    final loading = progress == null;
    // Con datos de mentira mientras carga, y con los de verdad cuando llegan
    final sessions = loading ? _fakeSessions : _sessions;
    // Las rutinas que aparecen en el historial, para el selector. Si la elegida ya no está, se ven todas
    final filterKeys = {for (final session in sessions) _filterKey(session)}.toList();
    final filter = filterKeys.contains(_filter) ? _filter : null;
    final shown = filter == null ? sessions : sessions.where((s) => _filterKey(s) == filter).toList();
    final userGoal = context.select<AuthProvider, int?>((auth) => auth.user?.weeklyGoal);

    // Tras cada fotograma se re-miden los chips: al cambiar de sección el chip activo crece
    // (lleva check) y el indicador debe seguirle el centro
    WidgetsBinding.instance.addPostFrameCallback((_) => _measureSectionBar());

    final reduceMotion = MediaQuery.disableAnimationsOf(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Progreso'),
        actions: [IconButton(icon: const Icon(Icons.refresh), tooltip: 'Actualizar', onPressed: _load)],
      ),
      body: _error != null
          ? Center(child: Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: StateView.error(message: _error, onRetry: _load)))
          // Mientras cargan se pintan datos de mentira, y Skeletonizer los deja como esqueleto
          : Skeletonizer(
              enabled: loading,
              child: ListView(
                // Margen inferior amplio para que la última fila nunca quede tapada por la barra inferior
                padding: EdgeInsets.fromLTRB(16, 16, 16, 96 + MediaQuery.paddingOf(context).bottom),
                children: [
                  _buildHeader(context, userGoal),
                  const SizedBox(height: 12),
                  _buildSectionBar(context),
                  const SizedBox(height: 16),
                  // Al cambiar de sección el cuerpo entra y sale con un fundido y un pequeño
                  // desplazamiento vertical; con movimiento reducido, salto directo
                  AnimatedSwitcher(
                    key: const ValueKey('progress-section-switcher'),
                    duration: reduceMotion ? Duration.zero : const Duration(milliseconds: 220),
                    switchInCurve: Curves.easeOutCubic,
                    switchOutCurve: Curves.easeInCubic,
                    // Solo entra el cuerpo nuevo: los que salen se van del árbol en el acto (sin
                    // fundido de salida), así dos secciones nunca comparten texto y los tests
                    // de secciones siguen viendo un solo cuerpo durante la transición
                    layoutBuilder: (currentChild, previousChildren) => currentChild ?? const SizedBox.shrink(),
                    transitionBuilder: (child, animation) {
                      if (reduceMotion) return child;
                      return FadeTransition(
                        opacity: animation,
                        child: SlideTransition(
                          position: Tween<Offset>(begin: const Offset(0, 0.04), end: Offset.zero).animate(animation),
                          child: child,
                        ),
                      );
                    },
                    child: _buildSectionBody(
                      context,
                      progress,
                      sessions,
                      userGoal,
                      loading: loading,
                      filterKeys: filterKeys,
                      filter: filter,
                      shown: shown,
                    ),
                  ),
                ],
              ),
            ),
    );
  }

  // Las tres cifras de cabecera: Racha, Semana y Volumen semanal
  Widget _buildHeader(BuildContext context, int? userGoal) {
    final summary = _summary;
    final streak = summary?.weeklyStreak ?? 0;
    final weekDone = summary?.weekSessions ?? 0;
    final weekGoal = summary?.weeklyGoal ?? userGoal ?? 3;
    final weekVolume = (summary != null && summary.weeks.isNotEmpty) ? summary.weeks.last.volume : 0;

    return Row(
      children: [
        Expanded(child: _headerStat(context, 'RACHA', '$streak sem')),
        const SizedBox(width: 8),
        Expanded(child: _headerStat(context, 'SEMANA', '$weekDone de $weekGoal')),
        const SizedBox(width: 8),
        Expanded(child: _headerStat(context, 'VOLUMEN', '${formatThousands(weekVolume)} kg')),
      ],
    );
  }

  Widget _headerStat(BuildContext context, String label, String value) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: scheme.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 10, color: scheme.onSurfaceVariant)),
          const SizedBox(height: 2),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(value, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
          ),
        ],
      ),
    );
  }

  // El cuerpo de la sección activa, con la clave de la sección para que el AnimatedSwitcher
  // detecte el cambio aunque todas las secciones sean un Column
  Widget _buildSectionBody(
    BuildContext context,
    Progress? progress,
    List<TrainingSession> sessions,
    int? userGoal, {
    required bool loading,
    required List<String> filterKeys,
    required String? filter,
    required List<TrainingSession> shown,
  }) {
    return Column(
      key: ValueKey(_section),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_section == ProgressSection.resumen) ..._buildResumen(context, progress, sessions, userGoal),
        if (_section == ProgressSection.cuerpo && progress != null) ...[
          MusclesCard(refreshKey: progress),
          const SizedBox(height: 16),
          SorenessCard(sessions: sessions),
        ],
        if (_section == ProgressSection.fuerza) ...[
          if (progress != null) ...[
            MuscleRanksCard(refreshKey: progress),
            const SizedBox(height: 16),
          ],
          if (progress != null && progress.exercises.any((e) => e.id.isNotEmpty)) ...[
            ExerciseStatsPanel(exercises: progress.exercises.where((e) => e.id.isNotEmpty).toList(), refreshKey: progress),
            const SizedBox(height: 16),
          ],
          _buildSummary(progress ?? _fakeProgress, sessions),
        ],
        if (_section == ProgressSection.medidas && progress != null) ...[
          const BodyWeightCard(),
          const SizedBox(height: 16),
          const BodyMeasurementsCard(),
          const SizedBox(height: 16),
          // Hace falta la cámara y el flash del móvil: en el navegador no sale
          if (!kIsWeb)
            _shortcut(
              icon: Icons.favorite_border,
              title: 'Pulsaciones',
              subtitle: 'Mídelas con el dedo en la cámara',
              onTap: () => _push(const HeartRateScreen()),
            ),
          _photosShortcut(),
        ],
        if (_section == ProgressSection.historial)
          ..._buildHistory(context, loading: loading, sessions: sessions, filterKeys: filterKeys, filter: filter, shown: shown),
      ],
    );
  }

  Widget _buildSectionBar(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            key: _sectionRowKey,
            children: [
              for (var i = 0; i < ProgressSection.values.length; i++) ...[
                if (i > 0) const SizedBox(width: 8),
                ChoiceChip(
                  key: _sectionChipKeys[i],
                  label: Text(ProgressSection.values[i].label),
                  selected: _section == ProgressSection.values[i],
                  onSelected: (_) => setState(() => _section = ProgressSection.values[i]),
                ),
              ],
            ],
          ),
          // La pista flexionada vive debajo de los chips y viaja con ellos dentro del scroll;
          // hasta la primera medición no hay ancho conocido y se omite un fotograma
          if (_sectionBarWidth > 0) ...[
            const SizedBox(height: 2),
            SizedBox(
              width: _sectionBarWidth,
              child: BendingNavIndicator(
                count: ProgressSection.values.length,
                selectedIndex: _section.index,
                anchors: _sectionAnchors,
              ),
            ),
          ],
        ],
      ),
    );
  }

  List<Widget> _buildResumen(BuildContext context, Progress? progress, List<TrainingSession> sessions, int? userGoal) {
    final recent = sessions.take(3).toList();
    return [
      if (progress != null) ...[
        _groupTitle('Resumen y mascota'),
        ProgressSummaryCard(
          key: ValueKey(userGoal),
          refreshKey: progress,
          userId: context.read<AuthProvider>().user?.id,
        ),
        const SizedBox(height: 24),
      ],
      _groupTitle('Cuerpo y músculos'),
      _shortcut(
        icon: Icons.accessibility_new,
        title: 'Recuperación y músculos',
        subtitle: 'Qué está descansado y qué duele',
        onTap: () => setState(() => _section = ProgressSection.cuerpo),
      ),
      _shortcut(
        icon: Icons.straighten,
        title: 'Peso y medidas',
        subtitle: 'Apunta tu peso corporal y tus contornos',
        onTap: () => setState(() => _section = ProgressSection.medidas),
      ),
      const SizedBox(height: 24),
      _groupTitle('Logros y fotos'),
      _shortcut(
        icon: Icons.military_tech,
        title: 'Logros',
        subtitle: 'Tus medallas por pesos clave en cada ejercicio',
        onTap: () => _push(const AchievementsScreen()),
      ),
      _photosShortcut(),
      const SizedBox(height: 24),
      Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          _groupTitle('Últimos entrenos'),
          TextButton(
            onPressed: () => setState(() => _section = ProgressSection.historial),
            child: const Text('Ver historial'),
          ),
        ],
      ),
      if (sessions.isEmpty)
        StateView.empty(
          icon: Icons.calendar_today_outlined,
          title: 'Todavía no has entrenado',
          message: 'Cuando termines un entreno, aparecerá aquí.',
          actionLabel: 'Empezar entreno',
          onAction: _startWorkout,
        )
      else
        for (final session in recent) SessionTile(session: session, workoutNames: _workoutNames, allSessions: _sessions),
    ];
  }

  Widget _groupTitle(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Semantics(header: true, child: Text(text, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold))),
    );
  }

  void _push(Widget screen) => Navigator.of(context).push(MaterialPageRoute(builder: (_) => screen));

  Widget _shortcut({required IconData icon, required String title, required String subtitle, required VoidCallback onTap}) {
    return Card(
      child: ListTile(
        leading: Icon(icon),
        title: Text(title),
        subtitle: Text(subtitle),
        trailing: const Icon(Icons.chevron_right),
        onTap: onTap,
      ),
    );
  }

  Widget _photosShortcut() => _shortcut(
        icon: Icons.photo_library_outlined,
        title: 'Fotos de progreso',
        subtitle: 'Sube tus fotos y mira cómo cambias',
        onTap: () => _push(const ProgressPhotosScreen()),
      );

  static const _monthNames = [
    'Enero',
    'Febrero',
    'Marzo',
    'Abril',
    'Mayo',
    'Junio',
    'Julio',
    'Agosto',
    'Septiembre',
    'Octubre',
    'Noviembre',
    'Diciembre',
  ];

  String _routineNameOf(TrainingSession session) {
    if (session.workoutId == null) return 'Entrenamiento libre';
    return _workoutNames[session.workoutId] ?? 'Rutina borrada';
  }

  String _monthKey(DateTime date) {
    final local = date.toLocal();
    return '${local.year}-${local.month.toString().padLeft(2, '0')}';
  }

  String _monthTitle(DateTime date) {
    final local = date.toLocal();
    return '${_monthNames[local.month - 1]} ${local.year}';
  }

  bool _matchesHistorySearch(TrainingSession session, String query) {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return true;
    final dateText = formatDate(session.startedAt).toLowerCase();
    final monthText = _monthTitle(session.startedAt).toLowerCase();
    final routineText = _routineNameOf(session).toLowerCase();
    return dateText.contains(q) || monthText.contains(q) || routineText.contains(q);
  }

  List<Widget> _buildHistory(
    BuildContext context, {
    required bool loading,
    required List<TrainingSession> sessions,
    required List<String> filterKeys,
    required String? filter,
    required List<TrainingSession> shown,
  }) {
    final query = _historySearch.trim();
    final isSearching = query.isNotEmpty;
    final visible = isSearching ? shown.where((s) => _matchesHistorySearch(s, query)).toList() : shown;

    // Agrupa las sesiones por mes para evitar una lista interminable sin estructura
    final groups = <String, ({String title, List<TrainingSession> items})>{};
    for (final session in visible) {
      final key = _monthKey(session.startedAt);
      groups.putIfAbsent(key, () => (title: _monthTitle(session.startedAt), items: <TrainingSession>[])).items.add(session);
    }
    final groupEntries = groups.entries.toList();

    return [
      TrainedMonth(
        month: _calendarMonth,
        trainedDays: _calendarDays,
        today: DateTime.now(),
        compact: true,
        onPrevious: () => _changeCalendarMonth(-1),
        onNext: () => _changeCalendarMonth(1),
      ),
      const SizedBox(height: 16),
      if (!loading) ...[
        Card(
          clipBehavior: Clip.antiAlias,
          child: ExpansionTile(
            leading: const Icon(Icons.bar_chart),
            title: const Text('Horas y volumen por semana'),
            shape: const Border(),
            children: [WeeklyBarsCard(reload: _loads)],
          ),
        ),
        const SizedBox(height: 16),
      ],
      _groupTitle('Entrenamientos'),
      if (sessions.isEmpty)
        StateView.empty(
          icon: Icons.calendar_today_outlined,
          title: 'Todavía no has entrenado',
          message: 'Cuando termines un entreno, aparecerá aquí.',
          actionLabel: 'Empezar entreno',
          onAction: _startWorkout,
        ),
      if (!loading && filterKeys.length > 1)
        DropdownButton<String?>(
          isExpanded: true,
          value: filter,
          hint: const Text('Rutina'),
          items: [
            const DropdownMenuItem(value: null, child: Text('Todas las rutinas')),
            for (final key in filterKeys)
              DropdownMenuItem(
                value: key,
                child: Text(key == 'free' ? 'Entrenamiento libre' : (_workoutNames[key] ?? 'Rutina borrada')),
              ),
          ],
          onChanged: (value) => setState(() => _filter = value),
        ),
      if (!loading && sessions.isNotEmpty) ...[
        const SizedBox(height: 8),
        TextField(
          key: const ValueKey('history-search'),
          controller: _historySearchController,
          decoration: InputDecoration(
            isDense: true,
            prefixIcon: const Icon(Icons.search, size: 20),
            hintText: 'Buscar por fecha o rutina (ej. 15/12)',
            border: const OutlineInputBorder(),
            suffixIcon: isSearching
                ? IconButton(
                    icon: const Icon(Icons.close, size: 18),
                    tooltip: 'Limpiar búsqueda',
                    onPressed: () {
                      _historySearchController.clear();
                      setState(() => _historySearch = '');
                    },
                  )
                : null,
          ),
          onChanged: (value) => setState(() => _historySearch = value),
        ),
        const SizedBox(height: 10),
      ],
      if (!loading && sessions.isNotEmpty && visible.isEmpty)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Text(
            'No hay entrenamientos que coincidan con «$query»',
            style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant),
          ),
        )
      else
        for (var g = 0; g < groupEntries.length; g++)
          Card(
            margin: const EdgeInsets.only(bottom: 8),
            clipBehavior: Clip.antiAlias,
            child: ExpansionTile(
              key: ValueKey('history-group-${groupEntries[g].key}-$isSearching-${filter ?? 'all'}'),
              initiallyExpanded: isSearching || g == 0,
              shape: const Border(),
              collapsedShape: const Border(),
              title: Text(groupEntries[g].value.title, style: const TextStyle(fontWeight: FontWeight.bold)),
              subtitle: Text(
                groupEntries[g].value.items.length == 1 ? '1 entreno' : '${groupEntries[g].value.items.length} entrenos',
                style: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.onSurfaceVariant),
              ),
              children: [
                for (var i = 0; i < groupEntries[g].value.items.length; i++) ...[
                  if (i > 0) Divider(height: 1, color: Theme.of(context).colorScheme.outlineVariant.withValues(alpha: 0.4)),
                  SessionTile(
                    session: groupEntries[g].value.items[i],
                    workoutNames: _workoutNames,
                    allSessions: _sessions,
                    compact: true,
                  ),
                ],
              ],
            ),
          ),
      if (_pager?.hasMore ?? false) ...[
        const SizedBox(height: 8),
        if (_loadingMore)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 12),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)),
                SizedBox(width: 8),
                Text('Cargando más entrenamientos...'),
              ],
            ),
          )
        else ...[
          if (_loadMoreError != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(
                _loadMoreError!,
                textAlign: TextAlign.center,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ),
          Center(
            child: OutlinedButton(
              onPressed: _loadMore,
              child: Text(_loadMoreError == null ? 'Cargar más entrenamientos' : 'Reintentar'),
            ),
          ),
        ],
      ],
    ];
  }

  // El resumen: número de entrenamientos, días entrenados y ejercicios hechos.
  // El total y los ejercicios vienen tal cual de GET /users/me/progress; los días entrenados
  // se calculan en local con las sesiones ya cargadas, para que el calendario y la lista de
  // abajo digan el mismo día (el backend los agrupa en UTC y una sesión de noche se iba al día
  // anterior). Si hay más páginas sin cargar, los días son los del historial cargado.
  Widget _buildSummary(Progress progress, List<TrainingSession> sessions) {
    final trainedDays = localTrainedDays(sessions);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('${progress.totalSessions}', style: const TextStyle(fontSize: 36, fontWeight: FontWeight.bold)),
            Text('entrenamientos', style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant)),
            const SizedBox(height: 16),
            const Text('Días que has entrenado', style: TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            if (trainedDays.isEmpty) const Text('Ninguno todavía'),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [for (final day in trainedDays) Chip(label: Text(formatDay(day)))],
            ),
            const SizedBox(height: 20),
            const Divider(height: 1),
            const SizedBox(height: 14),
            Padding(
              padding: const EdgeInsets.only(top: 2, bottom: 10),
              child: Text(
                'Ejercicios que has hecho',
                style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold, height: 1.3),
              ),
            ),
            if (progress.exercises.isEmpty) const Text('Ninguno todavía'),
            for (var i = 0; i < progress.exercises.length; i++) ...[
              if (i > 0) Divider(height: 1, color: Theme.of(context).colorScheme.outlineVariant.withValues(alpha: 0.4)),
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Text(
                        progress.exercises[i].displayName(),
                        style: const TextStyle(height: 1.3),
                      ),
                    ),
                    const SizedBox(width: 12),
                    ConstrainedBox(
                      constraints: const BoxConstraints(minWidth: 72),
                      child: Text(
                        progress.exercises[i].timesDone == 1 ? '1 vez' : '${progress.exercises[i].timesDone} veces',
                        textAlign: TextAlign.right,
                        softWrap: false,
                        style: TextStyle(
                          height: 1.3,
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
