import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/body_measurement.dart';
import '../../models/progress.dart';
import '../../providers/auth_provider.dart';
import '../../services/body_measurement_service.dart';
import '../../services/http_client.dart';
import '../../theme/app_palette.dart';
import '../../utils/meal_math.dart';
import '../../utils/month_weeks.dart';
import '../../utils/weight_input.dart';
import '../kit/kit.dart';
import 'value_line.dart';

// Cómo se toma cada contorno
const _howTo = {
  Measure.chest: 'Por la parte más ancha, sin apretar la cinta.',
  Measure.waist: 'A la altura del ombligo, sin meter barriga.',
  Measure.hips: 'Por la parte más ancha.',
  Measure.arm: 'En el centro, con el brazo relajado.',
  Measure.thigh: 'A media altura, de pie.',
};

String cmText(num value) => '${formatWeight(value)} cm';

// El formulario de uno o varios contornos de hoy: valida y guarda lo que se haya rellenado
class MeasureForm extends StatefulWidget {
  final List<Measure> measures;
  final String saveLabel;
  final DateTime Function() now;
  final Future<void> Function() onSaved;

  const MeasureForm({super.key, required this.measures, required this.saveLabel, required this.onSaved, this.now = DateTime.now});

  @override
  State<MeasureForm> createState() => _MeasureFormState();
}

class _MeasureFormState extends State<MeasureForm> {
  late final _controllers = {for (final measure in widget.measures) measure: TextEditingController()};
  String? _error;
  bool _saving = false;

  @override
  void dispose() {
    for (final controller in _controllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    final values = <Measure, double>{};

    for (final entry in _controllers.entries) {
      final text = entry.value.text.trim();
      if (text.isEmpty) continue;

      // Se lee igual que el peso: vale con coma o con punto
      final value = parseWeightKg(text);
      if (value == null || value < minMeasureCm || value > maxMeasureCm) {
        setState(() => _error = '${entry.key.label}: escribe una medida entre $minMeasureCm y $maxMeasureCm cm');
        return;
      }
      values[entry.key] = value;
    }

    if (values.isEmpty) {
      setState(() => _error = 'Escribe al menos una medida');
      return;
    }

    final auth = context.read<AuthProvider>();
    setState(() {
      _saving = true;
      _error = null;
    });

    try {
      await BodyMeasurementService.add(auth, values: values, date: dayKey(widget.now()));
      if (!mounted) return;
      for (final controller in _controllers.values) {
        controller.clear();
      }
      setState(() => _saving = false);
      await widget.onSaved();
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
        for (final measure in widget.measures)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: TextField(
              controller: _controllers[measure],
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: InputDecoration(labelText: '${measure.label} (cm)'),
            ),
          ),
        if (_error != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Text(_error!, style: TextStyle(color: context.palette.danger)),
          ),
        MetalButton(label: widget.saveLabel, kind: MetalButtonKind.gold, busy: _saving, onPressed: _save),
      ],
    );
  }
}

// La hoja de un contorno: cómo se toma, apuntarlo, su línea y los registros con su papelera
class MeasureSheet extends StatefulWidget {
  final Measure measure;
  // Las medidas apuntadas, de la más reciente a la más vieja; la lista cambia al guardar o borrar
  final ValueListenable<List<BodyMeasurement>?> measurements;
  final DateTime Function() now;
  final Future<void> Function() onChanged;

  const MeasureSheet({super.key, required this.measure, required this.measurements, required this.onChanged, this.now = DateTime.now});

  @override
  State<MeasureSheet> createState() => _MeasureSheetState();
}

class _MeasureSheetState extends State<MeasureSheet> {
  static const _recent = 5;

  String? _error;

  Future<void> _delete(BodyMeasurement measurement) async {
    final auth = context.read<AuthProvider>();

    try {
      await BodyMeasurementService.delete(auth, measurement.id);
      await widget.onChanged();
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final muted = TextStyle(color: context.palette.inkMuted);
    final measure = widget.measure;
    String day(DateTime date) => dayName(date, widget.now()).toLowerCase();

    return ValueListenableBuilder<List<BodyMeasurement>?>(
      valueListenable: widget.measurements,
      builder: (context, list, _) {
        final mine = [...?list?.where((m) => m.values.containsKey(measure))];

        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(_howTo[measure]!, style: muted),
            const SizedBox(height: 14),
            MeasureForm(measures: [measure], saveLabel: 'Guardar', now: widget.now, onSaved: widget.onChanged),
            if (mine.isNotEmpty) ...[
              const SizedBox(height: 20),
              ValueLine(
                points: [for (final point in measurePoints(list!, measure)) LinePoint(point.date, point.value)],
                unit: 'cm',
                title: (point) => dayName(point.date, widget.now()),
                detail: (all, i) {
                  if (i == 0) return 'La primera medida';
                  final diff = double.parse((all[i].value - all.first.value).toStringAsFixed(2));
                  if (diff == 0) return 'Igual que ${day(all.first.date)}';
                  return '${cmText(diff.abs())} ${diff > 0 ? 'más' : 'menos'} que ${day(all.first.date)}';
                },
                semanticsLabel: 'Gráfica de ${measure.label.toLowerCase()} en el tiempo',
              ),
              const SizedBox(height: 8),
              // Borrar un registro quita todas las medidas de ese día que lleve dentro: por eso se enseñan todas
              for (final measurement in mine.take(_recent))
                KitRow(
                  title: measurement.values.entries.map((e) => '${e.key.label} ${cmText(e.value)}').join(', '),
                  subtitle: formatDate(measurement.day),
                  trailing: IconButton(
                    icon: const Icon(Icons.delete_outline),
                    tooltip: 'Borrar estas medidas',
                    onPressed: () => _delete(measurement),
                  ),
                ),
              if (_error != null) Text(_error!, style: TextStyle(color: context.palette.danger)),
            ],
          ],
        );
      },
    );
  }
}
