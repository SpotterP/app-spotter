import 'package:flutter/material.dart';

import '../models/workout.dart';
import '../services/http_client.dart';
import '../services/reminder_service.dart';
import '../theme/app_palette.dart';
import 'kit/kit.dart';

// El recordatorio de entreno del perfil: un interruptor y la hora del aviso.
// El aviso llega los días que Marta tiene alguna rutina en el Calendario
class ReminderCard extends StatefulWidget {
  final ReminderService service;
  // Las rutinas de ahora, para saber qué días hay que avisar
  final Future<List<Workout>> Function() loadWorkouts;

  const ReminderCard({super.key, required this.service, required this.loadWorkouts});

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
        final result = await widget.service.enable(workouts, hour: current.hour, minute: current.minute);
        _message = switch (result) {
          ReminderResult.ok => null,
          ReminderResult.noPermission =>
            'No tienes dado el permiso de notificaciones. Actívalo en los ajustes del móvil (Ajustes > Aplicaciones > Spotter > Notificaciones) y vuelve a probar',
          ReminderResult.notSupported => 'Los recordatorios solo funcionan en la app del móvil',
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
    final picked = await showTimePicker(context: context, initialTime: TimeOfDay(hour: current.hour, minute: current.minute));
    if (picked == null) return;

    try {
      await widget.service.changeTime(await widget.loadWorkouts(), hour: picked.hour, minute: picked.minute);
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
    final p = context.palette;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        MergeSemantics(
          child: KitRow(
            leading: const Icon(Icons.notifications_none),
            title: 'Recordatorio',
            subtitle: 'Te avisa los días que tienes rutina',
            trailing: Switch(value: settings.enabled, onChanged: _busy ? null : _toggle),
            last: !settings.enabled && _message == null,
          ),
        ),
        if (settings.enabled)
          KitRow(
            leading: const Icon(Icons.schedule),
            title: 'Hora del aviso',
            trailing: Text('${_two(settings.hour)}:${_two(settings.minute)}', style: TextStyle(fontSize: 15, color: p.inkMuted)),
            onTap: _pickTime,
            last: _message == null,
          ),
        if (_message != null)
          Padding(padding: const EdgeInsets.fromLTRB(4, 8, 4, 0), child: Text(_message!, style: TextStyle(color: p.danger))),
      ],
    );
  }
}
