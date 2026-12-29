import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/progress.dart';
import '../models/readiness.dart';
import '../providers/auth_provider.dart';
import '../services/readiness_service.dart';
import '../theme/app_colors.dart';

// La tarjeta de "Readiness" al empezar a entrenar: una señal verde, amarilla o roja con una explicación
// breve, los datos que la han provocado y una propuesta de intensidad que Marta acepta o no.
// Si faltan datos, o la API no responde, lo dice y no bloquea nada: puede entrenar igualmente.
// Marta puede apuntar aquí cómo se siente (ánimo de 1 a 5) y las horas que ha dormido.
class ReadinessCard extends StatefulWidget {
  // Si el entrenamiento tiene series previstas que se puedan ajustar. Sin ellas solo se informa
  final bool canAdjust;
  // Se llama al aceptar la propuesta (REDUCE o INCREASE_MODERATE)
  final ValueChanged<String> onApply;

  const ReadinessCard({super.key, required this.canAdjust, required this.onApply});

  @override
  State<ReadinessCard> createState() => _ReadinessCardState();
}

class _ReadinessCardState extends State<ReadinessCard> {
  Readiness? _readiness;
  bool _loading = true;
  bool _failed = false;
  // 'applied' al aceptar la propuesta y 'kept' al elegir seguir con el plan. null si aún no ha decidido
  String? _decision;
  String? _saveError;
  final _sleep = TextEditingController();

