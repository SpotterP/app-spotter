import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/progress.dart';
import '../theme/app_colors.dart';
import '../utils/streak_pet.dart';
import 'health_buffer_bar.dart';
import 'mascot_art.dart';

// La mascota de Marta: crece con las semanas seguidas cumpliendo su objetivo (weeklyStreak del resumen).
// La última etapa que vio se guarda en el móvil, una por usuario, para avisar una sola vez cuando crece.
class StreakPet extends StatefulWidget {
  final ProgressSummary summary;
  // Con el id se guardan la etapa vista y la especie elegida. Sin él, la elección no se guarda
  final String? userId;

  const StreakPet({super.key, required this.summary, this.userId});

  @override
  State<StreakPet> createState() => _StreakPetState();
}

class _StreakPetState extends State<StreakPet> {
  // Última etapa que vio el usuario antes de abrir la pantalla
  PetStage? _seen;
  PetSpecies _species = PetSpecies.osi;

  String get _key => 'petStage.${widget.userId}';

  @override
  void initState() {
    super.initState();
    _loadSeen();
    _loadSpecies();
    petSpeciesRevision.addListener(_loadSpecies);
  }

  @override
  void dispose() {
    petSpeciesRevision.removeListener(_loadSpecies);
    super.dispose();
  }

  @override
  void didUpdateWidget(StreakPet old) {
    super.didUpdateWidget(old);
    if (old.userId != widget.userId) _loadSpecies();
    final before = petStage(old.summary.weeklyStreak);
    final now = petStage(widget.summary.weeklyStreak);
    // Si la etapa cambia con la pantalla abierta (por ejemplo al guardar un entreno), la de antes pasa a ser la vista
    if (before != now) {
      setState(() => _seen = before);
      _saveStage();
    }
  }

  Future<void> _loadSeen() async {
    if (widget.userId == null) return;
    final prefs = await SharedPreferences.getInstance();
    final text = prefs.getString(_key);
    if (!mounted) return;
    setState(() => _seen = PetStage.values.where((s) => s.name == text).firstOrNull);
    _saveStage();
  }

  Future<void> _saveStage() async {
    if (widget.userId == null) return;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key, petStage(widget.summary.weeklyStreak).name);
  }

  Future<void> _loadSpecies() async {
    final userId = widget.userId;
    if (userId == null) return;
    final species = await loadPetSpecies(userId);
    if (mounted) setState(() => _species = species);
  }

  Future<void> _chooseSpecies() async {
    final stage = petStage(widget.summary.weeklyStreak);
    // En el huevo no se distingue la especie: se enseña el cachorro
    final preview = stage == PetStage.egg ? PetStage.baby : stage;
    final chosen = await showModalBottomSheet<PetSpecies>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (context) => _SpeciesSheet(selected: _species, stage: preview),
    );
    if (chosen == null || !mounted) return;
    setState(() => _species = chosen);
    if (widget.userId != null) await savePetSpecies(widget.userId!, chosen);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final summary = widget.summary;
    final stage = petStage(summary.weeklyStreak);
    final weeks = summary.weeklyStreak;
    final left = weeksToNextStage(weeks);
    final next = left == null
        ? '¡Nivel máximo alcanzado!'
        : '${left == 1 ? 'Te falta 1 semana' : 'Te faltan $left semanas'} para evolucionar a ${petNames[PetStage.values[stage.index + 1]]}';
    final streak = weeks == 1 ? '1 semana de racha' : '$weeks semanas de racha';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            MascotIllustration(
              species: _species,
              stage: stage,
              size: 88,
              semanticLabel: '${petSpeciesNames[_species]}, etapa ${petNames[stage]}. $streak. $next',
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Semantics(
                        header: true,
                        child: Text(petSpeciesNames[_species]!, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
                        decoration: BoxDecoration(color: scheme.primaryContainer, borderRadius: BorderRadius.circular(12)),
                        child: Text(petNames[stage]!, style: TextStyle(color: scheme.onPrimaryContainer, fontWeight: FontWeight.bold)),
                      ),
                    ],
                  ),
                  Text(
                    weeks == 0
                        ? '0 semanas de racha. Cumple tu objetivo esta semana para que nazca tu mascota'
                        : 'Llevas $streak',
                  ),
                  Text(
                    'Esta semana: ${summary.weekSessions} de ${summary.weeklyGoal} entrenos',
                    style: TextStyle(color: scheme.onSurfaceVariant),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        HealthBufferBar(
          value: petProgress(weeks),
          height: 10,
          semanticsLabel: 'Progreso hacia la siguiente etapa, ${(petProgress(weeks) * 100).round()} %',
        ),
        const SizedBox(height: 4),
        Text(next, style: TextStyle(color: scheme.onSurfaceVariant)),
        const SizedBox(height: 10),
        _StreakFlameStrip(weeks: weeks),
        if (petGrew(_seen, stage)) ...[
          const SizedBox(height: 8),
          _BannerEntrance(
            child: Semantics(
              liveRegion: true,
              child: Text(
                '¡Tu mascota ha crecido! Ahora es ${petNames[stage]!.toLowerCase()}',
                style: TextStyle(fontWeight: FontWeight.bold, color: scheme.onSurface),
              ),
            ),
          ),
        ],
        const SizedBox(height: 8),
        OutlinedButton.icon(
          onPressed: _chooseSpecies,
          style: OutlinedButton.styleFrom(minimumSize: const Size(48, 48)),
          icon: const Icon(Icons.swap_horiz),
          label: const Text('Cambiar compañero'),
        ),
      ],
    );
  }
}

