import 'dart:async';

import 'package:flutter/material.dart';
import 'package:infinite_scroll_pagination/infinite_scroll_pagination.dart';
import 'package:provider/provider.dart';
import 'package:skeletonizer/skeletonizer.dart';

import '../models/progress.dart';
import '../models/workout.dart';
import '../providers/auth_provider.dart';
import '../services/progress_service.dart';
import '../services/usage_tracker.dart';
import '../services/workout_service.dart';
import '../theme/app_palette.dart';
import '../widgets/chrome_scaffold.dart';
import '../widgets/exercise_media.dart';
import '../widgets/kit/kit.dart';
import '../widgets/plan/how_to.dart';
import '../widgets/plan/routine_thumb.dart';
import 'exercise_photo_sheet.dart';

// Ejercicio de mentira. Solo sirve para dibujar el esqueleto mientras llega la primera página
final _fakeExercise = Exercise(id: '', name: 'Nombre del ejercicio', category: 'CORE');

// Las categorías del catálogo: clave de la API y nombre en español
const _categories = [
  ('LEGS', 'Pierna'),
  ('BACK', 'Espalda'),
  ('CHEST', 'Pecho'),
  ('SHOULDERS', 'Hombros'),
  ('ARMS', 'Brazos'),
  ('CORE', 'Core'),
  ('CARDIO', 'Cardio'),
];

// El selector como hoja: devuelve el ejercicio elegido
Future<Exercise?> showExercisePicker(BuildContext context, {Set<String> selectedIds = const {}}) {
  return showKitSheet<Exercise>(
    context,
    title: 'Añadir ejercicio',
    scrollable: false,
    builder: (sheet) => SizedBox(
      height: MediaQuery.sizeOf(sheet).height * 0.72,
      child: ExercisePickerBody(selectedIds: selectedIds, onPick: (exercise) => Navigator.of(sheet).pop(exercise)),
    ),
  );
}

// El selector a pantalla completa (lo usa el entrenamiento): al elegir un ejercicio se cierra y lo devuelve
class ExercisePickerScreen extends StatelessWidget {
  final Set<String> selectedIds;

  const ExercisePickerScreen({super.key, this.selectedIds = const {}});

  @override
  Widget build(BuildContext context) {
    return ChromeScaffold(
      appBar: AppBar(title: const Text('Añadir ejercicio')),
      body: ExercisePickerBody(selectedIds: selectedIds, padding: const EdgeInsets.all(16), onPick: (exercise) => Navigator.of(context).pop(exercise)),
    );
  }
}

// El selector de ejercicios del catálogo: buscador, músculos, lo último que se ha hecho y unos cuantos
// resultados con "Ver más". Solo de lectura, salvo crear un ejercicio propio con una foto.
class ExercisePickerBody extends StatefulWidget {
  // Ids de los ejercicios que ya están en la rutina: se enseñan marcados y no se pueden elegir
  final Set<String> selectedIds;
  final ValueChanged<Exercise> onPick;
  final EdgeInsets padding;

  const ExercisePickerBody({super.key, required this.selectedIds, required this.onPick, this.padding = EdgeInsets.zero});

  @override
  State<ExercisePickerBody> createState() => _ExercisePickerBodyState();
}

class _ExercisePickerBodyState extends State<ExercisePickerBody> {
  Timer? _debounce;

  String _search = '';
  // null = todas las categorías
  String? _category;

  // Si la API dijo que hay otra página después de la última que pedimos
  bool _hasNextPage = true;

  // Cada búsqueda nueva sube este número. Así, si una respuesta antigua llega tarde,
  // no cambia el dato _hasNextPage de la búsqueda actual
  int _requestId = 0;

  // Las búsquedas sin resultados, para las estadísticas de uso: la que falta por apuntar y la última apuntada
  Timer? _notFoundTimer;
  String? _notFound;
  String? _lastNotFound;

  // El paquete infinite_scroll_pagination se encarga del scroll: vigila cuándo se llega al final,
  // pide la página siguiente y guarda las páginas. Nosotros solo le decimos qué página toca pedir
  // y cómo pedirla. Si llega una respuesta de una petición que se canceló con refresh(), el paquete
  // la descarta él solo.
  late final _pagingController = PagingController<int, Exercise>(
    // Qué página pedir ahora: la siguiente, o ninguna si la API ya dijo que no hay más
    getNextPageKey: (state) => _hasNextPage ? state.nextIntPageKey : null,
    fetchPage: _fetchPage,
  );

  // Cuántos resultados se enseñan; "Ver más" suma otros tantos
  static const _step = 8;
  int _shown = _step;
  // Lo último que se ha hecho, con su marca. Sale sin buscar ni elegir músculo
  List<({Exercise exercise, String last})> _recent = [];

  @override
  void initState() {
    super.initState();
    UsageTracker.instance.screen('Añadir ejercicio');
    _pagingController.fetchNextPage();
    _loadRecent();
  }

