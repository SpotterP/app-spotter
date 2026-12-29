import 'package:flutter/material.dart';

import '../models/training.dart';
import '../models/workout.dart';

// La foto o el GIF del ejercicio y lo que toca hacer. Es una hoja encima de la lista: al cerrarla se
// vuelve a la lista tal cual, con las series apuntadas. En la lista no se carga ninguna imagen: solo al abrirla
void showExerciseMediaSheet(BuildContext context, ActiveExercise exercise) {
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (sheetContext) => SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ExerciseMedia(exercise: exercise.exercise),
            const SizedBox(height: 16),
            Text(exercise.exercise.displayName(), style: Theme.of(sheetContext).textTheme.titleLarge),
            if (exercise.plannedSets != null) Text('Te toca: ${exercise.plannedSets} series de ${exercise.plannedReps}'),
          ],
        ),
      ),
    ),
  );
}

// La foto o el GIF de un ejercicio. Nunca se queda en blanco ni enseña una imagen rota:
// - sin imagen, o si falla al cargar: un hueco con el nombre del ejercicio
// - mientras carga: un indicador de carga
// El GIF se anima solo (Image.network lo hace sin paquetes) y usa la caché normal de Flutter.
class ExerciseMedia extends StatelessWidget {
  final Exercise exercise;
  final double height;

  const ExerciseMedia({super.key, required this.exercise, this.height = 220});

  @override
  Widget build(BuildContext context) {
    final url = exercise.mediaUrl;
    if (!exercise.hasMedia || url == null) return _placeholder(context);

    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: SizedBox(
        height: height,
        width: double.infinity,
        child: Image.network(
          url,
          fit: BoxFit.contain,
          semanticLabel: 'Cómo se hace ${exercise.displayName()}',
          // Hasta que llega el primer fotograma (incluso antes de recibir ningún byte) se ve el indicador,
          // así la ficha no se queda en blanco con un GIF pesado
          frameBuilder: (context, child, frame, wasSynchronouslyLoaded) {
            if (wasSynchronouslyLoaded || frame != null) return child;
            return Semantics(
              container: true,
              child: _frame(context, child: CircularProgressIndicator(semanticsLabel: 'Cargando imagen de ${exercise.displayName()}')),
            );
          },
          errorBuilder: (context, error, stackTrace) => _placeholder(context),
        ),
      ),
    );
  }

  // El hueco: el nombre del ejercicio sobre un fondo suave
  Widget _placeholder(BuildContext context) {
    return Semantics(
      container: true,
      excludeSemantics: true,
      label: 'Sin imagen de ${exercise.displayName()}',
      child: SizedBox(
        height: height,
        width: double.infinity,
        child: _frame(
          context,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Text(
              exercise.displayName(),
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleMedium,
            ),
          ),
        ),
      ),
    );
  }

  Widget _frame(BuildContext context, {required Widget child}) {
    return Container(
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(12),
      ),
      alignment: Alignment.center,
      child: child,
    );
  }
}

// Miniatura fija (primer fotograma) para la lista de ejercicios: al recibir el primer fotograma se desconecta
// del stream para no animar el GIF durante el scroll. Al abrir la ficha (ExerciseMedia) sí se ve animado.
class ExerciseThumbnail extends StatefulWidget {
  final Exercise exercise;
  final double size;

  const ExerciseThumbnail({super.key, required this.exercise, this.size = 44});

  @override
  State<ExerciseThumbnail> createState() => _ExerciseThumbnailState();
}

class _ExerciseThumbnailState extends State<ExerciseThumbnail> {
  ImageStream? _stream;
  ImageStreamListener? _listener;
  ImageInfo? _firstFrame;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _resolve();
  }

  @override
  void didUpdateWidget(ExerciseThumbnail oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.exercise.mediaUrl != widget.exercise.mediaUrl) {
      _detach();
      _firstFrame?.dispose();
      _firstFrame = null;
      _failed = false;
      _resolve();
    }
  }

  void _resolve() {
    final url = widget.exercise.mediaUrl;
    if (!widget.exercise.hasMedia || url == null) return;
    final stream = NetworkImage(url).resolve(ImageConfiguration.empty);
    final listener = ImageStreamListener(
      (ImageInfo info, bool _) {
        if (!mounted || _firstFrame != null) return;
        // Captura solo el primer fotograma y suelta el stream para que quede fijo
        final kept = info.clone();
        _detach();
        setState(() => _firstFrame = kept);
      },
      onError: (_, __) {
        _detach();
        if (mounted) setState(() => _failed = true);
      },
    );
    _stream = stream;
    _listener = listener;
    stream.addListener(listener);
  }

  void _detach() {
    if (_stream != null && _listener != null) {
      _stream!.removeListener(_listener!);
    }
    _stream = null;
    _listener = null;
  }

  @override
  void dispose() {
    _detach();
    _firstFrame?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final frame = _firstFrame;
    // Fondo claro en los dos temas, para que los dibujos con fondo transparente se sigan viendo
    final backdrop = Theme.of(context).brightness == Brightness.dark ? scheme.onSurface : scheme.surface;
    final name = widget.exercise.displayName();

    return Semantics(
      container: true,
      image: true,
      label: frame != null ? 'Imagen de $name' : 'Sin imagen de $name',
      child: ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: Container(
          width: widget.size,
          height: widget.size,
          color: frame != null ? backdrop : scheme.surfaceContainerHighest,
          alignment: Alignment.center,
          child: frame != null
              ? RawImage(image: frame.image, width: widget.size, height: widget.size, fit: BoxFit.cover)
              : Icon(
                  Icons.fitness_center,
                  size: widget.size * 0.48,
                  color: _failed ? scheme.onSurfaceVariant : scheme.onSurfaceVariant.withValues(alpha: 0.7),
                ),
        ),
      ),
    );
  }
}
