import 'package:flutter/material.dart';

import '../services/rest_timer.dart';
import '../theme/app_palette.dart';
import 'kit/kit.dart';
import 'kit/pressable.dart';

// Los descansos que se ofrecen para un ejercicio
const _times = [Duration(seconds: 60), Duration(seconds: 75), Duration(seconds: 90), Duration(seconds: 120), Duration(seconds: 180)];

// Los ajustes del descanso, en las opciones: cuánto dura y si arranca solo. Con exerciseId los tiempos
// son los de ese ejercicio; sin él, el tiempo general. Entre los tiempos y el resto va child
class RestTimerSettings extends StatelessWidget {
  final RestTimer timer;
  final String? exerciseId;
  final Widget? child;

  const RestTimerSettings({super.key, required this.timer, this.exerciseId, this.child});

  Duration get _chosen => exerciseId == null ? timer.selected : timer.timeFor(exerciseId!);

  void _choose(Duration time) {
    final id = exerciseId;
    if (id == null) {
      timer.select(time);
    } else {
      timer.adjustFor(id, time - timer.timeFor(id));
    }
  }

  // Pide un tiempo propio en minutos y segundos
  Future<void> _askCustomTime(BuildContext context) async {
    final chosen = await showDialog<Duration>(context: context, builder: (_) => const _CustomTimeDialog());

    if (chosen != null) _choose(chosen);
  }

  // Una pastilla con un tiempo, con la letra de la app
  Widget _timeChip(BuildContext context, String label, bool selected, VoidCallback onTap) => ChoiceChip(
        label: Text(label),
        labelStyle: Theme.of(context).textTheme.labelLarge?.copyWith(color: context.palette.ink, fontWeight: FontWeight.w700),
        shape: const StadiumBorder(),
        showCheckmark: false,
        selectedColor: context.palette.borderStrong,
        selected: selected,
        onSelected: (_) => onTap(),
      );

  @override
  Widget build(BuildContext context) {
    final p = context.palette;

    return ListenableBuilder(
      listenable: timer,
      builder: (context, _) {
        final isCustom = !_times.contains(_chosen);

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Descanso entre series', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                for (final time in _times) _timeChip(context, formatRest(time), _chosen == time, () => _choose(time)),
                _timeChip(context, isCustom ? formatRest(_chosen) : 'Otro', isCustom, () => _askCustomTime(context)),
              ],
            ),
            // El tiempo general es el de los ejercicios que no tienen uno propio
            if (exerciseId != null && _chosen != timer.selected)
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton(
                  onPressed: () => timer.select(_chosen),
                  style: TextButton.styleFrom(foregroundColor: p.accentText),
                  child: const Text('Usar en todos'),
                ),
              ),
            const SizedBox(height: 10),
            if (child != null) child!,
            SwitchListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 4),
              title: const Text('Temporizador de descanso', style: TextStyle(fontWeight: FontWeight.w700)),
              subtitle: Text(timer.autoStart ? 'Arranca al apuntar una serie y avisa al acabar' : 'Desactivado'),
              value: timer.autoStart,
              onChanged: timer.setAutoStart,
            ),
            // Sin descanso en marcha se empieza uno; con él, se vuelve a empezar
            Align(
              alignment: Alignment.centerLeft,
              child: timer.state == RestTimerState.idle
                  ? TextButton.icon(
                      onPressed: () => timer.start(_chosen),
                      icon: const Icon(Icons.timer_outlined),
                      label: const Text('Empezar descanso'),
                    )
                  : TextButton.icon(onPressed: timer.reset, icon: const Icon(Icons.restart_alt), label: const Text('Reiniciar el descanso')),
            ),
          ],
        );
      },
    );
  }
}

// El descanso en el panel de abajo: la cuenta atrás grande, −15 y +15, saltar y lo que viene (after).
// Al acabar queda un aviso corto para repetirlo o cerrarlo. Sin descanso no pinta nada
class RestTimerPanel extends StatelessWidget {
  final RestTimer timer;
  final Widget? after;

