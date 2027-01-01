import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/workout.dart';
import '../providers/auth_provider.dart';
import '../services/http_client.dart';
import '../services/pet_service.dart';
import '../services/workout_service.dart';
import '../theme/app_palette.dart';
import '../utils/streak_pet.dart';
import '../widgets/access_field.dart';
import '../widgets/chrome_scaffold.dart';
import '../widgets/kit/kit.dart';
import '../widgets/mascot_art.dart';
import '../widgets/pet/pet_grid.dart';

// Tutorial dinámico de bienvenida al entrar por primera vez:
// 1) Explica cómo funciona Spotter, 2) deja elegir la mascota, 3) deja crear la primera rutina
// (propia o desde plantilla) y 4) resume lo configurado. Se puede omitir en cualquier paso.
class OnboardingScreen extends StatefulWidget {
  final VoidCallback onFinish;

  const OnboardingScreen({super.key, required this.onFinish});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  static const _totalSteps = 4;

  int _step = 0;
  PetSpecies _species = PetSpecies.osi;
  bool _speciesLoaded = false;
  // La familia que se está mirando; sin tocar el selector, la de la elegida
  PetFamily? _family;

  // Estado del paso de primera rutina
  final _routineController = TextEditingController();
  bool _creatingRoutine = false;
  String? _routineError;
  final List<String> _createdRoutines = [];
  List<WorkoutTemplate> _templates = [];
  bool _loadingTemplates = false;
  bool _templatesLoaded = false;

  @override
  void initState() {
    super.initState();
    _loadInitialSpecies();
  }

  @override
  void dispose() {
    _routineController.dispose();
    super.dispose();
  }

  Future<void> _loadInitialSpecies() async {
    final userId = context.read<AuthProvider>().user?.id;
    if (userId != null) {
      final saved = await loadPetSpecies(userId);
      if (mounted) setState(() => _species = saved);
    }
    if (mounted) setState(() => _speciesLoaded = true);
  }

  Future<void> _loadTemplatesIfNeeded() async {
    if (_templatesLoaded || _loadingTemplates) return;
    _templatesLoaded = true;
    setState(() => _loadingTemplates = true);
    try {
      final auth = context.read<AuthProvider>();
      final list = await WorkoutService.templates(auth);
      if (mounted) setState(() => _templates = list);
    } catch (_) {
      // Las plantillas son opcionales: si la API no las devuelve, se puede crear la rutina por nombre igualmente
    } finally {
      if (mounted) setState(() => _loadingTemplates = false);
    }
  }

  Future<void> _selectSpecies(PetSpecies species) async {
    setState(() {
      _species = species;
      _family = petFamily(species);
    });
    final auth = context.read<AuthProvider>();
    final userId = auth.user?.id;
    if (userId != null) {
      await savePetSpecies(userId, species);
      // También en la cuenta, para mantenerla al entrar en otro dispositivo (app-spotter#364)
      unawaited(PetService.saveAccountPet(auth, species).catchError((_) {}));
    }
  }

  Future<void> _createRoutine() async {
    final name = _routineController.text.trim();
    if (name.isEmpty) {
      setState(() => _routineError = 'Escribe un nombre para tu rutina');
      return;
    }

    setState(() {
      _creatingRoutine = true;
      _routineError = null;
    });
    try {
      final auth = context.read<AuthProvider>();
      await WorkoutService.createMyWorkout(auth, name);
      if (!mounted) return;
      _routineController.clear();
      setState(() {
        _createdRoutines.add(name);
      });
    } on ApiException catch (e) {
      if (mounted) setState(() => _routineError = e.message);
    } catch (_) {
      if (mounted) setState(() => _routineError = 'No se ha podido crear la rutina');
    } finally {
      if (mounted) setState(() => _creatingRoutine = false);
    }
  }

  Future<void> _copyTemplate(WorkoutTemplate template) async {
    setState(() {
      _creatingRoutine = true;
      _routineError = null;
    });
    try {
      final auth = context.read<AuthProvider>();
      final created = await WorkoutService.copyTemplate(auth, template.id);
      if (!mounted) return;
      setState(() {
        _createdRoutines.add(created.name);
      });
    } on ApiException catch (e) {
      if (mounted) setState(() => _routineError = e.message);
    } catch (_) {
      if (mounted) setState(() => _routineError = 'No se ha podido copiar la plantilla');
    } finally {
      if (mounted) setState(() => _creatingRoutine = false);
    }
  }

  void _goToStep(int next) {
    final clamped = next.clamp(0, _totalSteps - 1);
    setState(() => _step = clamped);
    if (clamped == 2) _loadTemplatesIfNeeded();
  }

