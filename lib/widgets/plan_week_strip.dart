import 'package:flutter/material.dart';

import '../models/workout.dart';
import 'tactile_press.dart';

// La inicial de cada día de la semana, de lunes a domingo (la X es el miércoles)
const dayLetters = ['L', 'M', 'X', 'J', 'V', 'S', 'D'];

// La fecha en el formato de la API (AAAA-MM-DD)
String dayKey(DateTime d) => '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

// La tira de la semana de Plan: siete mosaicos redondeados al estilo Dayrise (recent.design,
// eao7si9-dayrise-habit-tracker-app) con la letra, el número del día y la rutina que toca (o
// "Descanso"). Hoy destaca como mosaico activo: borde luminoso amarillo, degradado sutil de
// acento de arriba abajo, brillo suave y una escala ligera; se cambia de día con una transición
// suave. Los días hechos llevan debajo una pip luminosa con el check. Con
// `MediaQuery.disableAnimationsOf` todo va directo.
class PlanWeekStrip extends StatelessWidget {
  // El lunes de la semana que se enseña
  final DateTime monday;
  final List<Workout> workouts;
  // Los días entrenados, como AAAA-MM-DD
  final Set<String> trainedDays;
  final DateTime today;

  const PlanWeekStrip({super.key, required this.monday, required this.workouts, required this.trainedDays, required this.today});

  @override
  Widget build(BuildContext context) {
    final reduce = MediaQuery.disableAnimationsOf(context);
    final duration = reduce ? Duration.zero : const Duration(milliseconds: 200);

    return Row(
      children: [
        for (var i = 0; i < 7; i++) ...[
          if (i > 0) const SizedBox(width: 5),
          Expanded(child: _chip(context, i, duration)),
        ],
      ],
    );
  }

  Widget _chip(BuildContext context, int i, Duration duration) {
    final scheme = Theme.of(context).colorScheme;
    final date = DateTime(monday.year, monday.month, monday.day + i);
    final key = weekDays[i].$1;
    final names = [for (final w in workouts) if (w.days.contains(key)) w.name];
    final done = trainedDays.contains(dayKey(date));
    final isToday = dayKey(date) == dayKey(today);
    final muted = scheme.onSurfaceVariant;
    final accent = isToday ? scheme.primary : muted;
    // Con varias rutinas el mismo día se enseña la primera y cuántas más hay
    final label = names.isEmpty ? 'Descanso' : (names.length == 1 ? names.first : '${names.first} +${names.length - 1}');

    return TactilePress(
      borderRadius: BorderRadius.circular(14),
      child: AnimatedScale(
        scale: isToday ? 1.04 : 1.0,
        duration: duration,
        curve: Curves.easeOutCubic,
        child: AnimatedContainer(
          key: Key('strip-$key'),
          duration: duration,
          curve: Curves.easeOutCubic,
          padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 2),
          decoration: BoxDecoration(
            // El día activo lleva un degradado de acento de arriba abajo en vez de color plano
            color: isToday ? null : (done ? scheme.primary.withValues(alpha: 0.14) : scheme.surfaceContainerHighest.withValues(alpha: 0.4)),
            gradient: isToday
                ? LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [scheme.primary.withValues(alpha: 0.28), scheme.primary.withValues(alpha: 0.04)],
                  )
                : null,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: isToday ? scheme.primary : scheme.outlineVariant, width: isToday ? 2 : 1),
            boxShadow: isToday ? [BoxShadow(color: scheme.primary.withValues(alpha: 0.35), blurRadius: 14)] : null,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(dayLetters[i], style: TextStyle(fontSize: 11, color: accent)),
              Text('${date.day}', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: isToday ? scheme.primary : null)),
              const SizedBox(height: 2),
              Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center, style: TextStyle(fontSize: 9, color: names.isEmpty ? muted : accent)),
              // Sitio fijo para la pip, así las fichas miden lo mismo con o sin ella
              SizedBox(height: 14, child: done ? _pip(scheme.primary, key) : null),
            ],
          ),
        ),
      ),
    );
  }

  // La pip luminosa del día hecho: puntito que brilla con el check dentro
  Widget _pip(Color accent, String key) => Container(
        key: Key('strip-pip-$key'),
        width: 14,
        height: 14,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: accent.withValues(alpha: 0.22),
          boxShadow: [BoxShadow(color: accent.withValues(alpha: 0.6), blurRadius: 8)],
        ),
        child: Icon(Icons.check, size: 10, color: accent),
      );
}