import 'package:flutter/material.dart';
import 'package:form_builder_validators/form_builder_validators.dart';
import 'package:provider/provider.dart';
import 'package:skeletonizer/skeletonizer.dart';

import '../models/workout.dart';
import '../providers/auth_provider.dart';
import '../services/http_client.dart';
import '../services/usage_tracker.dart';
import '../services/workout_service.dart';
import '../utils/supersets.dart';
import '../widgets/chrome_scaffold.dart';
import '../widgets/kit/kit.dart';
import '../widgets/plan/exercise_options.dart';
import '../widgets/plan/exercise_row.dart';
import '../widgets/plan/routine_overview.dart';
import '../widgets/routine_dialogs.dart';
import 'exercise_picker_screen.dart';

// Ejercicios de mentira. Solo sirven para dibujar el esqueleto mientras llega la rutina de verdad.
// Cada uno lleva un id distinto porque la lista usa el id como key
final _fakeRows = [
  WorkoutExercise(exercise: Exercise(id: 'fake-1', name: 'Nombre del ejercicio'), sets: 3, reps: 10),
  WorkoutExercise(exercise: Exercise(id: 'fake-2', name: 'Nombre del ejercicio'), sets: 3, reps: 10),
];

// Una rutina: sus músculos, qué días se hace y sus ejercicios. Los días se guardan al tocarlos; el
// nombre y los ejercicios, con "Guardar cambios". Al pulsar "Empezar" la pantalla se cierra y
// devuelve la rutina para que la empiece quien la abrió.
class RoutineEditScreen extends StatefulWidget {
  final String workoutId;

  const RoutineEditScreen({super.key, required this.workoutId});

  @override
  State<RoutineEditScreen> createState() => _RoutineEditScreenState();
}

class _RoutineEditScreenState extends State<RoutineEditScreen> {
  // Sirve para comprobar las reglas del formulario (de momento, que el nombre no esté vacío)
  final _formKey = GlobalKey<FormState>();

  // Controla el texto del campo del nombre
  final _nameController = TextEditingController();

  // Ejercicios de la rutina. El orden de esta lista es el orden de la rutina
  List<WorkoutExercise> _rows = [];
  List<String> _days = [];
  // El nombre y los ejercicios tal como están guardados, para saber si hay cambios
  String _savedName = '';
  String _savedRows = '';

  bool _loading = true;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    UsageTracker.instance.screen('Editar rutina');
    _nameController.addListener(() => setState(() {}));
    _load();
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  static String _snapshot(List<WorkoutExercise> rows) => [for (final r in rows) '${r.exercise.id}:${r.sets}:${r.reps}:${r.supersetGroup}'].join(',');

  bool get _dirty => !_loading && (_nameController.text.trim() != _savedName || _snapshot(_rows) != _savedRows);

  // La rutina con lo que se está viendo
  Workout get _current => Workout(id: widget.workoutId, name: _nameController.text.trim(), days: _days, exercises: _rows);

  // Al abrir la pantalla pedimos la rutina a la API
  Future<void> _load() async {
    final auth = context.read<AuthProvider>();

    try {
      final workout = await WorkoutService.myWorkout(auth, widget.workoutId);
      if (!mounted) return;

      setState(() {
        _savedName = workout.name;
        _savedRows = _snapshot(workout.exercises);
        _rows = [...workout.exercises];
        _days = workout.days;
        _loading = false;
        _nameController.text = workout.name;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.message;
        _loading = false;
      });
    }
  }

  // Abre el selector de ejercicios (con buscador y categorías). Le pasamos los que ya están en la
  // rutina para que salgan marcados. Al elegir uno se añade al final con 3 series de 10 por defecto.
  Future<void> _addExercise() async {
    final chosen = await showExercisePicker(context, selectedIds: _rows.map((r) => r.exercise.id).toSet());

    if (chosen != null && mounted) {
      setState(() => _rows.add(WorkoutExercise(exercise: chosen, sets: 3, reps: 10)));
      showNotice(context, '${chosen.displayName()}, añadido');
    }
  }

  // Cambia el orden al arrastrar un ejercicio de oldIndex a newIndex
  void _reorder(int oldIndex, int newIndex) {
    // Flutter cuenta newIndex antes de sacar el ejercicio, así que hay que restar 1 al bajar
    if (newIndex > oldIndex) newIndex -= 1;

    setState(() {
      final item = _rows.removeAt(oldIndex);
      _rows.insert(newIndex, item);
      renumberSupersets(_rows);
    });
  }

  // Quita un ejercicio; "Deshacer" lo devuelve a su sitio y con las superseries como estaban
  void _remove(WorkoutExercise row) {
    final index = _rows.indexOf(row);
    if (index < 0) return;
    final groups = {for (final r in _rows) r: r.supersetGroup};

    setState(() {
      _rows.removeAt(index);
      renumberSupersets(_rows);
    });
    showNotice(context, '${row.exercise.displayName()}, quitado', icon: Icons.delete_outline_rounded, onUndo: () {
      if (!mounted || _rows.contains(row)) return;
      setState(() {
        _rows.insert(index.clamp(0, _rows.length), row);
        for (final r in _rows) {
          if (groups.containsKey(r)) r.supersetGroup = groups[r];
        }
        renumberSupersets(_rows);
      });
    });
  }

  void _openOptions(WorkoutExercise row) {
    showExerciseOptions(
      context,
      row: row,
      rows: () => _rows,
      onChanged: (change) => setState(change),
      onRemove: () => _remove(row),
    );
  }

