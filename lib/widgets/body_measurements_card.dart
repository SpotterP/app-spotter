import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/body_measurement.dart';
import '../providers/auth_provider.dart';
import '../services/body_measurement_service.dart';
import '../services/http_client.dart';
import '../theme/app_palette.dart';
import 'kit/kit.dart';
import 'kit/pressable.dart';
import 'progress/measure_sheets.dart';

// Los contornos en Medidas: una fila por medida con su cambio respecto a la vez anterior. Al tocarla se ve
// su historia y se apunta otra; "Apuntar medidas" apunta varias a la vez
class BodyMeasurementsCard extends StatefulWidget {
  // La hora de ahora; los tests ponen la suya
  final DateTime Function() now;

  const BodyMeasurementsCard({super.key, this.now = DateTime.now});

  @override
  State<BodyMeasurementsCard> createState() => _BodyMeasurementsCardState();
}

class _BodyMeasurementsCardState extends State<BodyMeasurementsCard> {
  // De la más reciente a la más vieja. null mientras cargan. Las hojas abiertas la escuchan
  final _measurements = ValueNotifier<List<BodyMeasurement>?>(null);
  String? _loadError;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _measurements.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final auth = context.read<AuthProvider>();

    try {
      final measurements = await BodyMeasurementService.list(auth);
      if (!mounted) return;
      _measurements.value = measurements;
      setState(() => _loadError = null);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _loadError = e.message);
    }
  }

  void _addSeveral() {
    showKitSheet<void>(
      context,
      title: 'Apuntar medidas',
      builder: (sheet) => MeasureForm(
        measures: Measure.values,
        saveLabel: 'Guardar medidas',
        now: widget.now,
        onSaved: () async {
          Navigator.of(sheet).pop();
          await _load();
        },
      ),
    );
  }

  void _openMeasure(Measure measure) {
    showKitSheet<void>(
      context,
      title: measure.label,
      builder: (_) => MeasureSheet(measure: measure, measurements: _measurements, onChanged: _load, now: widget.now),
    );
  }

  Widget _row(Measure measure, List<BodyMeasurement> measurements) {
    // La última y la anterior de esta medida
    final values = [for (final m in measurements) if (m.values[measure] != null) m.values[measure]!].take(2).toList();
    String change() {
      if (values.isEmpty) return 'Sin medir';
      if (values.length == 1) return 'Primera medida';
      final diff = double.parse((values[0] - values[1]).toStringAsFixed(2));
      if (diff == 0) return 'Igual que la vez anterior';
      return '${cmText(diff.abs())} ${diff > 0 ? 'más' : 'menos'} que la vez anterior';
    }

    return KitRow(
      title: measure.label,
      subtitle: change(),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (values.isNotEmpty) Text(cmText(values.first), style: displayStyle(context, size: 20)),
          const Icon(Icons.chevron_right_rounded),
        ],
      ),
      onTap: () => _openMeasure(measure),
      last: measure == Measure.values.last,
    );
  }

  @override
  Widget build(BuildContext context) {
    final muted = TextStyle(color: context.palette.inkMuted);
    final measurements = _measurements.value;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Heading(onAdd: _addSeveral),
        if (_loadError != null) ...[
          Text(_loadError!, style: TextStyle(color: context.palette.danger)),
          Align(alignment: Alignment.centerLeft, child: TextButton(onPressed: _load, child: const Text('Reintentar'))),
        ],
        if (measurements == null && _loadError == null)
          const Center(child: Padding(padding: EdgeInsets.all(16), child: CircularProgressIndicator()))
        else if (measurements != null) ...[
          if (measurements.isEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Text('Todavía no has apuntado ninguna medida. Apunta la primera y aquí verás cómo cambia.', style: muted),
            ),
          for (final measure in Measure.values) _row(measure, measurements),
        ],
      ],
    );
  }
}

// El título del apartado con su acción. Si con la letra grande no caben juntos, la acción pasa debajo
class _Heading extends StatelessWidget {
  const _Heading({required this.onAdd});

  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 16, 4, 0),
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 10,
        children: [
          Semantics(
            header: true,
            child: Text(
              'Contornos',
              style: TextStyle(fontFamily: 'Hanken Grotesk', fontSize: 19, height: 1.25, fontWeight: FontWeight.w700, color: p.ink),
            ),
          ),
          Pressable(
            onTap: onAdd,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
              child: Center(
                widthFactor: 1,
                heightFactor: 1,
                child: Text('Apuntar medidas', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: p.accentText)),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
