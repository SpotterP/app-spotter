import 'package:flutter/material.dart';

import '../../theme/app_palette.dart';
import '../kit/kit.dart';

// La hoja para cambiar un objetivo con − y +. Guarda al pulsar «Listo»
Future<void> showGoalSheet(
  BuildContext context, {
  required String title,
  required String explanation,
  required int initial,
  required int min,
  required int max,
  required int step,
  required String Function(int value) label,
  // Devuelve el mensaje de error, o null si se ha guardado
  required Future<String?> Function(int value) onSave,
}) {
  return showKitSheet<void>(
    context,
    title: title,
    builder: (_) => _GoalForm(explanation: explanation, initial: initial, min: min, max: max, step: step, label: label, onSave: onSave),
  );
}

class _GoalForm extends StatefulWidget {
  const _GoalForm({
    required this.explanation,
    required this.initial,
    required this.min,
    required this.max,
    required this.step,
    required this.label,
    required this.onSave,
  });

  final String explanation;
  final int initial;
  final int min;
  final int max;
  final int step;
  final String Function(int) label;
  final Future<String?> Function(int) onSave;

  @override
  State<_GoalForm> createState() => _GoalFormState();
}

class _GoalFormState extends State<_GoalForm> {
  late int _value = widget.initial.clamp(widget.min, widget.max);
  bool _saving = false;
  String? _error;

  void _change(int delta) => setState(() => _value = (_value + delta).clamp(widget.min, widget.max));

  Future<void> _save() async {
    setState(() {
      _saving = true;
      _error = null;
    });
    final error = await widget.onSave(_value);
    if (!mounted) return;
    if (error == null) {
      Navigator.of(context).pop();
      return;
    }
    setState(() {
      _saving = false;
      _error = error;
    });
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(widget.explanation, style: TextStyle(color: p.inkMuted)),
        const SizedBox(height: 18),
        Row(
          children: [
            RoundMetalButton(
              icon: Icons.remove,
              tooltip: 'Menos',
              onPressed: _saving || _value <= widget.min ? null : () => _change(-widget.step),
            ),
            Expanded(
              child: Semantics(
                liveRegion: true,
                child: FittedBox(fit: BoxFit.scaleDown, child: Text(widget.label(_value), style: displayStyle(context, size: 40))),
              ),
            ),
            RoundMetalButton(
              icon: Icons.add,
              tooltip: 'Más',
              onPressed: _saving || _value >= widget.max ? null : () => _change(widget.step),
            ),
          ],
        ),
        if (_error != null) ...[
          const SizedBox(height: 12),
          Text(_error!, textAlign: TextAlign.center, style: TextStyle(color: p.danger)),
        ],
        const SizedBox(height: 18),
        MetalButton(label: 'Listo', kind: MetalButtonKind.gold, busy: _saving, onPressed: _save),
      ],
    );
  }
}