  // Pone o quita un día (PUT con los días). Se ve en el acto y, si falla, vuelve atrás
  Future<void> _toggleDay(String day) async {
    final auth = context.read<AuthProvider>();
    final before = _days;
    final days = before.contains(day) ? before.where((d) => d != day).toList() : [...before, day];
    setState(() {
      _days = days;
      _error = null;
    });

    try {
      // El nombre guardado, no el que se esté escribiendo
      await WorkoutService.updateMyWorkoutDays(auth, Workout(id: widget.workoutId, name: _savedName, days: before, exercises: const []), days);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _days = before;
        _error = e.message;
      });
    }
  }

  // Guarda la rutina (PUT /users/me/workouts/:id) con el nombre, los ejercicios y su orden
  Future<void> _save() async {
    // Si el nombre no vale, el campo dice qué falta y no se guarda nada
    if (!_formKey.currentState!.validate()) return;

    final name = _nameController.text.trim();
    final snapshot = _snapshot(_rows);

    final auth = context.read<AuthProvider>();
    setState(() {
      _saving = true;
      _error = null;
    });

    try {
      await WorkoutService.updateMyWorkout(auth, widget.workoutId, name, _rows);
      if (!mounted) return;
      _savedName = name;
      _savedRows = snapshot;
      showNotice(context, 'Rutina guardada');
    } on ApiException catch (e) {
      if (!mounted) return;
      _error = e.message;
    }

    if (!mounted) return;
    setState(() => _saving = false);
  }

  Future<void> _delete() async {
    final auth = context.read<AuthProvider>();
    final navigator = Navigator.of(context);
    if (!await confirmDeleteRoutine(context, Workout(id: widget.workoutId, name: _savedName, days: _days, exercises: _rows)) || !mounted) return;

    try {
      await WorkoutService.deleteMyWorkout(auth, widget.workoutId);
      if (mounted) navigator.pop();
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    // Mientras carga se pintan los ejercicios de mentira, y Skeletonizer deja la pantalla como esqueleto
    final rows = _loading ? _fakeRows : _rows;
    final links = supersetLinks([for (final r in rows) r.supersetGroup]);

    return ChromeScaffold(
      body: SafeArea(
        child: Skeletonizer(
          enabled: _loading,
          child: Form(
            key: _formKey,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
              children: [
                _header(context),
                if (_error != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
                  ),
                const SizedBox(height: 12),
                RoutineSummary(workout: Workout(id: widget.workoutId, name: '', days: _days, exercises: rows)),
                RoutineDaysPicker(days: _days, onToggle: _loading ? (_) {} : _toggleDay),
                const SectionTitle('Ejercicios'),
                if (rows.isEmpty) const Text('Esta rutina no tiene ejercicios. Añade el primero.'),
                // Lista que se puede reordenar manteniendo pulsado. Va dentro de otra lista, por eso
                // shrinkWrap (ocupa solo lo que necesita) y sin scroll propio
                ReorderableListView(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  buildDefaultDragHandles: false,
                  // onReorder está marcado como obsoleto en las versiones más nuevas de Flutter (se sustituye por
                  // onReorderItem), pero onReorderItem no existe en las anteriores y la app no compilaría en ellas
                  // ignore: deprecated_member_use
                  onReorder: _reorder,
                  children: [
                    for (var i = 0; i < rows.length; i++)
                      ReorderableDelayedDragStartListener(
                        key: ValueKey(rows[i].exercise.id),
                        index: i,
                        child: SwipeToDelete(
                          key: ValueKey('swipe-${rows[i].exercise.id}'),
                          enabled: !_loading,
                          radius: 16,
                          label: 'Quitar',
                          onDelete: () => _remove(rows[i]),
                          child: RoutineExerciseRow(row: rows[i], linked: links[i], linkedAbove: i > 0 && links[i - 1], onTap: () => _openOptions(rows[i])),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 14),
                MetalButton(label: 'Añadir ejercicio', icon: Icons.add, onPressed: _loading ? null : _addExercise),
                // Un solo botón de oro: guardar si hay cambios; si no, empezar
                if (_dirty || _saving) ...[
                  const SizedBox(height: 10),
                  MetalButton(label: _saving ? 'Guardando…' : 'Guardar cambios', kind: MetalButtonKind.gold, onPressed: _saving ? null : _save),
                ] else if (!_loading && _rows.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  MetalButton(label: 'Empezar', icon: Icons.play_arrow_rounded, kind: MetalButtonKind.gold, onPressed: () => Navigator.of(context).pop(_current)),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  // Atrás, el nombre (se cambia escribiendo encima) y borrar la rutina.
  // La flecha y el nombre van centrados entre sí (antes la ← de Material y el título
  // quedaban a distintas alturas)
  Widget _header(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        const BackButton(),
        const SizedBox(width: 4),
        Expanded(
          child: Semantics(
            label: 'Nombre de la rutina',
            child: TextFormField(
              controller: _nameController,
              style: displayStyle(context, size: 26),
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(isDense: true, filled: false, border: InputBorder.none, hintText: 'Nombre'),
              validator: FormBuilderValidators.required(errorText: 'Escribe el nombre de la rutina'),
            ),
          ),
        ),
        IconButton(tooltip: 'Borrar la rutina', onPressed: _loading ? null : _delete, icon: const Icon(Icons.delete_outline_rounded)),
      ],
    );
  }
}
