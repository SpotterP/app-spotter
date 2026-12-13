import 'package:flutter/material.dart';

import '../services/rest_timer.dart';

// Los ajustes del descanso, arriba del entrenamiento: si está activado y cuánto dura en general.
class RestTimerSettings extends StatelessWidget {
  final RestTimer timer;

  const RestTimerSettings({super.key, required this.timer});

  // Pide un tiempo propio en minutos y segundos
  Future<void> _askCustomTime(BuildContext context) async {
    final chosen = await showDialog<Duration>(context: context, builder: (_) => const _CustomTimeDialog());

    if (chosen != null) timer.select(chosen);
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: timer,
      builder: (context, _) {
        final isCustom = !RestTimer.quickTimes.contains(timer.selected);

        return Card(
          margin: const EdgeInsets.only(bottom: 12),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  dense: true,
                  title: const Text('Temporizador de descanso', style: TextStyle(fontWeight: FontWeight.bold)),
                  subtitle: Text(timer.autoStart ? 'Arranca al apuntar una serie y avisa al acabar' : 'Desactivado'),
                  value: timer.autoStart,
                  onChanged: timer.setAutoStart,
                ),
                if (timer.autoStart)
                  Wrap(
                    spacing: 8,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      for (final time in RestTimer.quickTimes)
                        ChoiceChip(label: Text(formatRest(time)), selected: timer.selected == time, onSelected: (_) => timer.select(time)),
                      ChoiceChip(
                        label: Text(isCustom ? formatRest(timer.selected) : 'Otro'),
                        selected: isCustom,
                        onSelected: (_) => _askCustomTime(context),
                      ),
                      TextButton.icon(onPressed: timer.start, icon: const Icon(Icons.timer_outlined), label: const Text('Empezar')),
                    ],
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}

// La cuenta atrás, fija en la parte de abajo del entrenamiento para tenerla a la vista.
// Solo se ve con un descanso en marcha, en pausa o recién terminado.
class RestTimerPanel extends StatelessWidget {
  final RestTimer timer;

  const RestTimerPanel({super.key, required this.timer});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: timer,
      builder: (context, _) => timer.state == RestTimerState.idle
          ? const SizedBox.shrink()
          : Card(
              margin: const EdgeInsets.fromLTRB(12, 0, 12, 8),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: timer.state == RestTimerState.finished ? _finished(context) : _counting(context),
              ),
            ),
    );
  }

  // En marcha o en pausa: la cuenta atrás y sus botones
  Widget _counting(BuildContext context) {
    final paused = timer.state == RestTimerState.paused;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(paused ? 'En pausa' : 'Descansando', style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant)),
        // Con los botones de los lados se alarga o se acorta el descanso en marcha
        // En un móvil estrecho los botones bajan de línea en vez de salirse
        Wrap(
          alignment: WrapAlignment.center,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 16,
          children: [
            OutlinedButton(onPressed: () => timer.adjust(-RestTimer.step), child: const Text('-15 s')),
            Text(formatRest(timer.remaining), style: const TextStyle(fontSize: 44, fontWeight: FontWeight.bold)),
            OutlinedButton(onPressed: () => timer.adjust(RestTimer.step), child: const Text('+15 s')),
          ],
        ),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 8,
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
            FilledButton(onPressed: timer.reset, child: Text('Otra vez ${formatRest(timer.duration)}')),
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
              child: Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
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

// El botón "Descanso: 1:30" de cada ejercicio. Al pulsarlo se puede subir o bajar.
// Si el temporizador está desactivado no sale.
class RestButton extends StatelessWidget {
  final RestTimer timer;
  final String exerciseId;

  const RestButton({super.key, required this.timer, required this.exerciseId});

  void _open(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: ListenableBuilder(
            listenable: timer,
            builder: (context, _) => Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('Descanso entre series'),
                const SizedBox(height: 8),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    IconButton.filledTonal(
                      icon: const Icon(Icons.remove),
                      tooltip: 'Menos descanso',
                      onPressed: () => timer.adjustFor(exerciseId, -RestTimer.step),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 24),
                      child: Text(formatRest(timer.timeFor(exerciseId)), style: Theme.of(context).textTheme.headlineMedium),
                    ),
                    IconButton.filledTonal(
                      icon: const Icon(Icons.add),
                      tooltip: 'Más descanso',
                      onPressed: () => timer.adjustFor(exerciseId, RestTimer.step),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                TextButton(onPressed: () => Navigator.of(sheetContext).pop(), child: const Text('Hecho')),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: timer,
      builder: (context, _) => !timer.autoStart
          ? const SizedBox.shrink()
          : OutlinedButton.icon(
              onPressed: () => _open(context),
              icon: const Icon(Icons.timer_outlined, size: 18),
              label: Text('Descanso: ${formatRest(timer.timeFor(exerciseId))}'),
              style: OutlinedButton.styleFrom(visualDensity: VisualDensity.compact),
            ),
    );
  }
}
