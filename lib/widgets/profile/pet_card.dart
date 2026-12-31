import 'package:flutter/material.dart';

import '../../models/progress.dart';
import '../../theme/app_palette.dart';
import '../../utils/streak_pet.dart';
import '../kit/kit.dart';
import '../mascot_art.dart';

// La tarjeta de la mascota: su dibujo, el nombre, la etapa y las semanas seguidas
class PetCard extends StatefulWidget {
  const PetCard({super.key, required this.summary, required this.userId, required this.failed, required this.onOpen, required this.onRetry});

  // Null mientras carga o si ha fallado
  final ProgressSummary? summary;
  final String? userId;
  final bool failed;
  final VoidCallback onOpen;
  final VoidCallback onRetry;

  @override
  State<PetCard> createState() => _PetCardState();
}

class _PetCardState extends State<PetCard> {
  PetSpecies _species = PetSpecies.osi;

  @override
  void initState() {
    super.initState();
    _loadSpecies();
    petSpeciesRevision.addListener(_loadSpecies);
  }

  @override
  void dispose() {
    petSpeciesRevision.removeListener(_loadSpecies);
    super.dispose();
  }

  @override
  void didUpdateWidget(PetCard old) {
    super.didUpdateWidget(old);
    if (old.userId != widget.userId) _loadSpecies();
  }

  Future<void> _loadSpecies() async {
    final userId = widget.userId;
    if (userId == null) return;
    final species = await loadPetSpecies(userId);
    if (mounted) setState(() => _species = species);
  }

  @override
  Widget build(BuildContext context) {
    final summary = widget.summary;
    if (summary == null) {
      return MetalSurface(
        metal: Metal.plain,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            KitRow(title: 'Tu mascota', subtitle: widget.failed ? 'No se ha podido cargar' : 'Cargando…', last: true),
            if (widget.failed) MetalButton(label: 'Reintentar', height: 44, onPressed: widget.onRetry),
          ],
        ),
      );
    }

    final muted = TextStyle(fontSize: 15, height: 1.35, color: context.palette.inkMuted);
    final weeks = summary.weeklyStreak;
    final stage = petStage(weeks);
    final name = petSpeciesNames[_species]!;
    final streak = switch (weeks) {
      0 => 'Cumple tu semana para que nazca',
      1 => '1 semana seguida',
      _ => '$weeks semanas seguidas',
    };

    return Semantics(
      button: true,
      label: 'Tu mascota: $name, ${petNames[stage]}, $streak',
      excludeSemantics: true,
      onTap: widget.onOpen,
      child: MetalSurface(
        metal: Metal.steel,
        radius: 28,
        onTap: widget.onOpen,
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            MascotIllustration(species: _species, stage: stage, size: 92, animate: false),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(name, style: displayStyle(context, size: 26)),
                  Text(petNames[stage]!, style: muted),
                  Text(streak, style: muted),
                ],
              ),
            ),
            Icon(Icons.chevron_right, color: context.palette.inkMuted),
          ],
        ),
      ),
    );
  }
}
