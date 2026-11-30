import 'package:flutter/material.dart';

import '../services/rest_timer.dart';
import '../theme/app_colors.dart';

// Panel del temporizador de descanso, en la parte de abajo del entrenamiento.
// Parado: botones con los tiempos y Empezar. En marcha: la cuenta atrás con Pausa, Reiniciar y Cancelar.
// Al acabar: aviso de que el descanso ha terminado.
class RestTimerPanel extends StatelessWidget {
  final RestTimer timer;

  const RestTimerPanel({super.key, required this.timer});

  // Pide un tiempo propio en minutos y segundos
  Future<void> _askCustomTime(BuildContext context) async {
    final chosen = await showDialog<Duration>(context: context, builder: (_) => const _CustomTimeDialog());

    if (chosen != null) timer.select(chosen);
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: timer,
      builder: (context, _) => Card(
        margin: const EdgeInsets.fromLTRB(12, 0, 12, 8),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: switch (timer.state) {
            RestTimerState.idle => _idle(context),
            RestTimerState.running || RestTimerState.paused => _counting(context),
            RestTimerState.finished => _finished(context),
          },
        ),
      ),
    );
  }

  // Parado: elegir el tiempo y empezar
  Widget _idle(BuildContext context) {
    final isCustom = !RestTimer.quickTimes.contains(timer.selected);

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('Descanso', style: TextStyle(fontWeight: FontWeight.bold)),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          children: [
            for (final time in RestTimer.quickTimes)
              ChoiceChip(label: Text(formatRest(time)), selected: timer.selected == time, onSelected: (_) => timer.select(time)),
            ChoiceChip(
              label: Text(isCustom ? formatRest(timer.selected) : 'Otro'),
              selected: isCustom,
              onSelected: (_) => _askCustomTime(context),
            ),
          ],
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          dense: true,
          title: const Text('Arrancar al terminar una serie'),
          value: timer.autoStart,
          onChanged: timer.setAutoStart,
        ),
        SizedBox(
          width: double.infinity,
          child: FilledButton.icon(onPressed: timer.start, icon: const Icon(Icons.timer_outlined), label: Text('Empezar ${formatRest(timer.selected)}')),
        ),
      ],
    );
  }

  // En marcha o en pausa: la cuenta atrás y sus botones
  Widget _counting(BuildContext context) {
    final paused = timer.state == RestTimerState.paused;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(paused ? 'En pausa' : 'Descansando', style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant)),
        Text(formatRest(timer.remaining), style: const TextStyle(fontSize: 44, fontWeight: FontWeight.bold)),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            TextButton.icon(
              onPressed: paused ? timer.resume : timer.pause,
              icon: Icon(paused ? Icons.play_arrow : Icons.pause),
              label: Text(paused ? 'Seguir' : 'Pausa'),
            ),
            TextButton.icon(
              onPressed: timer.reset,
              icon: const Icon(Icons.restart_alt),
              label: const Text('Reiniciar'),
            ),
            TextButton.icon(
              onPressed: timer.cancel,
              icon: const Icon(Icons.close),
              label: const Text('Cancelar'),
            ),
          ],
        ),
      ],
    );
  }

  // Se ha acabado el tiempo
  Widget _finished(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Text('¡Descanso terminado!', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
        const SizedBox(height: 8),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            FilledButton(onPressed: timer.start, child: Text('Otra vez ${formatRest(timer.selected)}')),
            TextButton(onPressed: timer.cancel, child: const Text('Cerrar')),
          ],
        ),
      ],
    );
  }
}

// Diálogo para escribir un tiempo propio. Tiene sus propios campos de texto, por eso es un StatefulWidget aparte
class _CustomTimeDialog extends StatefulWidget {
  const _CustomTimeDialog();

  @override
  State<_CustomTimeDialog> createState() => _CustomTimeDialogState();
}

class _CustomTimeDialogState extends State<_CustomTimeDialog> {
  final _minutes = TextEditingController();
  final _seconds = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _minutes.dispose();
    _seconds.dispose();
    super.dispose();
  }

  // Si un campo se deja vacío vale 0. Tiene que quedar más de 0 y como mucho 60 minutos
  void _accept() {
    final min = int.tryParse(_minutes.text.trim().isEmpty ? '0' : _minutes.text.trim());
    final sec = int.tryParse(_seconds.text.trim().isEmpty ? '0' : _seconds.text.trim());
    final time = (min == null || sec == null || min < 0 || sec < 0) ? null : Duration(minutes: min, seconds: sec);

    if (time == null || time <= Duration.zero || time > RestTimer.maxTime) {
      setState(() => _error = 'Escribe un tiempo entre 0:01 y 60:00');
      return;
    }
    Navigator.of(context).pop(time);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Otro tiempo'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _minutes,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Minutos', border: OutlineInputBorder()),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: TextField(
                  controller: _seconds,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Segundos', border: OutlineInputBorder()),
                ),
              ),
            ],
          ),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(_error!, style: const TextStyle(color: AppColors.danger)),
            ),
        ],
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Cancelar')),
        TextButton(onPressed: _accept, child: const Text('Aceptar')),
      ],
    );
  }
}
