import 'package:flutter/material.dart';

import '../models/period_muscles.dart';
import 'chrome_card.dart';
import 'period_muscles_card.dart';
import 'recovery_card.dart';

// Lo que enseña la tarjeta de Músculos
enum MusclesView { worked, recovery }

// Músculos del Progreso: una sola tarjeta con un selector "Trabajados" / "Recuperación" y una sola figura a la vez.
// Las dos partes se quedan montadas (la escondida no ocupa sitio), así al cambiar no se pierde lo cargado
// ni lo elegido (Semana o Mes) y no se vuelve a pedir nada. El alto cambia con una animación suave.
class MusclesCard extends StatefulWidget {
  final Object refreshKey;
  // Cómo se piden los músculos. Por defecto, a la API con la sesión del usuario; los tests ponen la suya
  final Future<PeriodMuscles> Function(PeriodRange range)? loader;
  // La hora de ahora. Por defecto la del dispositivo; los tests ponen la suya
  final DateTime Function() now;

  const MusclesCard({super.key, required this.refreshKey, this.loader, this.now = DateTime.now});

  @override
  State<MusclesCard> createState() => _MusclesCardState();
}

// AutomaticKeepAliveClientMixin: la lista del Progreso no la quita al bajar mucho, así no se pierde lo elegido
class _MusclesCardState extends State<MusclesCard> with AutomaticKeepAliveClientMixin {
  MusclesView _view = MusclesView.worked;

  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);

    return ChromeCard(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text('Músculos', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            const SizedBox(height: 12),
            // Cada opción con icono y texto, no solo con color
            SegmentedButton<MusclesView>(
              segments: const [
                ButtonSegment(value: MusclesView.worked, icon: Icon(Icons.fitness_center), label: Text('Trabajados')),
                ButtonSegment(value: MusclesView.recovery, icon: Icon(Icons.battery_charging_full), label: Text('Recuperación')),
              ],
              selected: {_view},
              showSelectedIcon: false,
              onSelectionChanged: (s) => setState(() => _view = s.first),
            ),
            const SizedBox(height: 16),
            AnimatedSize(
              duration: const Duration(milliseconds: 220),
              curve: Curves.easeInOut,
              alignment: Alignment.topCenter,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // maintainState: la parte escondida sigue viva (con sus datos), pero no se ve ni ocupa sitio
                  Visibility(
                    visible: _view == MusclesView.worked,
                    maintainState: true,
                    child: PeriodMusclesCard(refreshKey: widget.refreshKey, loader: widget.loader, now: widget.now, embedded: true),
                  ),
                  Visibility(
                    visible: _view == MusclesView.recovery,
                    maintainState: true,
                    child: RecoveryCard(refreshKey: widget.refreshKey, loader: widget.loader, now: widget.now, embedded: true),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
