import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/progress.dart';
import '../../providers/auth_provider.dart';
import '../../services/body_weight_service.dart';
import '../../services/http_client.dart';
import '../../theme/app_palette.dart';
import '../../utils/meal_math.dart';
import '../../utils/weight_input.dart';
import '../kit/kit.dart';

// La hoja de apuntar el peso de hoy. Devuelve true cuando se ha guardado
class WeightSheet extends StatefulWidget {
  // El último peso apuntado: los botones de más y menos parten de él
  final double? last;
  final DateTime Function() now;

  const WeightSheet({super.key, required this.last, this.now = DateTime.now});

  @override
  State<WeightSheet> createState() => _WeightSheetState();
}

class _WeightSheetState extends State<WeightSheet> {
  final _controller = TextEditingController();
  // El motivo por el que no vale lo que se ha escrito, o por el que la API ha dicho que no
  String? _error;
  bool _saving = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _step(double by) {
    final from = parseWeightKg(_controller.text) ?? widget.last;
    if (from == null) return;
    final value = (from + by).clamp(minWeightKg.toDouble(), maxWeightKg.toDouble());
    setState(() {
      _controller.text = formatWeight((value * 10).round() / 10);
      _error = null;
    });
  }

  Future<void> _save() async {
    final text = _controller.text;
    // Vacío no vale aquí, aunque en el perfil signifique "no tocar"
    final error = text.trim().isEmpty ? 'Escribe tu peso' : weightError(text);
    if (error != null) {
      setState(() => _error = error);
      return;
    }

    final auth = context.read<AuthProvider>();
    setState(() {
      _saving = true;
      _error = null;
    });

    try {
      await BodyWeightService.add(auth, weightKg: parseWeightKg(text)!, date: dayKey(widget.now()));
      if (mounted) Navigator.of(context).pop(true);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = e.message;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Mejor por la mañana y siempre a la misma hora.', style: TextStyle(color: context.palette.inkMuted)),
        const SizedBox(height: 16),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            RoundMetalButton(icon: Icons.remove_rounded, tooltip: 'Bajar 0,1 kg', onPressed: () => _step(-0.1)),
            const SizedBox(width: 10),
            Expanded(
              child: TextField(
                controller: _controller,
                textAlign: TextAlign.center,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: InputDecoration(
                  labelText: 'Tu peso de hoy (kg)',
                  hintText: widget.last == null ? null : formatWeight(widget.last!),
                  errorText: _error,
                  errorMaxLines: 3,
                ),
                onChanged: (_) {
                  if (_error != null) setState(() => _error = null);
                },
                onSubmitted: (_) => _save(),
              ),
            ),
            const SizedBox(width: 10),
            RoundMetalButton(icon: Icons.add_rounded, tooltip: 'Subir 0,1 kg', onPressed: () => _step(0.1)),
          ],
        ),
        const SizedBox(height: 18),
        MetalButton(label: 'Guardar', kind: MetalButtonKind.gold, busy: _saving, onPressed: _save),
      ],
    );
  }
}
