import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:skeletonizer/skeletonizer.dart';

import '../models/workout.dart';
import '../providers/auth_provider.dart';
import '../services/http_client.dart';
import '../screens/routine_edit_screen.dart';
import '../screens/template_picker_screen.dart';
import '../services/workout_service.dart';
import 'routine_dialogs.dart';
import 'tactile_press.dart';

// Rutinas de mentira. Solo sirven para dibujar el esqueleto mientras llegan las de verdad
final _fakeWorkouts = List.filled(3, Workout(id: '', name: 'Nombre de la rutina', days: [], exercises: []));

// Las rutinas del usuario, dentro de la pestaña Entrenar: empezar una, crearla, copiarla de una plantilla,
// editarla o borrarla. Las que tocan hoy salen las primeras.
class RoutinesSection extends StatefulWidget {
  // Se llama al pulsar "Empezar rutina"
  final ValueChanged<Workout> onStart;
  // Al cambiar este número se vuelven a pedir las rutinas (por ejemplo, al volver a la pestaña)
  final int reload;

  const RoutinesSection({super.key, required this.onStart, this.reload = 0});

  @override
  State<RoutinesSection> createState() => _RoutinesSectionState();
}

class _RoutinesSectionState extends State<RoutinesSection> {
  // null mientras se cargan las rutinas
  List<Workout>? _workouts;
  String? _error;
  bool _creating = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(RoutinesSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.reload != widget.reload) _load();
  }

  // Pide las rutinas a la API (GET /users/me/workouts)
  Future<void> _load() async {
    final auth = context.read<AuthProvider>();

    try {
      final workouts = await WorkoutService.myWorkouts(auth);
      if (!mounted) return;
      setState(() {
        _workouts = workouts;
        _error = null;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _error = e.message);
    }
  }

  // Pide el nombre, crea la rutina (POST /users/me/workouts) y recarga la lista
  Future<void> _create() async {
    final name = await askRoutineName(context);
    if (name == null || !mounted) return;

    final auth = context.read<AuthProvider>();
    setState(() => _creating = true);

    try {
      await WorkoutService.createMyWorkout(auth, name);
      await _load();
    } on ApiException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    }

    if (!mounted) return;
    setState(() => _creating = false);
  }

  // Abre las plantillas de rutina. Si el usuario copia una, vuelve con la rutina nueva: se avisa y se recarga la lista
  Future<void> _fromTemplate() async {
    final workout = await Navigator.of(context).push<Workout>(MaterialPageRoute(builder: (_) => const TemplatePickerScreen()));

    if (workout == null || !mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('«${workout.name}» copiada a tus rutinas')));
    await _load();
  }

  // Pide confirmación y, si el usuario acepta, borra la rutina (DELETE /users/me/workouts/:id)
  Future<void> _delete(Workout workout) async {
    final confirmed = await confirmDeleteRoutine(context, workout);

    if (!confirmed || !mounted) return;

    final auth = context.read<AuthProvider>();

    try {
      await WorkoutService.deleteMyWorkout(auth, workout.id);
      await _load();
    } on ApiException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  // Abre la pantalla de edición y, al volver, recarga la lista por si se ha cambiado algo
  Future<void> _open(Workout workout) async {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => RoutineEditScreen(workoutId: workout.id)));
    _load();
  }

  // Una rutina: su nombre, sus ejercicios y el botón para empezarla. Al tocarla se edita.
  // El feedback táctil va dentro de la tarjeta: TactilePress sin callbacks no le roba el tap
  // al InkWell que ya abre la edición
  Widget _card(Workout workout, bool today) {
    final scheme = Theme.of(context).colorScheme;
    final names = workout.exercises.map((e) => e.exercise.displayName()).join(', ');

    return TactilePress(
      child: Card(
        margin: const EdgeInsets.only(bottom: 12),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => _open(workout),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 8, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(child: Text(workout.name, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold))),
                    if (today) Text('Hoy toca', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: scheme.primary)),
                    PopupMenuButton<String>(
                      tooltip: 'Opciones de la rutina',
                      onSelected: (choice) => choice == 'edit' ? _open(workout) : _delete(workout),
                      itemBuilder: (_) => const [
                        PopupMenuItem(value: 'edit', child: Text('Editar')),
                        PopupMenuItem(value: 'delete', child: Text('Borrar')),
                      ],
                    ),
                  ],
                ),
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(names.isEmpty ? 'Sin ejercicios todavía' : names, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(color: scheme.onSurfaceVariant)),
                      const SizedBox(height: 12),
                      FilledButton(onPressed: () => widget.onStart(workout), child: const Text('Empezar rutina')),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final workouts = _workouts;
    // DateTime.weekday va de 1 (lunes) a 7 (domingo), y la lista weekDays empieza en lunes
    final todayKey = weekDays[DateTime.now().weekday - 1].$1;
    final ordered = workouts == null
        ? _fakeWorkouts
        : [...workouts.where((w) => w.days.contains(todayKey)), ...workouts.where((w) => !w.days.contains(todayKey))];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Rutinas', style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            OutlinedButton.icon(onPressed: _creating ? null : _create, icon: const Icon(Icons.add), label: Text(_creating ? 'Creando…' : 'Nueva rutina')),
            // Elegir una rutina ya hecha (full body, empuje...) y copiarla a las propias
            OutlinedButton.icon(onPressed: _fromTemplate, icon: const Icon(Icons.copy_outlined), label: const Text('Desde una plantilla')),
          ],
        ),
        const SizedBox(height: 12),
        if (_error != null) ...[
          Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
          TextButton(onPressed: _load, child: const Text('Reintentar')),
        ],
        // Sin rutinas enseñamos un mensaje en vez de una lista vacía
        if (workouts != null && workouts.isEmpty) const Center(child: Text('Todavía no tienes rutinas. Crea una para empezar.')),
        // Mientras cargan se pintan 3 rutinas de mentira y Skeletonizer las deja como esqueleto
        if (workouts != null || _error == null)
          Skeletonizer(
            enabled: workouts == null,
            child: Column(
              // Cada tarjeta entra con un ligero retardo escalonado (30 ms por índice, tope
              // 180 ms) para que la lista se sienta viva sin marear
              children: [
                for (var i = 0; i < ordered.length; i++)
                  _StaggeredEntrance(index: i, child: _card(ordered[i], ordered[i].days.contains(todayKey))),
              ],
            ),
          ),
      ],
    );
  }
}

