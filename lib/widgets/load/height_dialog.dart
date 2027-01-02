import 'package:flutter/material.dart';

import '../../models/progress.dart';
import '../../models/training.dart';

// Pide la altura a la que se deja la máquina (0 a 500, admite medios puntos) y la apunta en el ejercicio.
// Devuelve false si se cierra sin cambiar nada
Future<bool> editMachineHeight(BuildContext context, ActiveExercise exercise, {double? lastHeight}) async {
  final result = await showDialog<({bool clear, double? value})>(
    context: context,
    builder: (_) => _HeightDialog(initial: exercise.height, lastHeight: lastHeight),
  );
  if (result == null) return false;
  exercise.height = result.clear ? null : result.value;
  return true;
}

class _HeightDialog extends StatefulWidget {
  final double? initial;
  final double? lastHeight;

  const _HeightDialog({required this.initial, required this.lastHeight});

  @override
  State<_HeightDialog> createState() => _HeightDialogState();
}

class _HeightDialogState extends State<_HeightDialog> {
  late final TextEditingController _controller = TextEditingController(
    text: widget.initial != null ? formatWeight(widget.initial!) : '',
  );
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    final text = _controller.text.trim();
    if (text.isEmpty) {
      Navigator.of(context).pop((clear: true, value: null));
      return;
    }
    final parsed = double.tryParse(text.replaceAll(',', '.'));
    if (parsed == null || parsed < 0 || parsed > 500) {
      setState(() => _error = 'Escribe un número entre 0 y 500');
      return;
    }
    Navigator.of(context).pop((clear: false, value: parsed));
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Altura de la máquina'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Apunta el número del asiento o polea para encontrarlo igual la próxima vez.',
            style: TextStyle(fontSize: 13, color: Theme.of(context).colorScheme.onSurfaceVariant),
          ),
          const SizedBox(height: 12),
          TextField(
            key: const ValueKey('machine-height-input'),
            controller: _controller,
            autofocus: true,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            onSubmitted: (_) => _submit(),
            decoration: InputDecoration(
              labelText: 'Altura (0 a 500)',
              hintText: widget.lastHeight != null ? 'Última vez: ${formatWeight(widget.lastHeight!)}' : 'Ej. 7 o 7.5',
              errorText: _error,
              border: const OutlineInputBorder(),
            ),
          ),
        ],
      ),
      actions: [
        if (widget.initial != null)
          TextButton(
            onPressed: () => Navigator.of(context).pop((clear: true, value: null)),
            child: const Text('Quitar'),
          ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancelar'),
        ),
        FilledButton(onPressed: _submit, child: const Text('Guardar')),
      ],
    );
  }
}
