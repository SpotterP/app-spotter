import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import 'chrome_card.dart';
import 'odometer_text.dart';
import 'tactile_press.dart';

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

// Una cifra con su título y, si tiene, su unidad. La cifra rueda como odómetro y
// toda la ficha responde con un pequeño encogido al pulsarla (feedback táctil)
class _Stat extends StatelessWidget {
  final String label;
  final int? value;
  final String? unit;

  const _Stat({required this.label, required this.value, this.unit});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final valueText = value?.toString();

    // La chapa Cromo con el toque de dev: la etiqueta en MAYÚSCULAS arriba y la cifra en Spotter
    // Display, que es la jerarquía del diseño
    return TactilePress(
      borderRadius: BorderRadius.circular(16),
      child: ChromeCard(
        radius: 16,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTheme.label(context, size: 9)),
              const SizedBox(height: 5),
              // Con texto del sistema agrandado en pantallas estrechas la fila puede
              // pasar del ancho de la ficha; FittedBox la escala hacia abajo en vez de
              // desbordar, manteniendo el aspecto exacto cuando cabe.
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: [
                    valueText != null
                        ? OdometerText(value: valueText, style: AppTheme.figure(context, size: 24))
                        : Text('—', style: AppTheme.figure(context, size: 24)),
                    if (unit != null && value != null) ...[
                      const SizedBox(width: 3),
                      Text(unit!, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: scheme.onSurfaceVariant)),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
