import 'package:flutter/material.dart';
import 'package:flutter_rating_bar/flutter_rating_bar.dart';

import '../models/soreness.dart';
import '../theme/app_colors.dart';

// Lo que el usuario apunta al terminar: una nota, de 1 a 5 estrellas y las molestias por grupo. Todo es opcional
class SessionSummary {
  final String? note;
  final int? rating;
  // Solo los grupos que duelen (nivel mayor que 0)
  final List<Soreness> soreness;

  SessionSummary({this.note, this.rating, this.soreness = const []});
}

// Resumen que sale al pulsar Finalizar. Devuelve lo que se ha escrito, o null si el usuario vuelve atrás
Future<SessionSummary?> showSessionSummary(BuildContext context) {
  return showDialog<SessionSummary>(context: context, builder: (_) => const _SessionSummaryDialog());
}

class _SessionSummaryDialog extends StatefulWidget {
  const _SessionSummaryDialog();

  @override
  State<_SessionSummaryDialog> createState() => _SessionSummaryDialogState();
}

class _SessionSummaryDialogState extends State<_SessionSummaryDialog> {
  final _noteController = TextEditingController();
  int? _rating;
  // El nivel de molestia de cada grupo. Lo que no se toca es 0 (ninguna)
  final _soreness = <String, int>{};

  @override
  void dispose() {
    _noteController.dispose();
    super.dispose();
  }

  // Si no escribió nada, la nota no se manda (null). Se quitan los espacios de los lados
  void _save() {
    final note = _noteController.text.trim();

    final soreness = [
      for (final (category, _) in sorenessGroups)
        if ((_soreness[category] ?? 0) > 0) Soreness(category: category, level: _soreness[category]!),
    ];

    Navigator.of(context).pop(SessionSummary(note: note.isEmpty ? null : note, rating: _rating, soreness: soreness));
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Resumen'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('¿Cómo ha ido?'),
            const SizedBox(height: 8),
            // Las estrellas de flutter_rating_bar: de 1 a 5, sin medias estrellas
            RatingBar.builder(
              initialRating: 0,
              minRating: 1,
              itemCount: 5,
              itemSize: 36,
              glow: false,
              itemBuilder: (_, __) => const Icon(Icons.star, color: AppColors.spot),
              onRatingUpdate: (value) => setState(() => _rating = value.round()),
            ),
            const SizedBox(height: 16),
            // Las molestias: un nivel de 0 (ninguna) a 5 (mucho) por cada grupo
            const Text('¿Qué músculos te duelen?'),
            for (final (category, name) in sorenessGroups)
              Row(
                children: [
                  Expanded(child: Text(name)),
                  DropdownButton<int>(
                    key: ValueKey('soreness-$category'),
                    value: _soreness[category] ?? 0,
                    items: [
                      for (var level = 0; level <= maxSorenessLevel; level++)
                        DropdownMenuItem(value: level, child: Text(level == 0 ? 'Ninguna' : '$level')),
                    ],
                    onChanged: (value) => setState(() => _soreness[category] = value ?? 0),
                  ),
                ],
              ),
            const SizedBox(height: 16),
            TextField(
              controller: _noteController,
              maxLength: 500,
              maxLines: 3,
              decoration: const InputDecoration(
                labelText: 'Nota (opcional)',
                hintText: 'Por ejemplo: me dolió el hombro',
                border: OutlineInputBorder(),
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Volver')),
        FilledButton(onPressed: _save, child: const Text('Guardar')),
      ],
    );
  }
}
