import 'package:flutter/material.dart';

import '../models/progress.dart';
import '../utils/session_stats.dart';
import 'chrome_card.dart';

// Un número con puntos de miles y coma decimal, como se lee en español: 5120 -> "5.120", 62.5 -> "62,5"
String formatThousands(num value) {
  final parts = formatWeight(value).split('.');
  final whole = parts.first.replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => '.');
  return parts.length > 1 ? '$whole,${parts[1]}' : whole;
}

// Las series hechas: las de calentamiento no cuentan, igual que no suman al volumen
int sessionSetCount(TrainingSession session) => session.exercises
    .fold<int>(0, (sum, exercise) => sum + exercise.sets.where((set) => set.type != 'WARMUP').length);

// Las tres cifras de arriba del detalle: Series, Volumen y Valoración
class SessionDetailStats extends StatelessWidget {
  final TrainingSession session;

  const SessionDetailStats({super.key, required this.session});

  @override
  Widget build(BuildContext context) {
    final rating = session.rating;

    return Row(
      children: [
        Expanded(child: _StatCard(label: 'SERIES', value: '${sessionSetCount(session)}')),
        const SizedBox(width: 8),
        Expanded(child: _StatCard(label: 'VOLUMEN', value: formatThousands(sessionVolume(session)), unit: 'kg')),
        const SizedBox(width: 8),
        // Los entrenamientos antiguos no tienen valoración
        Expanded(child: _StatCard(label: 'VALORACIÓN', value: rating == null ? '—' : '$rating', unit: rating == null ? null : 'de 5')),
      ],
    );
  }
}

class _StatCard extends StatelessWidget {
  final String label;
  final String value;
  final String? unit;

  const _StatCard({required this.label, required this.value, this.unit});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return ChromeCard(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: TextStyle(fontSize: 11, letterSpacing: 0.5, color: scheme.onSurfaceVariant)),
            const SizedBox(height: 4),
            Text(
              unit == null ? value : '$value $unit',
              style: const TextStyle(fontFamily: 'Spotter Display', fontSize: 22, fontWeight: FontWeight.w700),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }
}
