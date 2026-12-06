import 'package:flutter/material.dart';

import '../models/workout.dart';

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
            return _frame(context, child: const CircularProgressIndicator());
          },
          errorBuilder: (context, error, stackTrace) => _placeholder(context),
        ),
      ),
    );
  }

  // El hueco: el nombre del ejercicio sobre un fondo suave
  Widget _placeholder(BuildContext context) {
    return SizedBox(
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