// La franja de las últimas 7 semanas de racha: una llama encendida (ámbar de la marca) por cada
// semana cumplida y apagada por las que faltan, con un punto activo bajo la semana actual.
// Cada llama entra con un pequeño salto escalonado; con "menos movimiento" salen quietas.
class _StreakFlameStrip extends StatelessWidget {
  final int weeks;

  const _StreakFlameStrip({required this.weeks});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final flame = dark ? AppColors.darkFigureIntensity[3] : AppColors.lightFigureIntensity[3];
    final muted = scheme.onSurfaceVariant.withValues(alpha: 0.35);
    final lit = weeks.clamp(0, 7);
    final reduced = MediaQuery.disableAnimationsOf(context);

    return Semantics(
      label: 'Racha: $lit de las últimas 7 semanas con el objetivo cumplido',
      excludeSemantics: true,
      child: Row(
        children: [
          for (var i = 0; i < 7; i++)
            Expanded(
              child: _FlameCell(
                index: i,
                lit: i >= 7 - lit,
                active: i == 6 && lit > 0,
                color: flame,
                muted: muted,
                reduced: reduced,
              ),
            ),
        ],
      ),
    );
  }
}

// Una llama de la franja con su punto activo debajo (solo la semana actual)
class _FlameCell extends StatelessWidget {
  final int index;
  final bool lit;
  final bool active;
  final Color color;
  final Color muted;
  final bool reduced;

  const _FlameCell({required this.index, required this.lit, required this.active, required this.color, required this.muted, required this.reduced});

  @override
  Widget build(BuildContext context) {
    Widget flame = Icon(Icons.local_fire_department, size: 20, color: lit ? color : muted);
    if (!reduced) {
      // Escalón por posición: las llamas de la izquierda entran primero
      flame = TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: const Duration(milliseconds: 450),
        curve: Interval((index * 0.08).clamp(0.0, 0.8), 1.0, curve: Curves.easeOutBack),
        builder: (context, t, child) => Opacity(
          opacity: t.clamp(0.0, 1.0),
          child: Transform.scale(scale: 0.6 + 0.4 * t, child: child),
        ),
        child: flame,
      );
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        flame,
        const SizedBox(height: 3),
        SizedBox(
          width: 4,
          height: 4,
          child: active
              ? Container(key: const ValueKey('streak-active-dot'), decoration: BoxDecoration(color: color, shape: BoxShape.circle))
              : null,
        ),
      ],
    );
  }
}

// Entrada suave (opacidad + escala) del aviso de crecimiento de la mascota
class _BannerEntrance extends StatelessWidget {
  final Widget child;

  const _BannerEntrance({required this.child});

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) return child;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 400),
      curve: Curves.easeOutCubic,
      builder: (context, t, _) => Opacity(
        opacity: t,
        child: Transform.scale(scale: 0.92 + 0.08 * t, child: child),
      ),
    );
  }
}

class _SpeciesSheet extends StatelessWidget {
  final PetSpecies selected;
  final PetStage stage;

  const _SpeciesSheet({required this.selected, required this.stage});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Semantics(header: true, child: Text('Elige tu compañero', style: Theme.of(context).textTheme.titleLarge)),
            const SizedBox(height: 8),
            for (final species in PetSpecies.values)
              ListTile(
                selected: species == selected,
                selectedTileColor: scheme.surfaceContainerHighest,
                selectedColor: scheme.onSurface,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                minVerticalPadding: 8,
                leading: ExcludeSemantics(child: MascotIllustration(species: species, stage: stage, size: 56, animate: false)),
                title: Text(petSpeciesNames[species]!, style: const TextStyle(fontWeight: FontWeight.bold)),
                subtitle: Text(petSpeciesDescriptions[species]!),
                trailing: species == selected ? const Icon(Icons.check_circle) : null,
                onTap: () => Navigator.of(context).pop(species),
              ),
          ],
        ),
      ),
    );
  }
}
