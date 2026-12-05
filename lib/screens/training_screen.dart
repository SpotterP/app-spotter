import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/progress.dart';
import '../models/training_draft.dart';
import '../models/workout.dart';
import '../providers/auth_provider.dart';
import '../services/http_client.dart';
import '../services/training_draft_store.dart';
import '../services/workout_service.dart';
import 'training_session_screen.dart';

// Pestaña "Entrenar": un botón de play para empezar un entrenamiento. Al pulsarlo, la app propone
// las rutinas asignadas al día de hoy en el calendario y deja elegir cualquier otra rutina
// o empezar un entrenamiento vacío.
// Si quedó un entrenamiento a medias guardado en el móvil (se cerró la app o no se pudo guardar), arriba se
// ofrece continuarlo o descartarlo.
class TrainingScreen extends StatefulWidget {
  const TrainingScreen({super.key});

  @override
  State<TrainingScreen> createState() => _TrainingScreenState();
}

class _TrainingScreenState extends State<TrainingScreen> {
  // true mientras se piden las rutinas a la API
  bool _loading = false;

  // El entrenamiento que quedó a medias en este móvil, si lo hay
  TrainingDraft? _draft;

  @override
  void initState() {
    super.initState();
    _loadDraft();
  }

  // Mira si hay un entrenamiento a medias de este usuario
  Future<void> _loadDraft() async {
    final userId = context.read<AuthProvider>().user?.id;
    if (userId == null) return;

    final draft = await TrainingDraftStore.load(userId);
    if (mounted) setState(() => _draft = draft);
  }

  // Sigue con el entrenamiento a medias y, al volver, mira de nuevo (si se guardó, ya no está)
  Future<void> _continueDraft() async {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => TrainingSessionScreen(draft: _draft)));
    await _loadDraft();
  }

  // Pide confirmación y, si el usuario acepta, borra el entrenamiento a medias
  Future<void> _discardDraft() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Descartar entrenamiento'),
        content: const Text('Se perderá lo que habías apuntado. ¿Seguro?'),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(false), child: const Text('Volver')),
          TextButton(onPressed: () => Navigator.of(context).pop(true), child: const Text('Descartar')),
        ],
      ),
    );

    if (confirmed != true) return;
    await TrainingDraftStore.clear();
    if (mounted) setState(() => _draft = null);
  }

  // Pide las rutinas, enseña las opciones y abre el entrenamiento que elija el usuario
  Future<void> _play() async {
    final auth = context.read<AuthProvider>();
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _loading = true);

    List<Workout> workouts;
    try {
      workouts = await WorkoutService.myWorkouts(auth);
    } on ApiException catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(e.message)));
      if (mounted) setState(() => _loading = false);
      return;
    }

    if (!mounted) return;
    setState(() => _loading = false);

    // choice es null si se cierra el menú sin elegir. Si se elige entrenamiento vacío,
    // choice.workout es null
    final choice = await showModalBottomSheet<({Workout? workout})>(
      context: context,
      builder: (_) => _buildOptions(workouts),
    );

    if (choice == null || !mounted) return;
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => TrainingSessionScreen(workout: choice.workout)));
    await _loadDraft();
  }

  // El menú de opciones: primero las rutinas de hoy, luego el resto y por último el entrenamiento vacío
  Widget _buildOptions(List<Workout> workouts) {
    // DateTime.weekday va de 1 (lunes) a 7 (domingo), y la lista weekDays empieza en lunes
    final (todayKey, todayLabel) = weekDays[DateTime.now().weekday - 1];
    final today = workouts.where((w) => w.days.contains(todayKey)).toList();
    final others = workouts.where((w) => !w.days.contains(todayKey)).toList();

    return SafeArea(
      child: ListView(
        shrinkWrap: true,
        children: [
          if (today.isNotEmpty) ...[
            _header('Hoy toca ($todayLabel)'),
            for (final workout in today)
              ListTile(
                leading: const Icon(Icons.star),
                title: Text(workout.name),
                onTap: () => Navigator.of(context).pop((workout: workout)),
              ),
          ],
          if (others.isNotEmpty) ...[
            _header(today.isNotEmpty ? 'Otras rutinas' : 'Tus rutinas'),
            for (final workout in others)
              ListTile(
                leading: const Icon(Icons.fitness_center),
                title: Text(workout.name),
                onTap: () => Navigator.of(context).pop((workout: workout)),
              ),
          ],
          const Divider(),
          ListTile(
            leading: const Icon(Icons.add),
            title: const Text('Entrenamiento vacío'),
            onTap: () => Navigator.of(context).pop((workout: null)),
          ),
        ],
      ),
    );
  }

  // Título pequeño de cada grupo del menú
  Widget _header(String text) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
      child: Text(text, style: const TextStyle(fontWeight: FontWeight.bold)),
    );
  }

  // El aviso del entrenamiento a medias, con sus dos botones
  Widget _buildDraft(TrainingDraft draft) {
    final series = draft.doneSets == 1 ? '1 serie' : '${draft.doneSets} series';

    return Card(
      margin: const EdgeInsets.all(16),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Tienes un entrenamiento sin terminar', style: TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 4),
            Text('${draft.workoutName ?? 'Entrenamiento libre'} · empezado el ${formatDate(draft.startedAt)} a las ${formatTime(draft.startedAt)} · $series'),
            const SizedBox(height: 8),
            Row(
              children: [
                FilledButton(onPressed: _continueDraft, child: const Text('Continuar')),
                const SizedBox(width: 8),
                TextButton(onPressed: _discardDraft, child: const Text('Descartar')),
              ],
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Entrenar')),
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (_draft != null) _buildDraft(_draft!),
            const Text('¿Listo para entrenar?', style: TextStyle(fontSize: 18)),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: _loading ? null : _play,
              icon: const Icon(Icons.play_arrow),
              label: Text(_loading ? 'Cargando…' : 'Empezar entrenamiento'),
            ),
          ],
        ),
      ),
    );
  }
}
