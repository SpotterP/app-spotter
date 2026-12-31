import 'package:flutter/material.dart';

import '../models/workout.dart';
import '../services/http_client.dart';
import '../services/reminder_service.dart';
import 'chrome_card.dart';

// La tarjeta "Recordatorio de entreno" del perfil: un interruptor y la hora del aviso.
// El aviso llega los días que Marta tiene alguna rutina en el Calendario
class ReminderCard extends StatefulWidget {
  final ReminderService service;
  // Las rutinas de ahora, para saber qué días hay que avisar
  final Future<List<Workout>> Function() loadWorkouts;

  const ReminderCard(
      {super.key, required this.service, required this.loadWorkouts});

  @override
  State<ReminderCard> createState() => _ReminderCardState();
}

class _ReminderCardState extends State<ReminderCard> {
  ReminderSettings? _settings;
  // Un mensaje para el usuario (sin permiso, no disponible...)
  String? _message;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _loadSettings();
  }

  Future<void> _loadSettings() async {
    final settings = await widget.service.settings();
    if (!mounted) return;
    setState(() => _settings = settings);
  }

  Future<void> _toggle(bool on) async {
    final current = _settings!;
    setState(() {
      _busy = true;
      _message = null;
    });

    try {
      if (on) {
        final workouts = await widget.loadWorkouts();
        final result = await widget.service
            .enable(workouts, hour: current.hour, minute: current.minute);
        _message = switch (result) {
          ReminderResult.ok => null,
          ReminderResult.noPermission =>
            'No tienes dado el permiso de notificaciones. Actívalo en los ajustes del móvil (Ajustes > Aplicaciones > Spotter > Notificaciones) y vuelve a probar',
          ReminderResult.notSupported =>
            'Los recordatorios solo funcionan en la app del móvil',
        };
      } else {
        await widget.service.disable();
      }
    } on ApiException catch (e) {
      _message = e.message;
    }

    final settings = await widget.service.settings();
    if (!mounted) return;
    setState(() {
      _settings = settings;
      _busy = false;
    });
  }

  Future<void> _pickTime() async {
    final current = _settings!;
    final picked = await showTimePicker(
        context: context,
        initialTime: TimeOfDay(hour: current.hour, minute: current.minute));
    if (picked == null) return;

    try {
      await widget.service.changeTime(await widget.loadWorkouts(),
          hour: picked.hour, minute: picked.minute);
    } on ApiException catch (e) {
      _message = e.message;
    }

    final settings = await widget.service.settings();
    if (!mounted) return;
    setState(() => _settings = settings);
  }

  String _two(int n) => n.toString().padLeft(2, '0');

  @override
  Widget build(BuildContext context) {
    final settings = _settings;
    if (settings == null) return const SizedBox.shrink();

    return ChromeCard(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SwitchListTile(
              title: const Text('Recordatorio de entreno',
                  style: TextStyle(fontWeight: FontWeight.bold)),
              subtitle: const Text('Te avisa los días que tienes rutina'),
              value: settings.enabled,
              onChanged: _busy ? null : _toggle,
            ),
            if (settings.enabled)
              ListTile(
                leading: const Icon(Icons.schedule),
                title: const Text('Hora del aviso'),
                trailing: Text(
                    '${_two(settings.hour)}:${_two(settings.minute)}',
                    style: const TextStyle(fontWeight: FontWeight.bold)),
                onTap: _pickTime,
              ),
            if (_message != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                child: Text(_message!,
                    style:
                        TextStyle(color: Theme.of(context).colorScheme.error)),
              ),
          ],
        ),
      ),
    );
  }
}
