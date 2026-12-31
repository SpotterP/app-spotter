import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/progress.dart';
import '../models/readiness.dart';
import '../providers/auth_provider.dart';
import '../services/health_sync_service.dart';
import '../services/readiness_service.dart';
import '../theme/app_colors.dart';
import '../utils/meal_math.dart';
import 'tick_ring_gauge.dart';
import 'chrome_card.dart';

// La tarjeta de "Readiness" al empezar a entrenar: una señal verde, amarilla o roja con una explicación
// breve, los datos que la han provocado y una propuesta de intensidad que Marta acepta o no.
// Si faltan datos, o la API no responde, lo dice y no bloquea nada: puede entrenar igualmente.
// Marta puede apuntar aquí cómo se siente (ánimo de 1 a 5) y las horas que ha dormido.
// El formulario solo se monta mientras el día no tenga esos datos guardados: una vez rellenado,
// no se vuelve a mostrar y en su lugar se ve el resumen del día con lo guardado y lo que falta.
// Si da permiso, el sueño y el HRV de anoche se leen de Health Connect (Android) o de Apple Salud (iPhone).
class ReadinessCard extends StatefulWidget {
  // Si el entrenamiento tiene series previstas que se puedan ajustar. Sin ellas solo se informa
  final bool canAdjust;
  // Se llama al aceptar la propuesta (REDUCE o INCREASE_MODERATE)
  final ValueChanged<String> onApply;
  // El servicio que lee la app de salud. Por defecto, el real; los tests ponen uno falso
  final HealthSyncService? healthService;

  const ReadinessCard({super.key, required this.canAdjust, required this.onApply, this.healthService});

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
  late final HealthSyncService _health = widget.healthService ?? HealthSyncService();
  // Si se puede leer el sueño y el HRV del móvil, y lo que ha pasado al importarlos
  RestAccess _access = RestAccess.unavailable;
  String? _importNotice;
  final _sleep = TextEditingController();

  bool get _ios => defaultTargetPlatform == TargetPlatform.iOS;
  String get _appName => _ios ? 'Apple Salud' : 'Health Connect';

  String get _today => localDay(DateTime.now());

  @override
  void initState() {
    super.initState();
    _start();
  }

  Future<void> _start() async {
    await _load();
    final access = await _health.restAccess();
    if (!mounted) return;
    setState(() => _access = access);
    if (access == RestAccess.allowed) await _import();
  }

  // Marta pulsa el botón: se le pide el permiso y, si lo da, se importa la última noche
  Future<void> _askPermission() async {
    final access = await _health.requestRest();
    if (!mounted) return;
    setState(() {
      _access = access;
      _importNotice = access == RestAccess.allowed ? null : 'No has dado permiso para leer tu descanso. Puedes apuntar tus horas a mano.';
    });
    if (access == RestAccess.allowed) await _import();
  }

  bool get _needsSleep => _readiness?.missing.contains('sleep') ?? false;
  bool get _needsHrv => _readiness?.missing.contains('hrv') ?? false;

