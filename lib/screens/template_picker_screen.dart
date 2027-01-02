import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:skeletonizer/skeletonizer.dart';

import '../models/workout.dart';
import '../providers/auth_provider.dart';
import '../services/http_client.dart';
import '../services/usage_tracker.dart';
import '../services/workout_service.dart';
import '../widgets/chrome_scaffold.dart';
import '../widgets/kit/kit.dart';
import '../widgets/plan/routine_info.dart';
import '../widgets/plan/routine_thumb.dart';

// Plantillas de mentira. Solo sirven para dibujar el esqueleto mientras llegan las de verdad
final _fakeTemplates = List.filled(
  2,
  WorkoutTemplate(
    id: '',
    name: 'Nombre de la plantilla',
    description: 'Descripción de la plantilla de rutina que se ve mientras carga.',
    exercises: [
      WorkoutExercise(exercise: Exercise(id: '', name: 'Nombre del ejercicio'), sets: 3, reps: 10),
      WorkoutExercise(exercise: Exercise(id: '', name: 'Nombre del ejercicio'), sets: 3, reps: 10),
    ],
  ),
);

// Pantalla para elegir una plantilla de rutina (GET /workout-templates) y copiarla a las rutinas del usuario
// (POST /workout-templates/:id/copy). Cada plantilla enseña su descripción y sus ejercicios con series y repeticiones.
// Al copiar, la pantalla se cierra y devuelve la rutina nueva (que puede llamarse "Pierna (2)").
class TemplatePickerScreen extends StatefulWidget {
  const TemplatePickerScreen({super.key});

  @override
  State<TemplatePickerScreen> createState() => _TemplatePickerScreenState();
}

class _TemplatePickerScreenState extends State<TemplatePickerScreen> {
  // null mientras se cargan las plantillas
  List<WorkoutTemplate>? _templates;
  String? _error;
  // La plantilla que se está copiando: mientras tanto no se puede copiar otra
  String? _copying;

  @override
  void initState() {
    super.initState();
    UsageTracker.instance.screen('Plantillas');
    _load();
  }

  Future<void> _load() async {
    final auth = context.read<AuthProvider>();

    try {
      final templates = await WorkoutService.templates(auth);
      if (!mounted) return;
      setState(() {
        _templates = templates;
        _error = null;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _error = e.message);
    }
  }

  // Copia la plantilla y vuelve atrás con la rutina nueva. Si falla, se queda en la pantalla con el error
  Future<void> _copy(WorkoutTemplate template) async {
    final auth = context.read<AuthProvider>();
    final navigator = Navigator.of(context);

    setState(() {
      _copying = template.id;
      _error = null;
    });

    try {
      final workout = await WorkoutService.copyTemplate(auth, template.id);
      navigator.pop(workout);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _copying = null;
        _error = e.message;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final templates = _templates;
    final scheme = Theme.of(context).colorScheme;

    return ChromeScaffold(
      appBar: AppBar(title: const Text('Plantillas')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            'Copia una plantilla y se añade a tus rutinas. Después puedes cambiarla como quieras.',
            style: TextStyle(color: scheme.onSurfaceVariant),
          ),
          const SizedBox(height: 16),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
            ),
          if (templates != null && templates.isEmpty) const Center(child: Text('Todavía no hay plantillas.')),
          // Mientras cargan se pintan 2 plantillas de mentira y Skeletonizer las deja como esqueleto
          if (templates != null || _error == null)
            Skeletonizer(
              enabled: templates == null,
              // stretch: sin esto, cada tarjeta se encoge al ancho de su texto más largo y quedan unas más estrechas que otras
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final template in templates ?? _fakeTemplates)
                    MetalSurface(
                      metal: Metal.plain,
                      radius: 28,
                      margin: const EdgeInsets.only(bottom: 12),
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            children: [
                              RoutineThumb(workout: Workout(id: template.id, name: template.name, days: const [], exercises: template.exercises)),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(template.name, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
                                    Text(countLabel(template.exercises.length, 'ejercicio', 'ejercicios'), style: TextStyle(fontSize: 14, color: scheme.onSurfaceVariant)),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          if (template.description.isNotEmpty) ...[
                            const SizedBox(height: 8),
                            Text(template.description, style: TextStyle(color: scheme.onSurfaceVariant)),
                          ],
                          const SizedBox(height: 10),
                          for (final item in template.exercises.take(5))
                            Padding(
                              padding: const EdgeInsets.only(bottom: 4),
                              child: Row(
                                children: [
                                  Expanded(child: Text(item.exercise.displayName(), maxLines: 1, overflow: TextOverflow.ellipsis)),
                                  const SizedBox(width: 8),
                                  Text('${item.sets} × ${item.reps}', style: TextStyle(color: scheme.onSurfaceVariant)),
                                ],
                              ),
                            ),
                          if (template.exercises.length > 5)
                            Padding(
                              padding: const EdgeInsets.only(top: 2),
                              child: Text('y ${template.exercises.length - 5} ejercicios más', style: TextStyle(fontSize: 14, color: scheme.onSurfaceVariant)),
                            ),
                          const SizedBox(height: 12),
                          MetalButton(
                            label: _copying == template.id ? 'Copiando…' : 'Copiar a mis rutinas',
                            onPressed: _copying == null && templates != null ? () => _copy(template) : null,
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
