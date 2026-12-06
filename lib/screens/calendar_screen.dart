import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:skeletonizer/skeletonizer.dart';

import '../models/workout.dart';
import '../providers/auth_provider.dart';
import '../services/http_client.dart';
import '../services/local_reminder_notifier.dart';
import '../services/progress_service.dart';
import '../services/reminder_service.dart';
import '../services/workout_service.dart';
import '../widgets/trained_month.dart';

// Pestaña "Calendario": arriba el mes con los días entrenados y debajo la semana con las rutinas de cada día.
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

  // El mes que se enseña (el primer día) y sus días entrenados. Si no se pueden cargar, _daysError lleva el mensaje
  DateTime _month = DateTime(DateTime.now().year, DateTime.now().month);
  Set<String> _trainedDays = {};
  String? _daysError;

  @override
  void initState() {
    super.initState();
    _load();
    _loadDays();
  }

  // Pide los días entrenados del mes que se ve (GET /users/me/sessions/days)
  Future<void> _loadDays() async {
    final auth = context.read<AuthProvider>();
    final month = _month;

    try {
      final days = await ProgressService.trainedDays(auth, monthKey(month));
      // Si mientras tanto se cambió de mes, esta respuesta ya no sirve
      if (!mounted || month != _month) return;
      setState(() {
        _trainedDays = days;
        _daysError = null;
      });
    } on ApiException catch (e) {
      if (!mounted || month != _month) return;
      setState(() => _daysError = e.message);
    }
  }

  // Pasa al mes anterior (-1) o al siguiente (1)
  void _changeMonth(int step) {
    setState(() {
      _month = DateTime(_month.year, _month.month + step);
      _trainedDays = {};
      _daysError = null;
    });
    _loadDays();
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
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: 'Actualizar',
            onPressed: () {
              _load();
              _loadDays();
            },
          ),
        ],
      ),
      body: _error != null
          ? Center(child: Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)))
          // Mientras llegan las rutinas se pinta la semana sin rutinas, y Skeletonizer la deja como esqueleto
          : Skeletonizer(
              enabled: workouts == null,
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  TrainedMonth(
                    month: _month,
                    trainedDays: _trainedDays,
                    error: _daysError,
                    onPrevious: () => _changeMonth(-1),
                    onNext: () => _changeMonth(1),
                  ),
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
