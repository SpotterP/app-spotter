import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/body_muscles.dart';
import '../../models/friend.dart';
import '../../models/muscle_comparison.dart';
import '../../models/period_muscles.dart';
import '../../providers/auth_provider.dart';
import '../../services/friend_service.dart';
import '../../services/http_client.dart';
import '../../theme/app_palette.dart';
import '../body_figure.dart';
import '../kit/kit.dart';
import '../meals/calorie_balance.dart';

// Tú frente a un amigo: quién ha movido más peso, las dos figuras y las barras enfrentadas por grupo
class FriendComparison extends StatefulWidget {
  const FriendComparison({super.key, required this.friend});

  final Friend friend;

  @override
  State<FriendComparison> createState() => _FriendComparisonState();
}

class _FriendComparisonState extends State<FriendComparison> {
  // Los días del periodo: 7 (Semana) o 30 (Mes)
  int _days = 7;
  MuscleComparison? _data;
  String? _error;
  // Cada petición sube su número, para ignorar las respuestas que llegan tarde
  int _request = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final auth = context.read<AuthProvider>();
    final request = ++_request;
    setState(() => _error = null);

    try {
      final data = await FriendService.compare(auth, widget.friend.id, _days);
      if (!mounted || request != _request) return;
      setState(() => _data = data);
    } catch (e) {
      if (!mounted || request != _request) return;
      setState(() {
        _data = null;
        _error = e is ApiException ? e.message : 'No se ha podido cargar la comparación';
      });
    }
  }

  void _changePeriod(int days) {
    if (days == _days) return;
    setState(() {
      _days = days;
      _data = null;
    });
    _load();
  }

  String get _name => widget.friend.name.split(' ').first;

  String _phrase(MuscleComparison data) {
    final me = data.muscles.fold<double>(0, (sum, m) => sum + m.me).round();
    final friend = data.muscles.fold<double>(0, (sum, m) => sum + m.friend).round();
    if (friend == 0) return '$_name aún no ha entrenado.';
    if (me == friend) return 'Vais a la par.';
    return me > friend ? 'Llevas ${formatKcal(me - friend)} kg más que $_name.' : '$_name te saca ${formatKcal(friend - me)} kg.';
  }

  @override
  Widget build(BuildContext context) {
    final data = _data;
    final muted = TextStyle(color: context.palette.inkMuted);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionTitle(_days == 7 ? 'Esta semana' : 'Este mes'),
        PillSelector<int>(
          semanticLabel: 'Periodo que se compara',
          value: _days,
          onChanged: _changePeriod,
          options: const [PillOption(7, 'Semana'), PillOption(30, 'Mes')],
        ),
        const SizedBox(height: 14),
        if (_error != null) ...[
          Text(_error!, style: TextStyle(color: context.palette.danger)),
          const SizedBox(height: 8),
          MetalButton(label: 'Reintentar', height: 44, onPressed: _load),
        ] else if (data == null)
          const Center(child: Padding(padding: EdgeInsets.all(16), child: CircularProgressIndicator()))
        else if (data.isEmpty)
          Text('Todavía no hay entrenos para comparar.', style: muted)
        else
          ..._comparison(context, data),
      ],
    );
  }

  List<Widget> _comparison(BuildContext context, MuscleComparison data) {
    final top = data.muscles.fold<double>(1, (m, item) => math.max(m, math.max(item.me, item.friend)));

    Widget figure(String name, String label, double Function(MuscleVolume) volume) => Expanded(
          child: Semantics(
            container: true,
            label: label,
            child: Column(
              children: [
                BodyFigure(
                  showLabels: false,
                  maxWidth: 90,
                  levels: muscleLevels({for (final m in data.muscles) m.category: (volume(m) / top * 4).ceil().clamp(0, 4)}),
                ),
                const SizedBox(height: 8),
                Text(name, maxLines: 1, softWrap: false, overflow: TextOverflow.fade, style: displayStyle(context, size: 20)),
              ],
            ),
          ),
        );

    return [
      Text(_phrase(data), style: TextStyle(color: context.palette.inkMuted)),
      const SizedBox(height: 14),
      Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          figure('Tú', 'Lo que has trabajado tú', (m) => m.me),
          const SizedBox(width: 16),
          figure(_name, 'Lo que ha trabajado $_name', (m) => m.friend),
        ],
      ),
      const SizedBox(height: 14),
      for (final muscle in data.muscles) _bars(context, muscle, top),
      const SizedBox(height: 6),
      Text('Volumen de cada grupo, en kg',
          textAlign: TextAlign.center, style: TextStyle(fontSize: 14, color: context.palette.inkMuted)),
    ];
  }

  Widget _bars(BuildContext context, MuscleVolume muscle, double top) {
    final p = context.palette;
    final name = categoryNames[muscle.category] ?? muscle.category;

    Widget number(double value, bool wins) => SizedBox(
          width: 52,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(formatKcal(value.round()),
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: wins ? p.ink : p.inkMuted)),
          ),
        );

    // La de quien va por delante es de cromo
    Widget bar(double value, bool wins, Alignment from) => Expanded(
          child: Align(
            alignment: from,
            child: FractionallySizedBox(
              widthFactor: (value / top).clamp(0.0, 1.0),
              child: DecoratedBox(
                decoration: wins
                    ? metalDecoration(context, Metal.chrome, borderRadius: BorderRadius.circular(8))
                    : BoxDecoration(color: p.border, borderRadius: BorderRadius.circular(8)),
                child: const SizedBox(height: 12),
              ),
            ),
          ),
        );

    return Semantics(
      container: true,
      label: '$name: tú ${muscle.me.round()} kg, $_name ${muscle.friend.round()} kg',
      excludeSemantics: true,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          children: [
            number(muscle.me, muscle.me > muscle.friend),
            bar(muscle.me, muscle.me > muscle.friend, Alignment.centerRight),
            SizedBox(width: 84, child: FittedBox(fit: BoxFit.scaleDown, child: Text(name, style: TextStyle(color: p.ink)))),
            bar(muscle.friend, muscle.friend > muscle.me, Alignment.centerLeft),
            number(muscle.friend, muscle.friend > muscle.me),
          ],
        ),
      ),
    );
  }
}
