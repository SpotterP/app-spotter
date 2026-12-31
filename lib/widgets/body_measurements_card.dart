import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/body_measurement.dart';
import '../models/progress.dart';
import '../providers/auth_provider.dart';
import '../services/body_measurement_service.dart';
import '../services/http_client.dart';
import '../utils/meal_math.dart';
import '../utils/weight_input.dart';
import 'chrome_card.dart';
import 'line_chart.dart';

// La tarjeta "Medidas" de Progreso, con el mismo estilo que la del peso: apuntar las medidas de hoy,
// la gráfica de cada una y las últimas apuntadas, con una papelera
class BodyMeasurementsCard extends StatefulWidget {
  const BodyMeasurementsCard({super.key});

  @override
  State<BodyMeasurementsCard> createState() => _BodyMeasurementsCardState();
}

class _BodyMeasurementsCardState extends State<BodyMeasurementsCard> {
  // Un campo de texto por medida
  final _controllers = {for (final measure in Measure.values) measure: TextEditingController()};

  // De la más reciente a la más vieja. null mientras cargan
  List<BodyMeasurement>? _measurements;
  String? _loadError;
  String? _inputError;
  // El formulario está recogido hasta que se pide, para que la tarjeta no ocupe toda la pantalla
  bool _adding = false;
  bool _saving = false;
  // La medida que enseña la gráfica; null es "la primera que tenga datos"
  Measure? _chosen;

  static const _recent = 5;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    for (final controller in _controllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  static String _cm(num value) => '${formatWeight(value)} cm';

  Future<void> _load() async {
    final auth = context.read<AuthProvider>();

    try {
      final measurements = await BodyMeasurementService.list(auth);
      if (!mounted) return;
      setState(() {
        _measurements = measurements;
        _loadError = null;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _loadError = e.message);
    }
  }

  Future<void> _save() async {
    final values = <Measure, double>{};

    for (final entry in _controllers.entries) {
      final text = entry.value.text.trim();
      if (text.isEmpty) continue;

      // Se lee igual que el peso: vale con coma o con punto
      final value = parseWeightKg(text);
      if (value == null || value < minMeasureCm || value > maxMeasureCm) {
        setState(() => _inputError =
            '${entry.key.label}: escribe una medida entre $minMeasureCm y $maxMeasureCm cm');
        return;
      }
      values[entry.key] = value;
    }

    if (values.isEmpty) {
      setState(() => _inputError = 'Escribe al menos una medida');
      return;
    }

    final auth = context.read<AuthProvider>();
    setState(() {
      _saving = true;
      _inputError = null;
    });

    try {
      await BodyMeasurementService.add(auth, values: values, date: dayKey(DateTime.now()));
      for (final controller in _controllers.values) {
        controller.clear();
      }
      _adding = false;
      await _load();
    } on ApiException catch (e) {
      _inputError = e.message;
    }

    if (!mounted) return;
    setState(() => _saving = false);
  }

  Future<void> _delete(BodyMeasurement measurement) async {
    final auth = context.read<AuthProvider>();

    try {
      await BodyMeasurementService.delete(auth, measurement.id);
      await _load();
    } on ApiException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  Widget _form(ColorScheme scheme) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final measure in Measure.values)
              SizedBox(
                width: 140,
                child: TextField(
                  controller: _controllers[measure],
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: InputDecoration(
                      labelText: '${measure.label} (cm)',
                      border: const OutlineInputBorder(),
                      isDense: true),
                ),
              ),
          ],
        ),
        if (_inputError != null) ...[
          const SizedBox(height: 8),
          Text(_inputError!, style: TextStyle(color: scheme.error)),
        ],
        const SizedBox(height: 8),
        // Wrap y no Row: en un móvil estrecho "Cancelar" baja a la línea siguiente
        Wrap(
          spacing: 8,
          children: [
            FilledButton(onPressed: _saving ? null : _save, child: const Text('Guardar medidas')),
            TextButton(
                onPressed: () => setState(() {
                      _adding = false;
                      _inputError = null;
                    }),
                child: const Text('Cancelar')),
          ],
        ),
      ],
    );
  }

  List<Widget> _history(List<BodyMeasurement> measurements) {
    // Solo se puede elegir una medida que se haya apuntado alguna vez
    final available = Measure.values
        .where((measure) => measurements.any((m) => m.values.containsKey(measure)))
        .toList();
    if (available.isEmpty) return const [];

    final shown = available.contains(_chosen) ? _chosen! : available.first;

    return [
      Wrap(
        spacing: 8,
        children: [
          for (final measure in available)
            ChoiceChip(
              label: Text(measure.label),
              selected: measure == shown,
              onSelected: (_) => setState(() => _chosen = measure),
            ),
        ],
      ),
      const SizedBox(height: 8),
      LineChart(
        points: measurePoints(measurements, shown),
        formatValue: _cm,
        formatDate: formatDate,
        semanticsLabel: 'Gráfica de ${shown.label.toLowerCase()} en el tiempo',
      ),
      const SizedBox(height: 8),
      for (final measurement in measurements.take(_recent))
        ListTile(
          dense: true,
          contentPadding: EdgeInsets.zero,
          title: Text(measurement.values.entries
              .map((e) => '${e.key.label} ${_cm(e.value)}')
              .join(' · ')),
          subtitle: Text(formatDate(measurement.day)),
          trailing: IconButton(
              icon: const Icon(Icons.delete_outline),
              tooltip: 'Borrar estas medidas',
              onPressed: () => _delete(measurement)),
        ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final measurements = _measurements;

    return ChromeCard(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Medidas', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            const SizedBox(height: 12),
            if (_adding)
              _form(scheme)
            else
              OutlinedButton.icon(
                  onPressed: () => setState(() => _adding = true),
                  icon: const Icon(Icons.straighten),
                  label: const Text('Apuntar medidas')),
            const SizedBox(height: 12),
            if (_loadError != null)
              Text(_loadError!, style: TextStyle(color: scheme.error))
            else if (measurements == null)
              const Center(child: CircularProgressIndicator())
            else if (measurements.isEmpty)
              Text(
                  'Todavía no has apuntado ninguna medida. Apunta la primera y aquí verás cómo cambia.',
                  style: TextStyle(color: scheme.onSurfaceVariant))
            else
              ..._history(measurements),
          ],
        ),
      ),
    );
  }
}
