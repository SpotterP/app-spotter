import 'dart:async';

import 'package:flutter/material.dart';
import 'package:infinite_scroll_pagination/infinite_scroll_pagination.dart';
import 'package:provider/provider.dart';
import 'package:skeletonizer/skeletonizer.dart';

import '../models/workout.dart';
import '../providers/auth_provider.dart';
import '../services/usage_tracker.dart';
import '../services/workout_service.dart';
import 'exercise_photo_sheet.dart';
import '../widgets/exercise_media.dart';
import '../widgets/chrome_scaffold.dart';

// Ejercicio de mentira. Solo sirve para dibujar el esqueleto mientras llega la primera página
final _fakeExercise = Exercise(id: '', name: 'Nombre del ejercicio', category: 'CORE');

// Las categorías del catálogo en el orden del mockup: clave de la API y nombre en español
const _categories = [
  ('LEGS', 'Pierna'),
  ('BACK', 'Espalda'),
  ('CHEST', 'Pecho'),
  ('SHOULDERS', 'Hombros'),
  ('ARMS', 'Brazos'),
  ('CORE', 'Core'),
  ('CARDIO', 'Cardio'),
];

// Nombre en español de una categoría. Si no la conocemos, enseñamos la clave tal cual
String _categoryLabel(String key) {
  for (final (k, label) in _categories) {
    if (k == key) return label;
  }
  return key;
}

// Selector de ejercicios del catálogo. Se abre desde la rutina o el entrenamiento y, al elegir un
// ejercicio, se cierra y lo devuelve. Tiene buscador, filtro por categoría y carga más ejercicios
// al llegar al final de la lista. Es solo de lectura: no se puede crear, editar ni borrar ejercicios.
class ExercisePickerScreen extends StatefulWidget {
  // Ids de los ejercicios que ya están en la rutina: se enseñan marcados y no se pueden elegir
  final Set<String> selectedIds;

  const ExercisePickerScreen({super.key, this.selectedIds = const {}});

  @override
  State<ExercisePickerScreen> createState() => _ExercisePickerScreenState();
}

class _ExercisePickerScreenState extends State<ExercisePickerScreen> {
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

  @override
  void initState() {
    super.initState();
    UsageTracker.instance.screen('Añadir ejercicio');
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
    _pagingController.refresh();
  }

  // Abre la hoja de la foto: la cámara o la galería, las propuestas y, al confirmar, el ejercicio
  // propio creado. Si se guarda, se cierra el selector y se devuelve, como si se hubiera elegido
  // del catálogo. Si se cancela o falla, el selector sigue abierto y no se crea nada
  Future<void> _createFromPhoto() async {
    final created = await showExerciseFromPhoto(context);

    if (created != null && mounted) Navigator.of(context).pop(created);
  }

  // Busca cuando el usuario deja de escribir, para no llamar a la API con cada letra
  void _onSearchChanged(String text) {
    _debounce?.cancel();
    _notFoundTimer?.cancel();
    _notFound = null;
    _debounce = Timer(const Duration(milliseconds: 400), () {
      _search = text.trim();
      _restart();
    });
  }

  // Filtra por categoría. Si se vuelve a pulsar la que ya estaba elegida, se quita el filtro
  void _selectCategory(String? category) {
    setState(() => _category = category);
    _restart();
  }

  @override
  Widget build(BuildContext context) {
    return ChromeScaffold(
      appBar: AppBar(title: const Text('Añadir ejercicio')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
            child: TextField(
              onChanged: _onSearchChanged,
              decoration: const InputDecoration(
                hintText: 'Buscar ejercicio',
                prefixIcon: Icon(Icons.search),
                border: OutlineInputBorder(),
              ),
            ),
          ),
          // El botón claro para crear un ejercicio propio a partir de una foto
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: _createFromPhoto,
                icon: const Icon(Icons.photo_camera),
                label: const Text('Crear ejercicio con una foto'),
              ),
            ),
          ),
          // Las categorías van en una fila que se desliza hacia los lados
          SizedBox(
            height: 48,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              children: [
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(label: const Text('Todos'), selected: _category == null, onSelected: (_) => _selectCategory(null)),
                ),
                for (final (key, label) in _categories)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(label),
                      selected: _category == key,
                      onSelected: (_) => _selectCategory(_category == key ? null : key),
                    ),
                  ),
              ],
            ),
          ),
          Expanded(child: _buildList()),
        ],
      ),
    );
  }

  // La lista de ejercicios. El paquete pinta la rueda de carga del final; nosotros ponemos el
  // esqueleto de la primera página y los textos en español de "sin resultados" y de los errores
  Widget _buildList() {
    return PagingListener(
      controller: _pagingController,
      builder: (context, state, fetchNextPage) => PagedListView<int, Exercise>(
        state: state,
        fetchNextPage: fetchNextPage,
        builderDelegate: PagedChildBuilderDelegate<Exercise>(
          itemBuilder: (context, exercise, index) => _buildTile(exercise),
          // Mientras llega la primera página se pintan 6 ejercicios de mentira, y Skeletonizer los deja como esqueleto
          firstPageProgressIndicatorBuilder: (_) => Skeletonizer(
            child: Column(children: [for (var i = 0; i < 6; i++) _buildTile(_fakeExercise)]),
          ),
          noItemsFoundIndicatorBuilder: (_) => const Center(child: Text('No hay ejercicios con esos filtros')),
          firstPageErrorIndicatorBuilder: (_, error) => Center(child: Text('$error', style: TextStyle(color: Theme.of(context).colorScheme.error))),
          // Si falla al cargar más, se enseña el error al final de la lista y al tocarlo se reintenta
          newPageErrorIndicatorBuilder: (_, error) => ListTile(
            title: Text('$error', style: TextStyle(color: Theme.of(context).colorScheme.error)),
            subtitle: const Text('Toca para reintentar'),
            onTap: _pagingController.fetchNextPage,
          ),
        ),
      ),
    );
  }

  // Un ejercicio de la lista (compacta, como en el mockup)
  Widget _buildTile(Exercise exercise) {
    final added = widget.selectedIds.contains(exercise.id);

    return ListTile(
      dense: true,
      visualDensity: VisualDensity.compact,
      leading: ExerciseThumbnail(exercise: exercise),
      title: Text(exercise.displayName()),
      subtitle: Text(_categoryLabel(exercise.category)),
      // Los que ya están en la rutina salen con un check y no se pueden volver a elegir
      enabled: !added,
      trailing: added
          ? const Icon(Icons.check)
          // Abre la ficha con la imagen. En la lista no se carga ninguna, para no gastar datos
          : IconButton(
              icon: const Icon(Icons.info_outline),
              tooltip: 'Ver cómo se hace',
              onPressed: () => _openSheet(exercise),
            ),
      onTap: () => Navigator.of(context).pop(exercise),
    );
  }

  // La ficha del ejercicio: su foto o GIF (se carga aquí, al abrirla) y el botón para añadirlo
  Future<void> _openSheet(Exercise exercise) async {
    final add = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (sheetContext) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ExerciseMedia(exercise: exercise),
              const SizedBox(height: 16),
              Text(exercise.displayName(), style: Theme.of(sheetContext).textTheme.titleLarge),
              Text(_categoryLabel(exercise.category)),
              const SizedBox(height: 16),
              FilledButton(onPressed: () => Navigator.of(sheetContext).pop(true), child: const Text('Añadir a la rutina')),
            ],
          ),
        ),
      ),
    );

    if (add == true && mounted) Navigator.of(context).pop(exercise);
  }
}
