import 'package:flutter/material.dart';

import '../../models/progress.dart';
import '../kit/kit.dart';
import '../muscle_ranks_card.dart';
import '../muscles_card.dart';
import '../soreness_card.dart';

enum _BodyView { muscles, level, soreness }

// Progreso > Cuerpo: qué se ha trabajado y qué está cansado, el nivel de fuerza y las molestias
class BodyTab extends StatefulWidget {
  final Object refreshKey;
  final List<TrainingSession> sessions;

  const BodyTab({super.key, required this.refreshKey, required this.sessions});

  @override
  State<BodyTab> createState() => _BodyTabState();
}

class _BodyTabState extends State<BodyTab> {
  _BodyView _view = _BodyView.muscles;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PillSelector<_BodyView>(
          options: const [
            PillOption(_BodyView.muscles, 'Músculos'),
            PillOption(_BodyView.level, 'Nivel'),
            PillOption(_BodyView.soreness, 'Molestias'),
          ],
          value: _view,
          onChanged: (view) => setState(() => _view = view),
          semanticLabel: 'Qué quieres ver del cuerpo',
          height: 46,
        ),
        const SizedBox(height: 16),
        // Los músculos siguen montados al cambiar, para no volver a pedirlos ni perder lo elegido
        Visibility(visible: _view == _BodyView.muscles, maintainState: true, child: MusclesCard(refreshKey: widget.refreshKey)),
        if (_view == _BodyView.level) MuscleRanksCard(refreshKey: widget.refreshKey),
        if (_view == _BodyView.soreness) SorenessCard(sessions: widget.sessions),
      ],
    );
  }
}
