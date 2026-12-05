import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:skeletonizer/skeletonizer.dart';

import '../models/workout.dart';
import '../providers/auth_provider.dart';
import '../services/http_client.dart';
import '../services/local_reminder_notifier.dart';
import '../services/reminder_service.dart';
import '../services/workout_service.dart';

// Pestaña "Calendario": enseña la semana con las rutinas de cada día.
// Se puede asignar una rutina a un día o quitarla. Se guarda en el campo days de la rutina.
class CalendarScreen extends StatefulWidget {
  // El recordatorio de entreno, para que siga los días que cambien aquí. Por defecto usa los avisos del móvil
  final ReminderService? reminders;

  const CalendarScreen({super.key, this.reminders});

  @override
  State<CalendarScreen> createState() => _CalendarScreenState();
}

class _CalendarScreenState extends State<CalendarScreen> {
  List<Workout>? _workouts;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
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
      // Si el recordatorio está encendido, sus avisos se reprograman con los días de ahora
      (widget.reminders ?? ReminderService(LocalReminderNotifier())).sync(workouts);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _error = e.message);
    }
  }

  // Guarda los nuevos días de una rutina y recarga el calendario.
  // Se usa tanto para asignar un día como para quitarlo.
  Future<void> _saveDays(Workout workout, List<String> days) async {
    final auth = context.read<AuthProvider>();

    try {
      await WorkoutService.updateMyWorkoutDays(auth, workout, days);
    } on ApiException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
      return;
    }

    _load();
  }

  // Abre un selector con las rutinas que todavía no están asignadas a ese día
  // y, al elegir una, le añade el día
  Future<void> _assign(String day, List<Workout> workouts) async {
    final available = workouts.where((w) => !w.days.contains(day)).toList();

    final chosen = await showModalBottomSheet<Workout>(
      context: context,
      builder: (_) => available.isEmpty
          ? const Center(child: Text('No quedan rutinas por asignar'))
          : ListView(
              children: [
                for (final workout in available)
                  ListTile(title: Text(workout.name), onTap: () => Navigator.of(context).pop(workout)),
              ],
            ),
    );

    if (chosen != null) {
      _saveDays(chosen, [...chosen.days, day]);
    }
  }

  // Quita un día de la rutina
  void _remove(String day, Workout workout) {
    _saveDays(workout, workout.days.where((d) => d != day).toList());
  }

  @override
  Widget build(BuildContext context) {
    final workouts = _workouts;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Calendario'),
        // Por si las rutinas han cambiado en otra pestaña
        actions: [IconButton(icon: const Icon(Icons.refresh), tooltip: 'Actualizar', onPressed: _load)],
      ),
      body: _error != null
          ? Center(child: Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)))
          // Mientras llegan las rutinas se pinta la semana sin rutinas, y Skeletonizer la deja como esqueleto
          : Skeletonizer(
              enabled: workouts == null,
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  for (final (key, label) in weekDays) _buildDay(key, label, workouts ?? []),
                ],
              ),
            ),
    );
  }

  // Un día de la semana: arriba su nombre y el botón para asignar otra rutina,
  // y debajo las rutinas asignadas (con una x para quitarlas) con todo el ancho de la tarjeta.
  // Así un nombre largo cabe entero en un móvil estrecho
  Widget _buildDay(String day, String label, List<Workout> workouts) {
    final ofDay = workouts.where((w) => w.days.contains(day)).toList();

    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 4, 4, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                SizedBox(width: 90, child: Text(label, style: const TextStyle(fontWeight: FontWeight.bold))),
                // El gris del texto apagado sale del tema para que se vea bien en claro y en oscuro
                if (ofDay.isEmpty) Expanded(child: Text('Sin rutina', style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant))) else const Spacer(),
                IconButton(
                  icon: const Icon(Icons.add),
                  tooltip: 'Asignar rutina',
                  onPressed: () => _assign(day, workouts),
                ),
              ],
            ),
            if (ofDay.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  children: [
                    for (final workout in ofDay) InputChip(label: Text(workout.name), onDeleted: () => _remove(day, workout)),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}
