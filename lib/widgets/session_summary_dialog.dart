import 'package:flutter/material.dart';
import 'package:flutter_rating_bar/flutter_rating_bar.dart';

import '../theme/app_colors.dart';

// Lo que el usuario apunta al terminar: una nota y de 1 a 5 estrellas. Las dos son opcionales
class SessionSummary {
  final String? note;
  final int? rating;

  SessionSummary({this.note, this.rating});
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

  @override
  void dispose() {
    _noteController.dispose();
    super.dispose();
  }

  // Si no escribió nada, la nota no se manda (null). Se quitan los espacios de los lados
  void _save() {
    final note = _noteController.text.trim();

    Navigator.of(context).pop(SessionSummary(note: note.isEmpty ? null : note, rating: _rating));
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