  Future<void> _finish() async {
    // Asegura que la mascota elegida quede guardada aunque el usuario no cambiara la de por defecto
    final auth = context.read<AuthProvider>();
    final userId = auth.user?.id;
    if (userId != null && _speciesLoaded) {
      await savePetSpecies(userId, _species);
      // Y en la cuenta, para que la siga al entrar en otro dispositivo (app-spotter#364)
      unawaited(PetService.saveAccountPet(auth, _species).catchError((_) {}));
    }
    if (mounted) widget.onFinish();
  }

  // El título de cada paso
  Widget _heading(String text) => Semantics(header: true, child: Text(text, style: displayStyle(context, size: 28, height: 1.1)));

  Widget _explanation(String text) => Padding(
        padding: const EdgeInsets.only(top: 8, bottom: 16),
        child: Text(text, style: TextStyle(color: context.palette.inkMuted, height: 1.4)),
      );

  Widget _page(List<Widget> children) => ListView(padding: const EdgeInsets.fromLTRB(20, 20, 20, 16), children: children);

  @override
  Widget build(BuildContext context) {
    final reduced = MediaQuery.disableAnimationsOf(context);
    final last = _step == _totalSteps - 1;

    return ChromeScaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        titleSpacing: 20,
        // En letra normal: el título grande es el de cada paso
        title: Text('Paso ${_step + 1} de $_totalSteps',
            style: TextStyle(fontFamily: 'Hanken Grotesk', fontSize: 16, fontWeight: FontWeight.w600, color: context.palette.inkMuted)),
        actions: [
          TextButton(
            key: const ValueKey('onboarding-skip'),
            onPressed: widget.onFinish,
            child: const Text('Omitir'),
          ),
        ],
      ),
      body: Column(
        children: [
          // La barra de avance: lo hecho en cromo
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: MetalSurface(
              metal: Metal.well,
              radius: 99,
              child: SizedBox(
                height: 8,
                width: double.infinity,
                child: FractionallySizedBox(
                  alignment: Alignment.centerLeft,
                  widthFactor: (_step + 1) / _totalSteps,
                  child: DecoratedBox(decoration: metalDecoration(context, Metal.chrome, radius: 99).copyWith(boxShadow: const [])),
                ),
              ),
            ),
          ),
          Expanded(
            child: AnimatedSwitcher(
              duration: reduced ? Duration.zero : const Duration(milliseconds: 220),
              layoutBuilder: (current, _) => current ?? const SizedBox.shrink(),
              child: KeyedSubtree(
                key: ValueKey('onboarding-step-$_step'),
                child: switch (_step) {
                  0 => _buildWelcomeStep(),
                  1 => _buildPetStep(),
                  2 => _buildRoutineStep(),
                  _ => _buildDoneStep(),
                },
              ),
            ),
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              MetalButton(
                key: const ValueKey('onboarding-next'),
                label: last ? 'Empezar' : 'Siguiente',
                kind: MetalButtonKind.gold,
                onPressed: last ? _finish : () => _goToStep(_step + 1),
              ),
              if (_step > 0)
                MetalButton(
                  key: const ValueKey('onboarding-back'),
                  label: 'Atrás',
                  kind: MetalButtonKind.text,
                  height: 44,
                  onPressed: () => _goToStep(_step - 1),
                ),
            ],
          ),
        ),
      ),
    );
  }

  // Paso 1: explicación rápida de cómo funciona Spotter
  Widget _buildWelcomeStep() {
    return _page([
      _heading('Bienvenido a Spotter'),
      _explanation('Te enseñamos en un minuto cómo sacar partido a la app. Puedes omitir este recorrido cuando quieras.'),
      const KitRow(
        leading: Icon(Icons.fitness_center),
        title: 'Entrenar',
        subtitle: 'Empieza lo que toca hoy o un entreno libre, apunta tus series y controla el descanso.',
      ),
      const KitRow(
        leading: Icon(Icons.calendar_month),
        title: 'Plan',
        subtitle: 'Organiza tus rutinas por días de la semana para saber siempre qué toca.',
      ),
      const KitRow(
        leading: Icon(Icons.bar_chart),
        title: 'Progreso y logros',
        subtitle: 'Sigue tu evolución, récords personales, historial y haz crecer a tu mascota con tu racha.',
      ),
      const KitRow(
        leading: Icon(Icons.restaurant),
        title: 'Comidas',
        subtitle: 'Registra tus comidas, calorías y macros del día desde un mismo sitio.',
        last: true,
      ),
    ]);
  }

  // Paso 2: elegir la mascota compañera de racha dentro del propio tutorial
  Widget _buildPetStep() {
    return _page([
      _heading('Elige tu mascota'),
      _explanation('Te acompañará en tus entrenos y evolucionará conforme mantengas tu racha semanal. Podrás cambiarla cuando quieras.'),
      // La elegida, en grande
      ExcludeSemantics(
        child: Center(child: MascotIllustration(species: _species, stage: PetStage.baby, size: 140, animate: false)),
      ),
      MergeSemantics(
        child: Column(
          children: [
            Text(petSpeciesNames[_species]!, textAlign: TextAlign.center, style: displayStyle(context, size: 26)),
            const SizedBox(height: 4),
            Text(petSpeciesDescriptions[_species]!, textAlign: TextAlign.center, style: TextStyle(color: context.palette.inkMuted)),
          ],
        ),
      ),
      const SizedBox(height: 18),
      PillSelector<PetFamily>(
        semanticLabel: 'Tipo de mascota',
        options: [
          for (final family in PetFamily.values) PillOption(family, petFamilyNames[family]!, key: ValueKey('family-${family.name}')),
        ],
        value: _family ?? petFamily(_species),
        onChanged: (family) => setState(() => _family = family),
      ),
      const SizedBox(height: 14),
      PetGrid(family: _family ?? petFamily(_species), selected: _species, onSelected: _selectSpecies),
    ]);
  }

  // Paso 3: crear la primera rutina (propia o copiando una plantilla) dentro del tutorial
  Widget _buildRoutineStep() {
    return _page([
      _heading('Crea tu primera rutina'),
      _explanation('Ponle un nombre a tu primera rutina o parte de una plantilla. Luego podrás añadir ejercicios y elegir los días en Plan.'),
      AccessField(
        key: const ValueKey('onboarding-routine-name'),
        label: 'Nombre de la rutina',
        hintText: 'Ej. Full Body, Pierna, Empuje...',
        controller: _routineController,
        enabled: !_creatingRoutine,
        textInputAction: TextInputAction.done,
        onSubmitted: (_) => _createRoutine(),
        errorText: _routineError,
      ),
      const SizedBox(height: 12),
      MetalButton(
        key: const ValueKey('onboarding-create-routine'),
        label: _creatingRoutine ? 'Creando...' : 'Crear rutina',
        icon: Icons.add,
        busy: _creatingRoutine,
        onPressed: _createRoutine,
      ),
      if (_createdRoutines.isNotEmpty) ...[
        const SectionTitle('Rutinas creadas'),
        for (var i = 0; i < _createdRoutines.length; i++)
          KitRow(
            leading: const Icon(Icons.check_circle),
            title: _createdRoutines[i],
            last: i == _createdRoutines.length - 1,
          ),
      ],
      if (_loadingTemplates) ...[
        const SizedBox(height: 16),
        const Center(child: CircularProgressIndicator()),
      ] else if (_templates.isNotEmpty) ...[
        const SectionTitle('O empieza desde una plantilla'),
        for (var i = 0; i < _templates.length; i++)
          KitRow(
            title: _templates[i].name,
            subtitle: _templates[i].description,
            last: i == _templates.length - 1,
            trailing: TextButton(
              onPressed: _creatingRoutine ? null : () => _copyTemplate(_templates[i]),
              child: const Text('Añadir'),
            ),
          ),
      ],
    ]);
  }

  // Paso 4: resumen de lo elegido y entrada a la app
  Widget _buildDoneStep() {
    return _page([
      _heading('¡Todo listo para entrenar!'),
      _explanation('Ya conoces lo básico de Spotter. Puedes repetir este tutorial cuando quieras desde tu Perfil.'),
      KitRow(
        leading: ExcludeSemantics(
          child: MascotIllustration(species: _species, stage: PetStage.baby, size: 56, animate: false),
        ),
        title: 'Tu mascota: ${petSpeciesNames[_species]}',
        subtitle: petSpeciesDescriptions[_species],
      ),
      KitRow(
        leading: const SizedBox(width: 56, child: Icon(Icons.fitness_center)),
        title: _createdRoutines.isEmpty
            ? 'Sin rutina todavía'
            : _createdRoutines.length == 1
                ? 'Primera rutina: ${_createdRoutines.first}'
                : '${_createdRoutines.length} rutinas creadas',
        subtitle: _createdRoutines.isEmpty
            ? 'Podrás crear tu primera rutina en cualquier momento desde Entrenar o Plan.'
            : 'Ya la tienes lista en Entrenar y Plan para añadir ejercicios o empezar hoy.',
        last: true,
      ),
    ]);
  }
}