  // Los ejercicios de los últimos entrenos. Los datos completos (grupo, imagen) salen de las rutinas;
  // si algo falla simplemente no hay este apartado
  Future<void> _loadRecent() async {
    final auth = context.read<AuthProvider>();
    try {
      final sessions = (await ProgressService.sessionsPage(auth, limit: 20)).sessions;
      if (sessions.isEmpty) return;
      final known = {for (final w in await WorkoutService.myWorkouts(auth)) for (final e in w.exercises) e.exercise.id: e.exercise};
      final found = <String, ({Exercise exercise, String last})>{};
      for (final session in sessions) {
        for (final done in session.exercises) {
          final exercise = known[done.id];
          if (exercise == null || done.sets.isEmpty || found.containsKey(done.id)) continue;
          final set = done.sets.last;
          final mark = set.weight > 0 ? '${formatWeight(set.weight)} kg × ${set.reps}' : '${set.reps} reps';
          found[done.id] = (exercise: exercise, last: 'La última vez, $mark');
        }
      }
      if (mounted) setState(() => _recent = found.values.take(6).toList());
    } catch (_) {}
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _notFoundTimer?.cancel();
    // Si se cierra el selector antes de los 2 segundos, la búsqueda cuenta igual
    _sendNotFound();
    _pagingController.dispose();
    super.dispose();
  }

  // Pide una página del catálogo a la API (GET /exercises) con la búsqueda y la categoría actuales
  Future<List<Exercise>> _fetchPage(int page) async {
    final auth = context.read<AuthProvider>();
    final requestId = _requestId;

    final result = await WorkoutService.exercises(auth, page: page, search: _search, category: _category);

    // Si mientras tanto se empezó otra búsqueda, esta respuesta ya no vale y no toca _hasNextPage
    if (requestId == _requestId) {
      _hasNextPage = result.hasNextPage;
      // Con una categoría elegida no se apunta: el ejercicio puede estar en otra
      if (page == 1 && result.exercises.isEmpty && _search.isNotEmpty && _category == null) _waitNotFound();
    }

    return result.exercises;
  }

  // Espera 2 segundos sin que se escriba nada más, para apuntar "hip thrust" y no "hip th"
  void _waitNotFound() {
    if (!mounted) return;
    _notFound = _search;
    _notFoundTimer?.cancel();
    _notFoundTimer = Timer(const Duration(seconds: 2), _sendNotFound);
  }

  void _sendNotFound() {
    final search = _notFound;
    _notFound = null;
    // La misma búsqueda seguida (por ejemplo, al quitar una categoría) no se apunta otra vez
    if (search == null || search == _lastNotFound) return;
    _lastNotFound = search;
    UsageTracker.instance.exerciseNotFound(search);
  }

  // Empieza una búsqueda nueva: vuelve a la primera página y deja de esperar a las respuestas anteriores
  void _restart() {
    _requestId++;
    _hasNextPage = true;
    _shown = _step;
    _pagingController.refresh();
    _pagingController.fetchNextPage();
  }

  // Abre la hoja de la foto: la cámara o la galería, las propuestas y, al confirmar, el ejercicio
  // propio creado. Si se guarda, se cierra el selector y se devuelve, como si se hubiera elegido
  // del catálogo. Si se cancela o falla, el selector sigue abierto y no se crea nada
  Future<void> _createFromPhoto() async {
    final created = await showExerciseFromPhoto(context);

    if (created != null && mounted) widget.onPick(created);
  }

  // Busca cuando el usuario deja de escribir, para no llamar a la API con cada letra
  void _onSearchChanged(String text) {
    _debounce?.cancel();
    _notFoundTimer?.cancel();
    _notFound = null;
    _debounce = Timer(const Duration(milliseconds: 400), () {
      setState(() => _search = text.trim());
      _restart();
    });
  }

  // Filtra por categoría. Si se vuelve a pulsar la que ya estaba elegida, se quita el filtro
  void _selectCategory(String? category) {
    setState(() => _category = category);
    _restart();
  }

