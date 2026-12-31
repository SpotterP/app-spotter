import 'package:flutter/material.dart';
import 'package:form_builder_validators/form_builder_validators.dart';
import 'package:provider/provider.dart';
import 'package:skeletonizer/skeletonizer.dart';

import '../models/body_muscles.dart';
import '../models/workout.dart';
import '../providers/auth_provider.dart';
import '../services/http_client.dart';
import '../services/usage_tracker.dart';
import '../services/workout_service.dart';
import '../theme/app_palette.dart';
import '../widgets/chrome_card.dart';
import '../widgets/chrome_scaffold.dart';
import '../utils/supersets.dart';
import '../widgets/body_figure.dart';
import '../widgets/plan_routine_card.dart';
import '../widgets/superset_mark.dart';
import 'exercise_picker_screen.dart';

// Ejercicios de mentira. Solo sirven para dibujar el esqueleto mientras llega la rutina de verdad.
// Cada uno lleva un id distinto porque la lista usa el id como key
final _fakeRows = [
  WorkoutExercise(exercise: Exercise(id: 'fake-1', name: 'Nombre del ejercicio'), sets: 3, reps: 10),
  WorkoutExercise(exercise: Exercise(id: 'fake-2', name: 'Nombre del ejercicio'), sets: 3, reps: 10),
];

