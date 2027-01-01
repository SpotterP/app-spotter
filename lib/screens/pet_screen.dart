import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../models/progress.dart';
import '../providers/auth_provider.dart';
import '../services/pet_service.dart';
import '../theme/app_palette.dart';
import '../utils/streak_pet.dart';
import '../widgets/chrome_scaffold.dart';
import '../widgets/kit/kit.dart';
import '../widgets/pet/pet_grid.dart';
import '../widgets/pet/pet_hero.dart';
import '../widgets/pet/pet_stages.dart';

// «Tu mascota»: quién es, cómo crece y con cuál se identifica cada uno
class PetScreen extends StatelessWidget {
  const PetScreen({super.key, required this.summary, required this.userId});

  final ProgressSummary summary;
  // Sin él, la elección no se guarda
  final String? userId;

  @override
  Widget build(BuildContext context) {
    return ChromeScaffold(
      appBar: AppBar(title: Text('TU MASCOTA', semanticsLabel: 'Tu mascota', style: displayStyle(context, size: 24))),
      body: SafeArea(top: false, bottom: false, child: _PetBody(summary: summary, userId: userId)),
    );
  }
}

class _PetBody extends StatefulWidget {
  const _PetBody({required this.summary, required this.userId});

  final ProgressSummary summary;
  final String? userId;

  @override
  State<_PetBody> createState() => _PetBodyState();
}

class _PetBodyState extends State<_PetBody> {
  final _scroll = ScrollController();
  PetSpecies _species = PetSpecies.osi;
  // La familia que se está mirando; sin tocar el selector, la de la elegida
  PetFamily? _family;
  int _cheer = 0;

  @override
  void initState() {
    super.initState();
    _load();
    petSpeciesRevision.addListener(_load);
  }

  @override
  void didUpdateWidget(_PetBody old) {
    super.didUpdateWidget(old);
    if (old.userId != widget.userId) _load();
  }

  @override
  void dispose() {
    petSpeciesRevision.removeListener(_load);
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final userId = widget.userId;
    if (userId == null) return;
    final species = await loadPetSpecies(userId);
    if (mounted) setState(() => _species = species);
  }

  // Se guarda al momento, se sube arriba y la nueva saluda con un salto
  Future<void> _choose(PetSpecies species) async {
    HapticFeedback.selectionClick();
    setState(() {
      _species = species;
      _family = petFamily(species);
    });
    if (widget.userId != null) {
      unawaited(savePetSpecies(widget.userId!, species));
      // También en la cuenta, para mantenerla al entrar en otro dispositivo (app-spotter#364).
      // Con read<>?: el provider puede no estar si la pantalla se usa sin sesión
      final auth = context.read<AuthProvider?>();
      if (auth != null) unawaited(PetService.saveAccountPet(auth, species).catchError((_) {}));
    }
    if (reducedMotion(context)) {
      _scroll.jumpTo(0);
      return;
    }
    await _scroll.animateTo(0, duration: const Duration(milliseconds: 420), curve: Curves.easeInOutCubic);
    if (mounted) setState(() => _cheer++);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final stage = petStage(widget.summary.weeklyStreak);
    final family = _family ?? petFamily(_species);
    final goal = widget.summary.weeklyGoal;

    return SingleChildScrollView(
      controller: _scroll,
      // El hueco del borde de abajo va dentro, para que la lista llegue hasta el final de la pantalla
      padding: EdgeInsets.fromLTRB(16, 8, 16, 24 + MediaQuery.paddingOf(context).bottom),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          PetHero(species: _species, summary: widget.summary, cheer: _cheer),
          const SectionTitle('Cómo crece'),
          PetStagesRow(species: _species, stage: stage),
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 14, 4, 0),
            child: Text(
              'Cuenta las semanas seguidas en las que cumples tu objetivo de ${goal == 1 ? '1 día' : '$goal días'}. Da igual cuánto peso levantes.',
              style: TextStyle(color: p.inkMuted),
            ),
          ),
          const SectionTitle('¿Con cuál te identificas?'),
          PillSelector<PetFamily>(
            semanticLabel: 'Tipo de mascota',
            options: [
              for (final option in PetFamily.values) PillOption(option, petFamilyNames[option]!, key: ValueKey('family-${option.name}')),
            ],
            value: family,
            onChanged: (value) => setState(() => _family = value),
          ),
          const SizedBox(height: 14),
          PetGrid(family: family, selected: _species, onSelected: _choose),
        ],
      ),
    );
  }
}
