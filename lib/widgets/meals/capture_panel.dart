import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../../models/meal.dart';
import '../../providers/auth_provider.dart';
import '../../utils/meal_math.dart';
import '../kit/kit.dart';
import '../voice_dot_waveform.dart';
import 'estimate_draft.dart';
import 'grams_stepper.dart';
import 'photo_capture.dart';
import 'voice_capture.dart';

// Lo que está pasando con la voz y con la foto: grabando, subiendo, el resultado a revisar y los errores
class CapturePanel extends StatelessWidget {
  final VoiceCapture voice;
  final PhotoCapture photo;
  final AuthProvider auth;
  final bool saving;
  final void Function(EstimateDraft draft) onSave;
  // Se ha cambiado un gramo o una franja: hay que volver a pintar
  final VoidCallback onChanged;

  const CapturePanel({super.key, required this.voice, required this.photo, required this.auth, required this.saving, required this.onSave, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    final error = Theme.of(context).colorScheme.error;
    final picked = photo.photo;
    final voiceDraft = voice.draft;
    final photoDraft = photo.draft;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (voice.state == VoiceState.recording)
          _box(
            Row(
              children: [
                VoiceDotWaveform(active: true, width: 44, height: 22, color: error),
                const SizedBox(width: 10),
                const Expanded(child: Text('Grabando… cuando termines, toca el botón de parar')),
                TextButton(onPressed: voice.cancel, child: const Text('Cancelar')),
              ],
            ),
          ),
        if (voice.state == VoiceState.sending)
          _box(const Row(
            children: [
              SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)),
              SizedBox(width: 12),
              Expanded(child: Text('Enviando el audio…')),
            ],
          )),
        if (voice.error != null) ...[
          const SizedBox(height: 8),
          Semantics(liveRegion: true, child: Text(voice.error!, style: TextStyle(color: error))),
          MetalButton(label: 'Reintentar', kind: MetalButtonKind.text, onPressed: voice.start),
        ],
        if (voiceDraft != null) _review(context, voiceDraft, voice.discard, 'audio-item'),
        // La foto se ve antes de subirla, para confirmar que es la buena
        if (picked != null && photoDraft == null)
          _box(Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child: Image.memory(Uint8List.fromList(picked.bytes), height: 160, fit: BoxFit.cover),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(child: Text(photo.sending ? 'Enviando la foto…' : 'Foto del plato')),
                  TextButton(onPressed: photo.sending ? null : photo.discard, child: const Text('Quitar foto')),
                ],
              ),
              MetalButton(
                label: photo.sending ? 'Analizando la foto…' : 'Estimar con foto',
                busy: photo.sending,
                onPressed: photo.sending ? null : () => photo.estimate(auth),
              ),
            ],
          )),
        if (photoDraft != null) _review(context, photoDraft, photo.discard, 'photo-item'),
        if (photo.error != null) ...[
          const SizedBox(height: 8),
          Semantics(liveRegion: true, child: Text(photo.error!, style: TextStyle(color: error))),
        ],
      ],
    );
  }

  Widget _box(Widget child) => MetalSurface(metal: Metal.plain, padding: const EdgeInsets.all(14), margin: const EdgeInsets.only(top: 12), child: child);

  // Los alimentos agrupados por comida, con sus gramos y su franja editables, y el total
  Widget _review(BuildContext context, EstimateDraft draft, VoidCallback onDiscard, String keyPrefix) {
    final theme = Theme.of(context);

    return _box(Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(draft.title, style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
        if (draft.understood.isNotEmpty) ...[
          const SizedBox(height: 6),
          Text(draft.understood),
        ],
        const SizedBox(height: 6),
        Text('Revisa los gramos y la comida de cada alimento antes de guardar', style: theme.textTheme.bodySmall),
        for (final group in groupEstimateByMealTime(draft.items)) ...[
          Padding(
            padding: const EdgeInsets.only(top: 14),
            child: Text(
              '${mealTimeLabel(group.time)}, ${group.indexes.fold<int>(0, (sum, index) => sum + draft.calories(index))} kcal',
              style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
            ),
          ),
          for (final index in group.indexes)
            Column(
              key: ValueKey('$keyPrefix-$index'),
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SizedBox(height: 10),
                Text(draft.items[index].food.name, style: theme.textTheme.bodyLarge),
                Text('${draft.grams(index)} g, ${draft.calories(index)} kcal aprox.', style: theme.textTheme.bodySmall),
                const SizedBox(height: 8),
                GramsStepper(controller: draft.gramControllers[index], label: 'Gramos de ${draft.items[index].food.name}', onChanged: onChanged),
                const SizedBox(height: 8),
                DropdownButtonFormField<String>(
                  initialValue: draft.items[index].mealTime,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Comida', border: OutlineInputBorder()),
                  items: [for (final time in mealTimes) DropdownMenuItem(value: time, child: Text(mealTimeLabel(time)))],
                  onChanged: (value) {
                    draft.items[index] = draft.items[index].copyWith(mealTime: value ?? 'snack');
                    onChanged();
                  },
                ),
              ],
            ),
        ],
        const SizedBox(height: 14),
        Text('Total aproximado del día: ${draft.totalCalories} kcal', style: const TextStyle(fontWeight: FontWeight.w700)),
        const SizedBox(height: 10),
        MetalButton(label: saving ? 'Guardando…' : 'Guardar estimación', kind: MetalButtonKind.gold, onPressed: saving ? null : () => onSave(draft)),
        MetalButton(label: 'Descartar', kind: MetalButtonKind.text, onPressed: saving ? null : onDiscard),
      ],
    ));
  }
}