  const RestTimerPanel({super.key, required this.timer, this.after});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: timer,
      builder: (context, _) => switch (timer.state) {
        RestTimerState.idle => const SizedBox.shrink(),
        RestTimerState.finished => _finished(context),
        _ => _counting(context),
      },
    );
  }

  Widget _counting(BuildContext context) {
    final p = context.palette;
    final paused = timer.state == RestTimerState.paused;
    final total = timer.duration.inMilliseconds;
    final progress = total > 0 ? (timer.remaining.inMilliseconds / total).clamp(0.0, 1.0) : 0.0;
    final formatted = formatRest(timer.remaining);
    final title = paused ? 'En pausa' : 'Descansa';

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Semantics(
                header: true,
                child: Text(title.toUpperCase(), semanticsLabel: title, style: displayStyle(context, size: 22)),
              ),
            ),
            MetalButton(label: 'Saltar', onPressed: timer.cancel, expand: false, height: 44, fontSize: 14),
          ],
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            _Adjust(label: '−15', semantics: '15 segundos menos', onTap: () => timer.adjust(-RestTimer.step)),
            Expanded(
              child: Tooltip(
                message: paused ? 'Seguir el descanso' : 'Pausar el descanso',
                excludeFromSemantics: true,
                child: Pressable(
                  onTap: paused ? timer.resume : timer.pause,
                  semanticLabel: '${paused ? 'Seguir' : 'Pausar'} el descanso, quedan $formatted',
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                      child: Opacity(
                        opacity: paused ? 0.45 : 1,
                        child: Text(
                          formatted,
                          textScaler: TextScaler.noScaling,
                          style: displayStyle(context, size: 80).copyWith(fontFeatures: const [FontFeature.tabularFigures()]),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            _Adjust(label: '+15', semantics: '15 segundos más', onTap: () => timer.adjust(RestTimer.step)),
          ],
        ),
        const SizedBox(height: 14),
        // Lo que queda del descanso, de un vistazo
        ExcludeSemantics(
          child: DecoratedBox(
            decoration: metalDecoration(context, Metal.well, radius: 5),
            child: SizedBox(
              height: 10,
              child: CustomPaint(key: const ValueKey('rest_timer_tick_bar'), painter: _RestBar(progress, p.accent)),
            ),
          ),
        ),
        // Si el aviso del descanso no puede sonar, se dice aquí mismo: un aviso flotante quedaría tapado
        if (timer.alertUnavailable)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(
              'El aviso del descanso no puede sonar: pon otra alarma si la necesitas',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13, color: p.inkMuted),
            ),
          ),
        if (after != null) after!,
      ],
    );
  }

  // Se ha acabado el tiempo. Va dentro del panel de oro, así que la tinta la pone él
  Widget _finished(BuildContext context) {
    final ink = DefaultTextStyle.of(context).style.color;
    final button = TextButton.styleFrom(foregroundColor: ink, minimumSize: const Size(44, 44));

    return Semantics(
      container: true,
      liveRegion: true,
      explicitChildNodes: true,
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          const Text('¡Descanso terminado!', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
          Wrap(
            children: [
              TextButton(style: button, onPressed: timer.reset, child: Text('Otra vez ${formatRest(timer.duration)}')),
              TextButton(style: button, onPressed: timer.cancel, child: const Text('Cerrar')),
            ],
          ),
        ],
      ),
    );
  }
}

// Los botones redondos de −15 y +15
class _Adjust extends StatelessWidget {
  const _Adjust({required this.label, required this.semantics, required this.onTap});

  final String label;
  final String semantics;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Pressable(
      onTap: onTap,
      semanticLabel: semantics,
      child: MetalSurface(
        metal: Metal.steel,
        radius: 99,
        child: SizedBox.square(
          dimension: 66,
          child: Center(
            child: Text(label, textScaler: TextScaler.noScaling, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
          ),
        ),
      ),
    );
  }
}

class _RestBar extends CustomPainter {
  const _RestBar(this.progress, this.color);

  final double progress;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    if (progress <= 0) return;
    canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTWH(0, 0, size.width * progress, size.height), Radius.circular(size.height / 2)),
      Paint()..color = color,
    );
  }

  @override
  bool shouldRepaint(_RestBar old) => old.progress != progress || old.color != color;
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