  String get _today => localDay(DateTime.now());

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _sleep.dispose();
    super.dispose();
  }

  // Pide la readiness de hoy. Si falla por lo que sea, se enseña el aviso y el entrenamiento sigue igual
  Future<void> _load() async {
    final auth = context.read<AuthProvider>();
    setState(() {
      _loading = true;
      _failed = false;
    });

    try {
      final readiness = await ReadinessService.today(auth, _today);
      if (!mounted) return;
      setState(() {
        _readiness = readiness;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _failed = true;
        _loading = false;
      });
    }
  }

  // Guarda el ánimo o las horas de sueño y vuelve a calcular la readiness con ellos
  Future<void> _save({int? mood, double? sleepHours}) async {
    final auth = context.read<AuthProvider>();
    setState(() => _saveError = null);

    try {
      await ReadinessService.saveSignals(auth, _today, mood: mood, sleepHours: sleepHours);
    } catch (_) {
      if (!mounted) return;
      setState(() => _saveError = 'No se ha podido guardar el dato. Prueba otra vez.');
      return;
    }
    if (!mounted) return;
    _sleep.clear();
    // Si ya había decidido sobre otra valoración, con datos nuevos puede volver a decidir
    _decision = null;
    await _load();
  }

  void _saveSleep() {
    final hours = double.tryParse(_sleep.text.trim().replaceAll(',', '.'));
    if (hours == null || hours < 0 || hours > 24) {
      setState(() => _saveError = 'Escribe las horas de sueño, de 0 a 24.');
      return;
    }
    _save(sleepHours: hours);
  }

  Color _levelColor(BuildContext context, String? level) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return switch (level) {
      'GREEN' => dark ? AppColors.darkSuccess : AppColors.lightSuccess,
      'RED' => dark ? AppColors.darkDanger : AppColors.lightDanger,
      'YELLOW' => AppColors.spot,
      _ => Theme.of(context).colorScheme.onSurfaceVariant,
    };
  }

  String _levelText(String? level) => switch (level) {
        'GREEN' => 'Readiness verde',
        'YELLOW' => 'Readiness amarilla',
        'RED' => 'Readiness roja',
        _ => 'Readiness: faltan datos',
      };

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (_loading)
              const Row(children: [SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)), SizedBox(width: 12), Expanded(child: Text('Calculando tu readiness…'))])
            else if (_failed || _readiness == null) ...[
              const Text('No se pudo calcular tu readiness. Puedes empezar igualmente.'),
              TextButton(onPressed: _load, child: const Text('Reintentar')),
            ] else
              ..._content(context, _readiness!, scheme),
          ],
        ),
      ),
    );
  }

  List<Widget> _content(BuildContext context, Readiness r, ColorScheme scheme) {
    final color = _levelColor(context, r.level);
    final proposal = r.recommendation;
    final canPropose = r.level != null && proposal != null && proposal != 'MAINTAIN';
    // El ánimo ya apuntado hoy vuelve de la API como una de las señales
    final savedMood = r.signals.where((s) => s.key == 'mood').firstOrNull?.value.toInt();

    return [
      Row(
        children: [
          Icon(Icons.circle, size: 14, color: color),
          const SizedBox(width: 8),
          Expanded(child: Text(_levelText(r.level), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold))),
        ],
      ),
      const SizedBox(height: 6),
      Text(r.summary),
      if (r.signals.isNotEmpty) ...[
        const SizedBox(height: 8),
        for (final s in r.signals)
          Padding(
            padding: const EdgeInsets.only(bottom: 2),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  s.effect == 'FAVOR' ? Icons.arrow_upward : s.effect == 'CONTRA' ? Icons.arrow_downward : Icons.remove,
                  size: 14,
                  color: s.effect == 'CONTRA' ? _levelColor(context, 'RED') : s.effect == 'FAVOR' ? _levelColor(context, 'GREEN') : scheme.onSurfaceVariant,
                ),
                const SizedBox(width: 6),
                Expanded(child: Text(s.reason, style: const TextStyle(fontSize: 13))),
              ],
            ),
          ),
      ],
      if (r.missing.isNotEmpty) ...[
        const SizedBox(height: 6),
        Text('Te falta: ${[for (final m in r.missing) readinessMissingText[m] ?? m].join(', ')}', style: TextStyle(fontSize: 13, color: scheme.onSurfaceVariant)),
      ],
      const SizedBox(height: 12),
      Text('¿Cómo te sientes hoy?', style: TextStyle(fontSize: 13, color: scheme.onSurfaceVariant)),
      Wrap(
        spacing: 6,
        children: [
          for (var mood = 1; mood <= 5; mood++)
            Semantics(
              container: true,
              excludeSemantics: true,
              button: true,
              selected: mood == savedMood,
              label: 'Ánimo $mood de 5',
              onTap: () => _save(mood: mood),
              child: ActionChip(
                key: ValueKey('mood-$mood'),
                label: Text('$mood'),
                tooltip: 'Ánimo $mood de 5',
                materialTapTargetSize: MaterialTapTargetSize.padded,
                visualDensity: VisualDensity.standard,
                onPressed: () => _save(mood: mood),
              ),
            ),
        ],
      ),
      const SizedBox(height: 4),
      Row(
        children: [
          Expanded(
            child: TextField(
              key: const ValueKey('sleep-field'),
              controller: _sleep,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(isDense: true, labelText: 'Horas dormidas'),
              onSubmitted: (_) => _saveSleep(),
            ),
          ),
          const SizedBox(width: 8),
          OutlinedButton(onPressed: _saveSleep, child: const Text('Guardar')),
        ],
      ),
      if (_saveError != null) Padding(padding: const EdgeInsets.only(top: 6), child: Text(_saveError!, style: TextStyle(color: scheme.error, fontSize: 13))),
      if (canPropose && widget.canAdjust) ...[
        const Divider(height: 24),
        if (_decision == null) ...[
          Text('Propuesta: ${readinessAdjustText(proposal)}.'),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            children: [
              FilledButton(
                onPressed: () {
                  setState(() => _decision = 'applied');
                  widget.onApply(proposal);
                },
                child: const Text('Aplicar'),
              ),
              OutlinedButton(onPressed: () => setState(() => _decision = 'kept'), child: const Text('Mantener mi plan')),
            ],
          ),
        ] else
          Text(_decision == 'applied' ? 'Hecho: ${readinessAdjustText(proposal)}.' : 'Sigues con tu plan original.'),
      ],
      if (r.note.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 10), child: Text(r.note, style: TextStyle(fontSize: 11, color: scheme.onSurfaceVariant))),
    ];
  }
}
