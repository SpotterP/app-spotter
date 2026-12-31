import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../models/progress.dart';
import '../models/progress_photo.dart';
import '../widgets/chrome_scaffold.dart';

// Dos fotos de progreso una al lado de la otra, la más antigua a la izquierda, cada una con su fecha.
// Las imágenes ya vienen pedidas con la sesión por la pantalla de fotos
class ProgressPhotoCompareScreen extends StatelessWidget {
  final ProgressPhoto older;
  final ProgressPhoto newer;
  final Future<List<int>> olderImage;
  final Future<List<int>> newerImage;

  const ProgressPhotoCompareScreen({
    super.key,
    required this.older,
    required this.newer,
    required this.olderImage,
    required this.newerImage,
  });

  Widget _side(ProgressPhoto photo, Future<List<int>> image) {
    return Expanded(
      child: Column(
        children: [
          Expanded(
            child: FutureBuilder<List<int>>(
              future: image,
              builder: (context, snapshot) {
                if (snapshot.hasError) return const Center(child: Icon(Icons.broken_image_outlined));
                if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());

                return Image.memory(
                  Uint8List.fromList(snapshot.data!),
                  fit: BoxFit.contain,
                  errorBuilder: (_, __, ___) => const Center(child: Icon(Icons.broken_image_outlined)),
                );
              },
            ),
          ),
          const SizedBox(height: 8),
          Text(formatDate(photo.date), style: const TextStyle(fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ChromeScaffold(
      appBar: AppBar(title: const Text('Comparar fotos')),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _side(older, olderImage),
            const SizedBox(width: 12),
            _side(newer, newerImage),
          ],
        ),
      ),
    );
  }
}
