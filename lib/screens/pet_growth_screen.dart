import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/progress.dart';
import '../theme/app_palette.dart';
import '../utils/streak_pet.dart';
import '../widgets/kit/kit.dart';
import '../widgets/pet/pet_evolution.dart';

// Enseña que la mascota ha crecido, una vez por etapa. La última etapa vista se guarda por usuario:
// la primera vez solo se apunta, y si la racha baja se apunta la nueva sin enseñar nada
Future<void> showPetGrowthIfNeeded(BuildContext context, {required ProgressSummary summary, required String? userId}) async {
  if (userId == null) return;
  final stage = petStage(summary.weeklyStreak);
  final PetSpecies species;
  final PetStage? seen;
  try {
    final prefs = await SharedPreferences.getInstance();
    species = await loadPetSpecies(userId);
    // Si la pantalla ya no está, no se apunta: se enseñará la próxima vez
    if (!context.mounted) return;
    final key = 'petStage.$userId';
    seen = PetStage.values.asNameMap()[prefs.getString(key)];
    if (seen != stage) await prefs.setString(key, stage.name);
  } catch (_) {
    // Sin lo guardado no hay celebración; lo demás sigue igual
    return;
  }
  if (seen == null || !petGrew(seen, stage) || !context.mounted) return;

  final time = reducedMotion(context) ? Duration.zero : const Duration(milliseconds: 250);
  await Navigator.of(context, rootNavigator: true).push(PageRouteBuilder<void>(
    fullscreenDialog: true,
    transitionDuration: time,
    reverseTransitionDuration: time,
    pageBuilder: (context, _, __) => _PetGrowthScreen(species: species, from: seen!, to: stage, weeks: summary.weeklyStreak),
    transitionsBuilder: (context, animation, __, child) => FadeTransition(opacity: animation, child: child),
  ));
}

class _PetGrowthScreen extends StatefulWidget {
  const _PetGrowthScreen({required this.species, required this.from, required this.to, required this.weeks});

  final PetSpecies species;
  final PetStage from, to;
  final int weeks;

  @override
  State<_PetGrowthScreen> createState() => _PetGrowthScreenState();
}

class _PetGrowthScreenState extends State<_PetGrowthScreen> with SingleTickerProviderStateMixin {
  late final _clock = AnimationController(vsync: this, duration: evolutionTime)
    ..addStatusListener((status) {
      if (status == AnimationStatus.completed) _finish();
    });
  bool _done = false;
  bool _still = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _still = reducedMotion(context);
    if (_still) {
      _clock.stop();
      _done = true;
    } else if (!_done && !_clock.isAnimating) {
      _clock.forward();
    }
  }

  void _finish() {
    if (_done) return;
    HapticFeedback.mediumImpact();
    setState(() => _done = true);
  }

  void _skip() {
    _clock.value = 1;
    _finish();
  }

  @override
  void dispose() {
    _clock.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ink = onMetal(context, Metal.gold);
    final name = petSpeciesNames[widget.species]!;
    final stage = petNames[widget.to]!.toLowerCase();
    final title = widget.from == PetStage.egg ? 'Ha nacido $name' : '$name ya es $stage';
    final phrase = widget.weeks == 1 ? 'Has cumplido tu primera semana.' : 'Has cumplido tu objetivo ${widget.weeks} semanas seguidas.';

    final p = context.palette;

    return Scaffold(
      // Oro, más hondo abajo, con su luz por detrás de la mascota
      body: SizedBox.expand(
        key: const ValueKey('pet-growth-background'),
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [p.accent, p.buttonMid]),
          ),
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: RadialGradient(center: const Alignment(0, -.52), radius: .95, colors: [p.buttonTop, p.buttonTop.withValues(alpha: 0)]),
            ),
            child: SafeArea(
              bottom: false,
              child: LayoutBuilder(
                builder: (context, box) {
                  final side = math.min(330.0, math.min(box.maxWidth - 40, box.maxHeight * .5));
                  return SingleChildScrollView(
                    child: ConstrainedBox(
                      constraints: BoxConstraints(minHeight: box.maxHeight),
                      child: Padding(
                        padding: EdgeInsets.fromLTRB(20, 0, 20, math.max(34, MediaQuery.paddingOf(context).bottom)),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            Semantics(
                              image: true,
                              label: '$name pasa a ${petNames[widget.to]}',
                              child: CustomPaint(
                                size: Size.square(side),
                                painter: PetEvolutionPainter(clock: _clock, species: widget.species, from: widget.from, to: widget.to, still: _still),
                              ),
                            ),
                            // Al salir el título, la mascota sube para hacerle sitio
                            if (_done) ...[
                              const SizedBox(height: 14),
                              Semantics(
                                header: true,
                                liveRegion: true,
                                child: Text(title.toUpperCase(),
                                    semanticsLabel: title, textAlign: TextAlign.center, style: displayStyle(context, size: 46, color: ink)),
                              ),
                              const SizedBox(height: 10),
                              ConstrainedBox(
                                constraints: const BoxConstraints(maxWidth: 300, minHeight: 50),
                                child: Text(phrase, textAlign: TextAlign.center, style: TextStyle(fontSize: 17, color: ink)),
                              ),
                              const SizedBox(height: 22),
                              SizedBox(
                                width: double.infinity,
                                child: MetalButton(label: 'Seguir', kind: MetalButtonKind.dark, height: 60, onPressed: () => Navigator.of(context).pop()),
                              ),
                            ] else ...[
                              const SizedBox(height: 144),
                              TextButton(
                                onPressed: _skip,
                                style: TextButton.styleFrom(minimumSize: const Size(88, 60), foregroundColor: ink),
                                child: const Text('Saltar', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }
}