// Pantalla para editar una rutina: cambiar el nombre, añadir ejercicios del catálogo,
// elegir sus series y repeticiones, cambiar su orden arrastrando, quitarlos y guardar.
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

  bool _loading = true;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    UsageTracker.instance.screen('Editar rutina');
    _load();
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  // Al abrir la pantalla pedimos la rutina a la API
  Future<void> _load() async {
    final auth = context.read<AuthProvider>();

    try {
      final workout = await WorkoutService.myWorkout(auth, widget.workoutId);
      if (!mounted) return;

      setState(() {
        _nameController.text = workout.name;
        _rows = workout.exercises;
        _loading = false;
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
    final chosen = await Navigator.of(context).push<Exercise>(
      MaterialPageRoute(builder: (_) => ExercisePickerScreen(selectedIds: _rows.map((r) => r.exercise.id).toSet())),
    );

    if (chosen != null) {
      setState(() => _rows.add(WorkoutExercise(exercise: chosen, sets: 3, reps: 10)));
    }
  }

  // Cambia el orden al arrastrar un ejercicio de oldIndex a newIndex
  void _reorder(int oldIndex, int newIndex) {
    // Flutter cuenta newIndex antes de sacar el ejercicio, así que hay que restar 1 al bajar
    if (newIndex > oldIndex) newIndex -= 1;

    setState(() {
      final item = _rows.removeAt(oldIndex);
      _rows.insert(newIndex, item);
      _renumber();
    });
  }

  // Rehace los números de las superseries: solo siguen juntos los que están seguidos
  void _renumber([List<bool>? links]) {
    final groups = supersetGroups(links ?? supersetLinks([for (final r in _rows) r.supersetGroup]));
    for (var i = 0; i < _rows.length; i++) {
      _rows[i].supersetGroup = groups[i];
    }
  }

  // Une o separa un ejercicio del siguiente
  void _toggleSuperset(int index) {
    final links = supersetLinks([for (final r in _rows) r.supersetGroup]);
    links[index] = !links[index];
    setState(() => _renumber(links));
  }

  // Guarda la rutina (PUT /users/me/workouts/:id) con el nombre, los ejercicios y su orden
  Future<void> _save() async {
    // Si el nombre no vale, el campo dice qué falta y no se guarda nada
    if (!_formKey.currentState!.validate()) return;

    final name = _nameController.text.trim();

    final auth = context.read<AuthProvider>();
    setState(() {
      _saving = true;
      _error = null;
    });

    try {
      await WorkoutService.updateMyWorkout(auth, widget.workoutId, name, _rows);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Rutina guardada')));
    } on ApiException catch (e) {
      if (!mounted) return;
      _error = e.message;
    }

    if (!mounted) return;
    setState(() => _saving = false);
  }

  @override
  Widget build(BuildContext context) {
    // Mientras carga se pintan los ejercicios de mentira, y Skeletonizer deja la pantalla como esqueleto
    final rows = _loading ? _fakeRows : _rows;

    return ChromeScaffold(
      appBar: AppBar(title: const Text('Editar rutina')),
      body: Skeletonizer(
        enabled: _loading,
        child: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 16),
                  child: Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
                ),
              TextFormField(
                controller: _nameController,
                decoration: const InputDecoration(labelText: 'Nombre', border: OutlineInputBorder()),
                validator: FormBuilderValidators.required(errorText: 'Escribe el nombre de la rutina'),
              ),
              const SizedBox(height: 12),
              Text(
                'Arrastra desde el asa de la izquierda para reordenar. Enlaza ejercicios para hacer una superserie (máximo 4).',
                style: TextStyle(fontSize: 13, color: Theme.of(context).colorScheme.onSurfaceVariant),
              ),
              const SizedBox(height: 12),
              if (!_loading && rows.isNotEmpty) ...[
                _buildMusclesCard(context, rows),
                const SizedBox(height: 12),
              ],
              if (rows.isEmpty) const Text('Esta rutina no tiene ejercicios. Añade el primero.'),
              // Lista que se puede reordenar arrastrando. Va dentro de otra lista, por eso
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
                  for (var i = 0; i < rows.length; i++) _buildRow(context, rows[i], i),
                ],
              ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: _addExercise,
                icon: const Icon(Icons.add),
                label: const Text('Añadir ejercicio'),
              ),
              const SizedBox(height: 24),
              FilledButton(
                onPressed: _saving ? null : _save,
                child: Text(_saving ? 'Guardando…' : 'Guardar cambios'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // Figura en grande de los músculos que trabaja la rutina, actualizada al vuelo
  Widget _buildMusclesCard(BuildContext context, List<WorkoutExercise> rows) {
    final scheme = Theme.of(context).colorScheme;
    final groups = {for (final r in rows) if (r.exercise.category.trim().isNotEmpty) r.exercise.category.trim().toUpperCase()};
    final levels = muscleLevels({for (final g in groups) g: 3});
    final hasLitMuscles = levels.values.any((v) => v > 0);
    final muscles = routineMuscles(Workout(id: widget.workoutId, name: _nameController.text, days: const [], exercises: rows));

    return ChromeCard(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Músculos que trabaja', style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: scheme.onSurfaceVariant)),
            const SizedBox(height: 10),
            Center(child: BodyFigure(levels: levels, maxWidth: 110, showLabels: true)),
            if (muscles.isNotEmpty) ...[
              const SizedBox(height: 10),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [for (final m in muscles) Chip(visualDensity: VisualDensity.compact, label: Text(m, style: const TextStyle(fontSize: 12)))],
              ),
            ],
            if (!hasLitMuscles && groups.contains('CARDIO'))
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text('Rutina de cardio (no marca un grupo muscular concreto).', style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant)),
              ),
          ],
        ),
      ),
    );
  }

  // Un ejercicio de la rutina: asa para arrastrar, nombre, botón de quitar y series y repeticiones.
  // La key tiene que ser única para que Flutter sepa qué ejercicio se ha movido
  Widget _buildRow(BuildContext context, WorkoutExercise row, int index) {
    final links = supersetLinks([for (final r in _loading ? _fakeRows : _rows) r.supersetGroup]);
    final linked = links[index];
    final accent = context.palette.accent;

    return ChromeCard(
      key: ValueKey(row.exercise.id),
      // Los ejercicios de una superserie van con el tinte del acento de la chapa
      tint: row.supersetGroup != null ? accent.withValues(alpha: 0.06) : null,
      borderColor: row.supersetGroup != null ? accent.withValues(alpha: 0.45) : null,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
        child: Column(
          children: [
            if (row.supersetGroup != null) Align(alignment: Alignment.centerLeft, child: SupersetMark(group: row.supersetGroup!)),
            Row(
              children: [
                ReorderableDragStartListener(index: index, child: const Icon(Icons.drag_indicator)),
                const SizedBox(width: 12),
                Expanded(child: Text(row.exercise.displayName(), style: const TextStyle(fontWeight: FontWeight.bold))),
                IconButton(
                  icon: const Icon(Icons.close),
                  tooltip: 'Quitar',
                  onPressed: () => setState(() {
                    _rows.removeAt(index);
                    _renumber();
                  }),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(child: _buildCounter('Series', row.sets, (value) => setState(() => row.sets = value))),
                const SizedBox(width: 16),
                Expanded(child: _buildCounter('Reps', row.reps, (value) => setState(() => row.reps = value))),
              ],
            ),
            if (!_loading && (linked || canLinkSuperset(links, index)))
              TextButton.icon(
                onPressed: () => _toggleSuperset(index),
                icon: Icon(linked ? Icons.link_off : Icons.link),
                label: Text(linked ? 'Separar del siguiente' : 'Superserie con el siguiente'),
              ),
          ],
        ),
      ),
    );
  }

  // Un contador en forma de píldora con botones - y +, y su etiqueta encima. El mínimo es 1, que es lo que acepta la API
  Widget _buildCounter(String label, int value, void Function(int) onChanged) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.onSurfaceVariant)),
        const SizedBox(height: 4),
        Container(
          decoration: ShapeDecoration(shape: StadiumBorder(side: BorderSide(color: Theme.of(context).dividerColor))),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              IconButton(icon: const Icon(Icons.remove), onPressed: value > 1 ? () => onChanged(value - 1) : null),
              Text('$value', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
              IconButton(icon: const Icon(Icons.add), onPressed: () => onChanged(value + 1)),
            ],
          ),
        ),
      ],
    );
  }
}