  // Trae de la app de salud el sueño y el HRV de anoche. Solo lo que falte hoy, para no cambiar
  // lo que Marta haya apuntado a mano
  Future<void> _import() async {
    if (!_needsSleep && !_needsHrv) return;
    final auth = context.read<AuthProvider>();

    try {
      final night = await _health.lastNight(DateTime.now());
      final sleep = _needsSleep ? night.sleepHours : null;
      final hrv = _needsHrv ? night.hrvMs : null;
      final found = [if (sleep != null) '${formatGrams(sleep)} h de sueño', if (hrv != null) 'HRV de $hrv ms'];
      final notFound = [if (_needsSleep && sleep == null) 'sueño', if (_needsHrv && hrv == null) 'HRV'];

      if (found.isNotEmpty) await ReadinessService.saveSignals(auth, _today, sleepHours: sleep, hrvMs: hrv, source: _ios ? 'APPLE_HEALTH' : 'HEALTH_CONNECT');
      if (!mounted) return;
      setState(() {
        _importNotice = [
          if (found.isNotEmpty) 'Importado de $_appName: ${found.join(' y ')}.',
          if (notFound.isNotEmpty) '$_appName no tiene ${notFound.join(' ni ')} de anoche.',
          // Apple no dice si el permiso está quitado: solo se ve que no llega el dato
          if (notFound.isNotEmpty && _ios) 'Si no has dado permiso a Spotter, puedes cambiarlo en la app Salud.',
        ].join(' ');
      });
      if (found.isNotEmpty) await _load();
    } catch (_) {
      if (!mounted) return;
      setState(() => _importNotice = 'No se ha podido importar tu descanso de $_appName. Puedes apuntar tus horas a mano.');
    }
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

  // Una cuenta hecha del día: lo que ya se guardó, sin formulario que volver a rellenar
  Widget _savedChip(BuildContext context, String text) {
    final scheme = Theme.of(context).colorScheme;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(color: scheme.surfaceContainerHighest, borderRadius: BorderRadius.circular(8)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.check, size: 14, color: _levelColor(context, 'GREEN')),
          const SizedBox(width: 6),
          Text(text, style: const TextStyle(fontSize: 13)),
        ],
      ),
    );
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

  double _levelValue(String? level) => switch (level) {
        'GREEN' => 1.0,
        'YELLOW' => 0.62,
        'RED' => 0.28,
        _ => 0.0,
      };

  String _levelShortText(String? level) => switch (level) {
        'GREEN' => 'OK',
        'YELLOW' => 'MED',
        'RED' => 'BAJA',
        _ => '—',
      };

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return ChromeCard(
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
              TextButton(onPressed: _start, child: const Text('Reintentar')),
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
    // El ánimo y las horas ya apuntados hoy vuelven de la API como señales
    final savedMood = r.signals.where((s) => s.key == 'mood').firstOrNull?.value.toInt();
    final savedSleep = r.signals.where((s) => s.key == 'sleep').firstOrNull?.value.toDouble();
    // El día ya está rellenado (ánimo y horas guardados): el formulario no se vuelve a montar
    final dayFilled = savedMood != null && savedSleep != null;

    return [
      Row(
        children: [
          ExcludeSemantics(
            child: TickRingGauge(
              value: _levelValue(r.level),
              valueText: _levelShortText(r.level),
              size: 56,
              strokeWidth: 5,
              tickCount: 24,
              tickLength: 3,
              progressColor: color,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(_levelText(r.level), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                const SizedBox(height: 2),
                Text(r.summary),
              ],
            ),
          ),
        ],
      ),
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
      const SizedBox(height: 8),
      if (dayFilled)
        // El día ya tiene ánimo y horas guardados: se enseña el resumen con lo guardado
        // y, arriba, lo que falta (como el HRV). Nada de formulario que volver a rellenar
        Wrap(
          spacing: 8,
          runSpacing: 6,
          children: [
            _savedChip(context, 'Ánimo $savedMood de 5'),
            _savedChip(context, '${formatGrams(savedSleep)} h de sueño'),
          ],
        )
      else ...[
        Text('¿Cómo te sientes hoy?', style: TextStyle(fontSize: 13, color: scheme.onSurfaceVariant)),
        // Los cinco botones del ánimo reparten el ancho de la tarjeta en una sola fila:
        // el Wrap de antes dejaba un hueco muerto a la derecha del botón 5
        Row(
          children: [
            for (var mood = 1; mood <= 5; mood++) ...[
              if (mood > 1) const SizedBox(width: 8),
              Expanded(
                child: Semantics(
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
              ),
            ],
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
      ],
      if (_access == RestAccess.notAllowed && (_needsSleep || _needsHrv))
        TextButton.icon(
          onPressed: _askPermission,
          icon: const Icon(Icons.bedtime_outlined),
          label: Text('Importar sueño y HRV de $_appName'),
        ),
      if (_importNotice != null) Padding(padding: const EdgeInsets.only(top: 6), child: Text(_importNotice!, style: TextStyle(fontSize: 13, color: scheme.onSurfaceVariant))),
      if (_saveError != null) Padding(padding: const EdgeInsets.only(top: 6), child: Text(_saveError!, style: TextStyle(color: scheme.error, fontSize: 13))),
      if (canPropose && widget.canAdjust) ...[
        const Divider(height: 16),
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
