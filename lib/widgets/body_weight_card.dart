import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:skeletonizer/skeletonizer.dart';

import '../models/body_weight.dart';
import '../models/progress.dart';
import '../providers/auth_provider.dart';
import '../services/body_weight_service.dart';
import '../services/http_client.dart';
import '../theme/app_palette.dart';
import '../utils/month_weeks.dart';
import 'kit/kit.dart';
import 'progress/value_line.dart';
import 'progress/weight_sheet.dart';

// El peso corporal en Medidas: la línea de cómo cambia, el botón de apuntar el de hoy y los pesos apuntados,
// con una papelera por si alguno se apuntó mal (GET, POST y DELETE /users/me/body-weights)
class BodyWeightCard extends StatefulWidget {
  // La hora de ahora; los tests ponen la suya
  final DateTime Function() now;

  const BodyWeightCard({super.key, this.now = DateTime.now});

  @override
  State<BodyWeightCard> createState() => _BodyWeightCardState();
}

class _BodyWeightCardState extends State<BodyWeightCard> {
  // Los pesos, del más reciente al más viejo. null mientras cargan
  List<BodyWeight>? _weights;
  String? _loadError;
  bool _showList = false;

  // Cuántos pesos recientes se enseñan en la lista de abajo
  static const _recent = 5;

  @override
  void initState() {
    super.initState();
    _load();
  }

  static String _kg(num value) => '${formatWeight(value)} kg';

  Future<void> _load() async {
    final auth = context.read<AuthProvider>();

    try {
      final weights = await BodyWeightService.list(auth);
      if (!mounted) return;
      setState(() {
        _weights = weights;
        _loadError = null;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _loadError = e.message);
    }
  }

  Future<void> _add() async {
    final saved = await showKitSheet<bool>(
      context,
      title: 'Tu peso de hoy',
      builder: (_) => WeightSheet(last: _weights?.firstOrNull?.weightKg.toDouble(), now: widget.now),
    );
    if (saved == true && mounted) await _load();
  }

  Future<void> _delete(BodyWeight weight) async {
    final auth = context.read<AuthProvider>();

    try {
      await BodyWeightService.delete(auth, weight.id);
      await _load();
    } on ApiException catch (e) {
      if (!mounted) return;
      showNotice(context, e.message, icon: Icons.error_outline_rounded);
    }
  }

  String _day(DateTime date) => sameDay(date, widget.now()) ? 'hoy' : longDate(date, widget.now());

  @override
  Widget build(BuildContext context) {
    final muted = TextStyle(color: context.palette.inkMuted);
    final weights = _weights;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_loadError != null) ...[
          Text(_loadError!, style: TextStyle(color: context.palette.danger)),
          Align(alignment: Alignment.centerLeft, child: TextButton(onPressed: _load, child: const Text('Reintentar'))),
        ],
        if (weights == null && _loadError == null)
          // Mientras cargan se pintan pesos de mentira y Skeletonizer los deja como esqueleto,
          // igual que hace el resto de la app con sus cargas
          const Skeletonizer(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Tu peso, el 2 de diciembre'),
                SizedBox(height: 4),
                Text('1 kg menos que la primera vez'),
                SizedBox(height: 12),
                Text('78 kg'),
                SizedBox(height: 4),
                Text('1/12/2026'),
              ],
            ),
          )
        else if (weights != null && weights.isEmpty)
          Text('Todavía no has apuntado tu peso. Apunta el de hoy y aquí verás cómo cambia.', style: muted)
        else if (weights != null)
          ValueLine(
            points: [for (final point in bodyWeightPoints(weights)) LinePoint(point.date, point.value)],
            unit: 'kg',
            title: (point) => 'Tu peso, ${_day(point.date)}',
            detail: (all, i) {
              if (i == 0) return 'La primera vez';
              final diff = double.parse((all[i].value - all.first.value).toStringAsFixed(2));
              if (diff == 0) return 'Igual que ${_day(all.first.date)}';
              return '${_kg(diff.abs())} ${diff > 0 ? 'más' : 'menos'} que ${_day(all.first.date)}';
            },
            semanticsLabel: 'Gráfica de tu peso corporal en el tiempo',
          ),
        const SizedBox(height: 14),
        MetalButton(label: 'Apuntar mi peso', kind: MetalButtonKind.gold, onPressed: _add),
        if (weights != null && weights.isNotEmpty) ...[
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton(
              onPressed: () => setState(() => _showList = !_showList),
              child: Text(_showList ? 'Ocultar pesos apuntados' : 'Ver pesos apuntados'),
            ),
          ),
          if (_showList)
            for (final weight in weights.take(_recent))
              KitRow(
                title: _kg(weight.weightKg),
                subtitle: formatDate(weight.day),
                trailing: IconButton(
                  icon: const Icon(Icons.delete_outline),
                  tooltip: 'Borrar este peso',
                  onPressed: () => _delete(weight),
                ),
              ),
        ],
      ],
    );
  }
}
