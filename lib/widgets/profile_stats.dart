import 'package:flutter/material.dart';

// Las tres cifras de arriba del Perfil: racha (semanas seguidas cumpliendo el objetivo), objetivo semanal y entrenos.
// Un valor null (todavía cargando o sin conexión) se ve como un guion
class ProfileStats extends StatelessWidget {
  final int? streakWeeks;
  final int? weeklyGoal;
  final int? sessions;

  const ProfileStats({super.key, this.streakWeeks, this.weeklyGoal, this.sessions});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(child: _Stat(label: 'RACHA', value: streakWeeks, unit: 'sem')),
        const SizedBox(width: 8),
        Expanded(child: _Stat(label: 'OBJETIVO', value: weeklyGoal, unit: '/sem')),
        const SizedBox(width: 8),
        Expanded(child: _Stat(label: 'ENTRENOS', value: sessions)),
      ],
    );
  }
}

// Una cifra con su título y, si tiene, su unidad
class _Stat extends StatelessWidget {
  final String label;
  final int? value;
  final String? unit;

  const _Stat({required this.label, required this.value, this.unit});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: TextStyle(fontSize: 11, letterSpacing: 0.5, color: scheme.onSurfaceVariant)),
            const SizedBox(height: 6),
            Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Text(value?.toString() ?? '—', style: const TextStyle(fontSize: 26, fontWeight: FontWeight.bold)),
                if (unit != null && value != null) ...[
                  const SizedBox(width: 3),
                  Text(unit!, style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant)),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}