  // Enseña unos cuantos más, pidiendo otra página si hace falta
  void _showMore(int loaded) {
    setState(() => _shown += _step);
    if (_shown > loaded && _hasNextPage) _pagingController.fetchNextPage();
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: widget.padding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            onChanged: _onSearchChanged,
            decoration: InputDecoration(
              hintText: 'Buscar ejercicio por nombre',
              prefixIcon: const Icon(Icons.search),
              filled: true,
              fillColor: context.palette.bg,
              border: _searchBorder(context),
              enabledBorder: _searchBorder(context),
            ),
          ),
          const SizedBox(height: 10),
          // Las categorías van en una fila que se desliza hacia los lados
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final (key, label) in _categories)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(label),
                      selected: _category == key,
                      // Píldoras con la letra de la app (el tema no le pone familia a las fichas)
                      shape: const StadiumBorder(),
                      labelStyle: Theme.of(context).textTheme.labelLarge,
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
                      materialTapTargetSize: MaterialTapTargetSize.padded,
                      onSelected: (_) => _selectCategory(_category == key ? null : key),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          MetalButton(label: 'Crear ejercicio con una foto', icon: Icons.photo_camera_outlined, onPressed: _createFromPhoto),
          const SizedBox(height: 6),
          PagingListener(
            controller: _pagingController,
            builder: (context, state, fetchNextPage) => _results(context, state),
          ),
        ],
      ),
    );
  }

  // El hueco redondeado del buscador
  OutlineInputBorder _searchBorder(BuildContext context) =>
      OutlineInputBorder(borderRadius: BorderRadius.circular(20), borderSide: BorderSide(color: context.palette.borderStrong.withValues(alpha: 0.4)));

  // Sin buscar ni elegir músculo, lo último que se ha hecho (o unos pocos para empezar); si no, los
  // resultados de unos pocos en unos pocos. El texto de los errores y de "sin resultados" es nuestro
  Widget _results(BuildContext context, PagingState<int, Exercise> state) {
    final free = _search.isEmpty && _category == null;
    final items = [for (final page in state.pages) ...page];
    final error = state.error;
    final muted = TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant);
    final danger = TextStyle(color: Theme.of(context).colorScheme.error);

    if (free && _recent.isNotEmpty) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SectionTitle('Lo último que has hecho'),
          for (final recent in _recent) _row(recent.exercise, recent.last),
          _hint(muted),
        ],
      );
    }

    // Mientras llega la primera página se pintan 6 ejercicios de mentira, como esqueleto
    if (items.isEmpty && error == null && (state.isLoading || state.pages.isEmpty)) {
      return Skeletonizer(child: Column(children: [for (var i = 0; i < 6; i++) _row(_fakeExercise, null)]));
    }
    if (items.isEmpty && error != null) {
      return Column(
        children: [
          const SizedBox(height: 20),
          Text('$error', textAlign: TextAlign.center, style: danger),
          MetalButton(label: 'Reintentar', kind: MetalButtonKind.text, onPressed: _restart),
        ],
      );
    }
    if (items.isEmpty) {
      return const Padding(padding: EdgeInsets.only(top: 26), child: Text('No hay ejercicios con esos filtros', textAlign: TextAlign.center));
    }

    final shown = items.take(free ? 6 : _shown).toList();
    // _hasNextPage y no state.hasNextPage: el paquete no lo apaga hasta que se le pide otra página
    final more = !free && (items.length > shown.length || _hasNextPage);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (free) const SectionTitle('Para empezar'),
        for (final exercise in shown) _row(exercise, null),
        if (free) _hint(muted),
        // Si falla al pedir más, se enseña el error y al tocarlo se reintenta
        if (!free && error != null)
          KitRow(title: '$error', subtitle: 'Toca para reintentar', onTap: _pagingController.fetchNextPage, last: true)
        else if (state.isLoading && !free)
          const Padding(padding: EdgeInsets.all(14), child: Center(child: CircularProgressIndicator()))
        else if (more) ...[
          const SizedBox(height: 12),
          MetalButton(label: 'Ver más', onPressed: () => _showMore(items.length)),
        ],
      ],
    );
  }

  Widget _hint(TextStyle style) => Padding(
        padding: const EdgeInsets.only(top: 14),
        child: Text('Elige un músculo o busca por nombre para ver todos.', textAlign: TextAlign.center, style: style),
      );

  // Un ejercicio: su imagen (o la figura con lo que trabaja), el nombre, su grupo y el +
  Widget _row(Exercise exercise, String? last) {
    final added = widget.selectedIds.contains(exercise.id);
    final group = groupLabel(exercise);

    return Semantics(
      enabled: !added,
      child: KitRow(
        key: Key('exercise-${exercise.id}'),
        leading: exercise.hasMedia || exercise.category.isEmpty
            ? ExerciseThumbnail(exercise: exercise, size: 54)
            : RoutineThumb(workout: Workout(id: '', name: '', days: const [], exercises: [WorkoutExercise(exercise: exercise, sets: 1, reps: 1)])),
        title: exercise.displayName(),
        subtitle: last == null ? group : '$group. $last',
        // Los que ya están en la rutina salen con un check y no se pueden volver a elegir
        trailing: added
            ? const Icon(Icons.check)
            : Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Abre la ficha con la imagen. En la lista no se carga ninguna, para no gastar datos
                  IconButton(icon: const Icon(Icons.info_outline), tooltip: 'Ver cómo se hace', onPressed: () => _openSheet(exercise)),
                  const Icon(Icons.add),
                ],
              ),
        onTap: added ? null : () => widget.onPick(exercise),
      ),
    );
  }

  // La ficha del ejercicio, con el botón para añadirlo
  Future<void> _openSheet(Exercise exercise) async {
    final add = await showHowTo(context, exercise, action: 'Añadir a la rutina');
    if (add && mounted) widget.onPick(exercise);
  }
}
