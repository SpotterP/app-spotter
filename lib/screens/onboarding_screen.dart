import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/workout.dart';
import '../providers/auth_provider.dart';
import '../services/http_client.dart';
import '../services/workout_service.dart';
import '../theme/app_palette.dart';
import '../utils/streak_pet.dart';
import '../widgets/chrome_card.dart';
import '../widgets/chrome_scaffold.dart';
import '../widgets/mascot_art.dart';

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
    setState(() => _species = species);
    final userId = context.read<AuthProvider>().user?.id;
    if (userId != null) {
      await savePetSpecies(userId, species);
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
    final userId = context.read<AuthProvider>().user?.id;
    if (userId != null && _speciesLoaded) {
      await savePetSpecies(userId, _species);
    }
    if (mounted) widget.onFinish();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final reduced = MediaQuery.disableAnimationsOf(context);

    return ChromeScaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        titleSpacing: 20,
        title: Text('Paso ${_step + 1} de $_totalSteps'),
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
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(999),
              child: LinearProgressIndicator(
                value: (_step + 1) / _totalSteps,
                minHeight: 6,
                backgroundColor: scheme.surfaceContainerHighest,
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
                  0 => _buildWelcomeStep(context),
                  1 => _buildPetStep(context),
                  2 => _buildRoutineStep(context),
                  _ => _buildDoneStep(context),
                },
              ),
            ),
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: Row(
            children: [
              if (_step > 0) ...[
                TextButton(
                  key: const ValueKey('onboarding-back'),
                  onPressed: () => _goToStep(_step - 1),
                  child: const Text('Atrás', maxLines: 1, overflow: TextOverflow.ellipsis),
                ),
                const SizedBox(width: 8),
              ],
              Expanded(
                child: Align(
                  alignment: Alignment.centerRight,
                  heightFactor: 1,
                  child: FilledButton(
                    key: const ValueKey('onboarding-next'),
                    onPressed: _step == _totalSteps - 1 ? _finish : () => _goToStep(_step + 1),
                    child: Text(
                      _step == _totalSteps - 1 ? 'Empezar' : 'Siguiente',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // Paso 1: explicación rápida de cómo funciona Spotter
  Widget _buildWelcomeStep(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final accent = context.palette.accent;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text('Bienvenido a Spotter', style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold)),
        const SizedBox(height: 8),
        Text(
          'Te enseñamos en un minuto cómo sacar partido a la app. Puedes omitir este recorrido cuando quieras.',
          style: TextStyle(color: scheme.onSurfaceVariant),
        ),
        const SizedBox(height: 16),
        _guideTile(
          icon: Icons.fitness_center,
          color: accent,
          title: 'Entrenar',
          subtitle: 'Empieza lo que toca hoy o un entreno libre, apunta tus series y controla el descanso.',
        ),
        const SizedBox(height: 10),
        _guideTile(
          icon: Icons.calendar_month,
          color: accent,
          title: 'Plan',
          subtitle: 'Organiza tus rutinas por días de la semana para saber siempre qué toca.',
        ),
        const SizedBox(height: 10),
        _guideTile(
          icon: Icons.bar_chart,
          color: accent,
          title: 'Progreso y logros',
          subtitle: 'Sigue tu evolución, récords personales, historial y haz crecer a tu mascota con tu racha.',
        ),
        const SizedBox(height: 10),
        _guideTile(
          icon: Icons.restaurant,
          color: accent,
          title: 'Comidas',
          subtitle: 'Registra tus comidas, calorías y macros del día desde un mismo sitio.',
        ),
      ],
    );
  }

  Widget _guideTile({required IconData icon, required Color color, required String title, required String subtitle}) {
    return ChromeCard(
      margin: EdgeInsets.zero,
      child: ListTile(
        leading: Icon(icon, color: color),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
        subtitle: Text(subtitle),
      ),
    );
  }

  // Paso 2: elegir la mascota compañera de racha dentro del propio tutorial
  Widget _buildPetStep(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text('Elige tu mascota', style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold)),
        const SizedBox(height: 6),
        Text(
          'Te acompañará en tus entrenos y evolucionará conforme mantengas tu racha semanal. Podrás cambiarla cuando quieras.',
          style: TextStyle(color: scheme.onSurfaceVariant),
        ),
        const SizedBox(height: 14),
        ChromeCard(
          margin: EdgeInsets.zero,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                ExcludeSemantics(
                  child: MascotIllustration(species: _species, stage: PetStage.baby, size: 76, animate: false),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(petSpeciesNames[_species]!, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
                      const SizedBox(height: 4),
                      Text(petSpeciesDescriptions[_species]!, style: TextStyle(color: scheme.onSurfaceVariant)),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        for (final species in PetSpecies.values)
          Card(
            margin: const EdgeInsets.only(bottom: 6),
            color: species == _species ? scheme.primaryContainer.withValues(alpha: 0.45) : null,
            child: ListTile(
              key: ValueKey('onboarding-pet-${species.name}'),
              selected: species == _species,
              leading: ExcludeSemantics(
                child: MascotIllustration(species: species, stage: PetStage.baby, size: 44, animate: false),
              ),
              title: Text(petSpeciesNames[species]!, style: const TextStyle(fontWeight: FontWeight.bold)),
              subtitle: Text(petSpeciesDescriptions[species]!),
              trailing: species == _species ? const Icon(Icons.check_circle) : null,
              onTap: () => _selectSpecies(species),
            ),
          ),
      ],
    );
  }

  // Paso 3: crear la primera rutina (propia o copiando una plantilla) dentro del tutorial
  Widget _buildRoutineStep(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text('Crea tu primera rutina', style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold)),
        const SizedBox(height: 6),
        Text(
          'Ponle un nombre a tu primera rutina o parte de una plantilla. Luego podrás añadir ejercicios y elegir los días en Plan.',
          style: TextStyle(color: scheme.onSurfaceVariant),
        ),
        const SizedBox(height: 14),
        TextField(
          key: const ValueKey('onboarding-routine-name'),
          controller: _routineController,
          enabled: !_creatingRoutine,
          textInputAction: TextInputAction.done,
          onSubmitted: (_) => _createRoutine(),
          decoration: InputDecoration(
            labelText: 'Nombre de la rutina',
            hintText: 'Ej. Full Body, Pierna, Empuje...',
            errorText: _routineError,
            border: const OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: 10),
        Align(
          alignment: Alignment.centerLeft,
          child: FilledButton.tonalIcon(
            key: const ValueKey('onboarding-create-routine'),
            onPressed: _creatingRoutine ? null : _createRoutine,
            icon: const Icon(Icons.add),
            label: Text(_creatingRoutine ? 'Creando...' : 'Crear rutina'),
          ),
        ),
        if (_createdRoutines.isNotEmpty) ...[
          const SizedBox(height: 14),
          ChromeCard(
            margin: EdgeInsets.zero,
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Rutinas creadas', style: TextStyle(fontWeight: FontWeight.bold)),
                  const SizedBox(height: 6),
                  for (final name in _createdRoutines)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 2),
                      child: Row(
                        children: [
                          Icon(Icons.check_circle, size: 18, color: scheme.primary),
                          const SizedBox(width: 8),
                          Expanded(child: Text(name)),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
        if (_loadingTemplates) ...[
          const SizedBox(height: 16),
          const Center(child: CircularProgressIndicator()),
        ] else if (_templates.isNotEmpty) ...[
          const SizedBox(height: 18),
          const Text('O empieza desde una plantilla', style: TextStyle(fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          for (final template in _templates)
            ChromeCard(
              margin: const EdgeInsets.only(bottom: 8),
              child: ListTile(
                title: Text(template.name, style: const TextStyle(fontWeight: FontWeight.bold)),
                subtitle: Text(template.description, maxLines: 2, overflow: TextOverflow.ellipsis),
                trailing: TextButton(
                  onPressed: _creatingRoutine ? null : () => _copyTemplate(template),
                  child: const Text('Añadir'),
                ),
              ),
            ),
        ],
      ],
    );
  }

  // Paso 4: resumen de lo elegido y entrada a la app
  Widget _buildDoneStep(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text('¡Todo listo para entrenar!', style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold)),
        const SizedBox(height: 8),
        Text(
          'Ya conoces lo básico de Spotter. Puedes repetir este tutorial cuando quieras desde tu Perfil.',
          style: TextStyle(color: scheme.onSurfaceVariant),
        ),
        const SizedBox(height: 18),
        ChromeCard(
          margin: EdgeInsets.zero,
          child: ListTile(
            leading: ExcludeSemantics(
              child: MascotIllustration(species: _species, stage: PetStage.baby, size: 48, animate: false),
            ),
            title: Text('Tu mascota: ${petSpeciesNames[_species]}'),
            subtitle: Text(petSpeciesDescriptions[_species]!),
          ),
        ),
        const SizedBox(height: 10),
        ChromeCard(
          margin: EdgeInsets.zero,
          child: ListTile(
            leading: Icon(Icons.fitness_center, color: context.palette.accent),
            title: Text(
              _createdRoutines.isEmpty
                  ? 'Sin rutina todavía'
                  : _createdRoutines.length == 1
                      ? 'Primera rutina: ${_createdRoutines.first}'
                      : '${_createdRoutines.length} rutinas creadas',
            ),
            subtitle: Text(
              _createdRoutines.isEmpty
                  ? 'Podrás crear tu primera rutina en cualquier momento desde Entrenar o Plan.'
                  : 'Ya la tienes lista en Entrenar y Plan para añadir ejercicios o empezar hoy.',
            ),
          ),
        ),
      ],
    );
  }
}