// Entrada escalonada de una tarjeta de la lista: fundido y deslizamiento suave (240 ms) que
// arranca con `index * 30 ms`, con tope de 180 ms, para que las tarjetas entren una detrás
// de otra. Con `MediaQuery.disableAnimationsOf` la entrada se salta y se muestra directa.
class _StaggeredEntrance extends StatefulWidget {
  final int index;
  final Widget child;

  const _StaggeredEntrance({required this.index, required this.child});

  @override
  State<_StaggeredEntrance> createState() => _StaggeredEntranceState();
}

class _StaggeredEntranceState extends State<_StaggeredEntrance> with SingleTickerProviderStateMixin {
  static const _duration = Duration(milliseconds: 240);
  static const _stepMs = 30;
  static const _maxDelayMs = 180;

  late final AnimationController _controller;
  late final CurvedAnimation _fade;

  @override
  void initState() {
    super.initState();
    final delayMs = (widget.index * _stepMs).clamp(0, _maxDelayMs);
    final totalMs = _duration.inMilliseconds + delayMs;
    _controller = AnimationController(vsync: this, duration: Duration(milliseconds: totalMs));
    // Cada tarjeta empieza su tramo cuando le toca en el escalón
    _fade = CurvedAnimation(
      parent: _controller,
      curve: Interval(delayMs / totalMs, 1.0, curve: Curves.easeOutCubic),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      // Sin animaciones: la tarjeta se muestra directa
      _controller.stop();
      _controller.value = 1.0;
    } else {
      _controller.forward();
    }
  }

  @override
  void dispose() {
    _fade.dispose();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      key: Key('routine-entrance-${widget.index}'),
      opacity: _fade,
      child: SlideTransition(
        position: Tween<Offset>(begin: const Offset(0, 0.06), end: Offset.zero).animate(_fade),
        child: widget.child,
      ),
    );
  }
}
