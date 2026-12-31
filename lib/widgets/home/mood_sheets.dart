import 'package:flutter/material.dart';

import '../../models/readiness.dart';
import '../../utils/meal_math.dart';
import '../../utils/streak_pet.dart';
import '../kit/kit.dart';
import '../mascot_art.dart';

const moodNames = ['Fatal', 'Mal', 'Normal', 'Bien', 'A tope'];

// "7 h 30 min"
String sleepText(double hours) {
  final minutes = (hours * 60).round();
  final rest = minutes % 60;
  return '${minutes ~/ 60} h${rest == 0 ? '' : ' $rest min'}';
}

// Lo que significa la valoración del día, sin jerga
String readinessMeaning(Readiness r) => switch (r.level) {
      'GREEN' => 'Llegas con fuerzas',
      'YELLOW' => 'Hoy, con calma',
      'RED' => 'Hoy, mejor aflojar',
      _ => 'Anotado. Tu rutina se queda como está',
    };

// Lo elegido en la hoja del sueño: unas horas, o leerlo de la app de salud
typedef SleepChoice = ({double? hours, bool fromHealth});

Future<SleepChoice?> askSleep(BuildContext context, {required PetSpecies species, required PetStage stage, required int mood, bool canReadHealth = false}) {
  var hours = 7.5;

  return showKitSheet<SleepChoice>(
    context,
    builder: (sheet) => StatefulBuilder(
      builder: (sheet, setSheet) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(child: MascotFace(species: species, stage: stage, mood: mood, size: 96)),
          const SizedBox(height: 10),
          Semantics(
            header: true,
            child: Text('¿CUÁNTO HAS DORMIDO?', textAlign: TextAlign.center, semanticsLabel: '¿Cuánto has dormido?', style: displayStyle(sheet, size: 24)),
          ),
          const SizedBox(height: 18),
          Row(
            children: [
              RoundMetalButton(icon: Icons.remove, tooltip: 'Media hora menos', onPressed: hours <= 0 ? null : () => setSheet(() => hours -= 0.5)),
              Expanded(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(sleepText(hours).toUpperCase(), semanticsLabel: sleepText(hours), style: displayStyle(sheet, size: 30)),
                ),
              ),
              RoundMetalButton(icon: Icons.add, tooltip: 'Media hora más', onPressed: hours >= 24 ? null : () => setSheet(() => hours += 0.5)),
            ],
          ),
          const SizedBox(height: 18),
          MetalButton(label: 'Listo', kind: MetalButtonKind.gold, onPressed: () => Navigator.of(sheet).pop((hours: hours, fromHealth: false))),
          if (canReadHealth) ...[
            const SizedBox(height: 4),
            MetalButton(label: 'Leerlo de Salud', icon: Icons.favorite_border, kind: MetalButtonKind.text, onPressed: () => Navigator.of(sheet).pop((hours: null, fromHealth: true))),
          ],
          const SizedBox(height: 8),
          Text(
            'Hoy se guarda tu ánimo, ${moodNames[mood - 1].toLowerCase()}, y las horas que has dormido.',
            textAlign: TextAlign.center,
            style: Theme.of(sheet).textTheme.bodySmall,
          ),
        ],
      ),
    ),
  );
}

// El porqué de la valoración: lo que se ha usado, lo que falta y la nota
Future<void> showReadinessDetail(BuildContext context, Readiness r, {VoidCallback? onImport}) {
  return showKitSheet<void>(
    context,
    title: 'Cómo vienes hoy',
    builder: (sheet) => Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(readinessMeaning(r), style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
        if (r.level != null && r.summary.isNotEmpty) ...[const SizedBox(height: 4), Text(r.summary)],
        const SizedBox(height: 8),
        for (final s in r.signals)
          if (s.key != 'mood' && s.key != 'sleep' || s.reason.isNotEmpty)
            Padding(padding: const EdgeInsets.only(bottom: 4), child: Text(s.reason.isEmpty ? '${formatGrams(s.value.toDouble())} ${s.unit}' : s.reason)),
        if (r.missing.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text('Para afinar más falta: ${[for (final m in r.missing) readinessMissingText[m] ?? m].join(', ')}.'),
          ),
        if (r.note.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 8), child: Text(r.note, style: Theme.of(sheet).textTheme.bodySmall)),
        if (onImport != null) ...[
          const SizedBox(height: 12),
          MetalButton(
            label: 'Leerlo de Salud',
            icon: Icons.favorite_border,
            onPressed: () {
              Navigator.of(sheet).pop();
              onImport();
            },
          ),
        ],
      ],
    ),
  );
}
