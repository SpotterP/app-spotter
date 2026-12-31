import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/progress.dart';
import '../../models/readiness.dart';
import '../../providers/auth_provider.dart';
import '../../services/health_sync_service.dart';
import '../../services/readiness_service.dart';
import '../../utils/streak_pet.dart';
import '../kit/kit.dart';
import '../mascot_art.dart';
import 'mood_sheets.dart';
import 'rest_import.dart';

// "¿Cómo vienes hoy?" en Entrenar: las cinco caras de tu mascota y, al tocar una, las horas de sueño.
// Con el ánimo y el sueño del día ya guardados no se vuelve a preguntar: queda una línea con lo que significa.
class MoodCard extends StatefulWidget {
  // Semanas de racha, para la etapa de la mascota
  final int weeklyStreak;
  // Por defecto el real; los tests ponen uno falso
  final HealthSyncService? healthService;

  const MoodCard({super.key, this.weeklyStreak = 0, this.healthService});

  @override
  State<MoodCard> createState() => _MoodCardState();
}

class _MoodCardState extends State<MoodCard> {
  late final HealthSyncService _health = widget.healthService ?? HealthSyncService();
  Readiness? _readiness;
  bool _failed = false;
  RestAccess _access = RestAccess.unavailable;
  PetSpecies _species = PetSpecies.osi;
  // Aviso de la importación o del guardado
  String? _notice;

  String get _today => localDay(DateTime.now());

  double? _signal(String key) => _readiness?.signals.where((s) => s.key == key).firstOrNull?.value.toDouble();

  bool get _needsSleep => _readiness?.missing.contains('sleep') ?? false;
  bool get _needsHrv => _readiness?.missing.contains('hrv') ?? false;

  @override
  void initState() {
    super.initState();
    _start();
    _loadSpecies();
    petSpeciesRevision.addListener(_loadSpecies);
  }

  @override
  void dispose() {
    petSpeciesRevision.removeListener(_loadSpecies);
    super.dispose();
  }

  Future<void> _loadSpecies() async {
    final userId = context.read<AuthProvider>().user?.id;
    if (userId == null) return;
    final species = await loadPetSpecies(userId);
    if (mounted) setState(() => _species = species);
  }

  Future<void> _start() async {
    await _load();
    final access = await _health.restAccess();
    if (!mounted) return;
    setState(() => _access = access);
    if (access == RestAccess.allowed) await _import();
  }

  Future<void> _load() async {
    final auth = context.read<AuthProvider>();
    if (_failed) setState(() => _failed = false);
    try {
      final readiness = await ReadinessService.today(auth, _today);
      if (mounted) setState(() => _readiness = readiness);
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  Future<void> _import() async {
    if (!_needsSleep && !_needsHrv) return;
    final result = await importLastNight(context.read<AuthProvider>(), _health, _today, needsSleep: _needsSleep, needsHrv: _needsHrv);
    if (!mounted) return;
    setState(() => _notice = result.notice);
    if (result.found) await _load();
  }

  // "Leerlo de Salud": si falta el permiso se pide antes
  Future<void> _readHealth() async {
    if (_access != RestAccess.allowed) {
      final access = await _health.requestRest();
      if (!mounted) return;
      setState(() {
        _access = access;
        _notice = access == RestAccess.allowed ? null : 'No has dado permiso para leer tu descanso. Puedes apuntar tus horas a mano.';
      });
      if (access != RestAccess.allowed) return;
    }
    await _import();
  }

  Future<bool> _save({int? mood, double? sleepHours}) async {
    final auth = context.read<AuthProvider>();
    setState(() => _notice = null);
    try {
      await ReadinessService.saveSignals(auth, _today, mood: mood, sleepHours: sleepHours);
    } catch (_) {
      if (mounted) setState(() => _notice = 'No se ha podido guardar el dato. Prueba otra vez.');
      return false;
    }
    if (mounted) await _load();
    return mounted;
  }

  // Se guarda el ánimo y, si aún no hay horas de sueño, se preguntan
  Future<void> _pickMood(int mood) async {
    if (!await _save(mood: mood) || !mounted || _signal('sleep') != null) return;

    final choice = await askSleep(
      context,
      species: _species,
      stage: petStage(widget.weeklyStreak),
      mood: mood,
      canReadHealth: _access != RestAccess.unavailable,
    );
    if (choice == null || !mounted) return;
    if (choice.fromHealth) {
      await _readHealth();
    } else {
      await _save(sleepHours: choice.hours);
    }
  }

  @override
  Widget build(BuildContext context) {
    final r = _readiness;
    final mood = _signal('mood')?.toInt();
    final sleep = _signal('sleep');
    final canImport = _access == RestAccess.notAllowed && (_needsSleep || _needsHrv);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (r != null && mood != null && sleep != null)
          Padding(padding: const EdgeInsets.only(top: 12), child: _filled(r, mood, sleep, canImport))
        else ...[
          const SectionTitle('¿Cómo vienes hoy?'),
          if (_failed && r == null)
            MetalSurface(
              metal: Metal.plain,
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  const Text('No hemos podido ver cómo vienes hoy. Puedes entrenar igualmente.'),
                  TextButton(onPressed: _start, child: const Text('Reintentar')),
                ],
              ),
            )
          else
            _faces(mood, loading: r == null),
          if (canImport)
            TextButton.icon(onPressed: _readHealth, icon: const Icon(Icons.favorite_border), label: Text('Importar sueño y HRV de $healthAppName')),
        ],
        if (_notice != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 8, 4, 0),
            child: Semantics(liveRegion: true, child: Text(_notice!, style: Theme.of(context).textTheme.bodySmall)),
          ),
      ],
    );
  }

  Widget _faces(int? selected, {required bool loading}) {
    final stage = petStage(widget.weeklyStreak);

    return MetalSurface(
      metal: Metal.plain,
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (var mood = 1; mood <= 5; mood++)
            Expanded(
              child: Semantics(
                key: ValueKey('mood-$mood'),
                container: true,
                button: true,
                selected: mood == selected,
                label: 'Ánimo $mood de 5, ${moodNames[mood - 1]}',
                excludeSemantics: true,
                onTap: loading ? null : () => _pickMood(mood),
                child: InkWell(
                  borderRadius: BorderRadius.circular(18),
                  onTap: loading ? null : () => _pickMood(mood),
                  child: Opacity(
                    opacity: selected == null || selected == mood ? 1 : 0.45,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Column(
                        children: [
                          FittedBox(fit: BoxFit.scaleDown, child: MascotFace(species: _species, stage: stage, mood: mood, size: 52)),
                          const SizedBox(height: 4),
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(moodNames[mood - 1], maxLines: 1, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _filled(Readiness r, int mood, double sleep, bool canImport) {
    return KitRow(
      leading: MascotFace(species: _species, stage: petStage(widget.weeklyStreak), mood: mood.clamp(1, 5), size: 46),
      title: '${moodNames[mood.clamp(1, 5) - 1]}, ${sleepText(sleep)} de sueño',
      subtitle: readinessMeaning(r),
      trailing: const Icon(Icons.chevron_right),
      onTap: () => showReadinessDetail(context, r, onImport: canImport ? _readHealth : null),
      last: true,
    );
  }
}
