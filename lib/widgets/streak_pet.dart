import 'package:flutter/material.dart';

import '../models/progress.dart';
import '../screens/pet_screen.dart';
import '../theme/app_palette.dart';
import '../utils/streak_pet.dart';
import 'mascot_art.dart';
import 'pet/pet_texts.dart';

// La mascota en una fila, con la elegida por cada usuario. Al tocarla se abre «Tu mascota»,
// que es donde está todo: cómo crece y con cuál se identifica
class StreakPet extends StatefulWidget {
  final ProgressSummary summary;
  // Con el id se lee la especie elegida
  final String? userId;

  const StreakPet({super.key, required this.summary, this.userId});

  @override
  State<StreakPet> createState() => _StreakPetState();
}

class _StreakPetState extends State<StreakPet> {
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
  void didUpdateWidget(StreakPet old) {
    super.didUpdateWidget(old);
    if (old.userId != widget.userId) _loadSpecies();
  }

  Future<void> _loadSpecies() async {
    final userId = widget.userId;
    if (userId == null) return;
    final species = await loadPetSpecies(userId);
    if (mounted) setState(() => _species = species);
  }

  void _open() => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => PetScreen(summary: widget.summary, userId: widget.userId)));

  @override
  Widget build(BuildContext context) {
    final name = petSpeciesNames[_species]!;
    final weeks = widget.summary.weeklyStreak;
    final muted = TextStyle(color: context.palette.inkMuted);
    final streak = switch (weeks) {
      0 => '0 semanas de racha. Cumple tu objetivo esta semana para que nazca tu mascota',
      1 => 'Llevas 1 semana de racha',
      _ => 'Llevas $weeks semanas de racha',
    };

    return Semantics(
      button: true,
      label: petSemanticLabel(_species, widget.summary),
      excludeSemantics: true,
      onTap: _open,
      child: InkWell(
        onTap: _open,
        borderRadius: BorderRadius.circular(16),
        child: Row(
          children: [
            MascotIllustration(species: _species, stage: petStage(weeks), size: 72, animate: false),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(name, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w700)),
                  Text(petNames[petStage(weeks)]!, style: muted),
                  Text(streak, style: muted),
                ],
              ),
            ),
            const Icon(Icons.chevron_right),
          ],
        ),
      ),
    );
  }
}
