import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/progress.dart';
import '../models/progress_photo.dart';
import '../providers/auth_provider.dart';
import '../services/http_client.dart';
import '../services/progress_photo_picker.dart';
import '../services/progress_photo_service.dart';

// "Fotos de progreso": mis fotos con su fecha (la más reciente primero), subir una de la galería y borrarla
class ProgressPhotosScreen extends StatefulWidget {
  final ProgressPhotoPicker pick;

  const ProgressPhotosScreen({super.key, this.pick = pickProgressPhotoFromGallery});

  @override
  State<ProgressPhotosScreen> createState() => _ProgressPhotosScreenState();
}

class _ProgressPhotosScreenState extends State<ProgressPhotosScreen> {
  // null mientras cargan
  List<ProgressPhoto>? _photos;
  // Las imágenes ya pedidas, por id de foto (no hay dirección pública: se piden con la sesión)
  final _images = <String, Future<List<int>>>{};
  String? _error;
  bool _busy = false;

  AuthProvider get _auth => context.read<AuthProvider>();

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _error = null);

    try {
      final photos = await ProgressPhotoService.list(_auth);
      if (!mounted) return;
      setState(() => _photos = photos);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _error = e.message);
    }
  }

  void _say(String message) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  // Elige una foto de la galería y la sube. Si no vale, se enseña el motivo que da el servicio
  // (la foto rechazada en el móvil lleva estado 0, igual que "sin conexión": por eso se enseña su mensaje tal cual)
  Future<void> _add() async {
    if (_busy) return;

    final picked = await widget.pick();
    if (picked == null || !mounted) return;

    setState(() => _busy = true);
    try {
      await ProgressPhotoService.add(_auth, bytes: picked.bytes, filename: picked.name);
      await _load();
    } on ApiException catch (e) {
      if (mounted) _say(e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _delete(ProgressPhoto photo) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Borrar foto'),
        content: Text('¿Borrar la foto del ${formatDate(photo.date)}?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancelar')),
          TextButton(onPressed: () => Navigator.pop(context, true), child: const Text('Borrar')),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    try {
      await ProgressPhotoService.delete(_auth, photo.id);
      if (!mounted) return;
      setState(() {
        _photos = _photos?.where((p) => p.id != photo.id).toList();
        _images.remove(photo.id);
      });
    } on ApiException catch (e) {
      if (mounted) _say(e.message);
    }
  }

  Widget _buildPhoto(ProgressPhoto photo) {
    final image = _images.putIfAbsent(photo.id, () => ProgressPhotoService.image(_auth, photo.id));

    return Card(
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            height: 240,
            child: FutureBuilder<List<int>>(
              future: image,
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return const Center(child: Icon(Icons.broken_image_outlined));
                }
                if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());

                return Image.memory(
                  Uint8List.fromList(snapshot.data!),
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) => const Center(child: Icon(Icons.broken_image_outlined)),
                );
              },
            ),
          ),
          ListTile(
            title: Text(formatDate(photo.date)),
            trailing: IconButton(
              icon: const Icon(Icons.delete_outline),
              tooltip: 'Borrar foto',
              onPressed: () => _delete(photo),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBody() {
    final photos = _photos;

    if (_error != null) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
            const SizedBox(height: 12),
            OutlinedButton(onPressed: _load, child: const Text('Reintentar')),
          ],
        ),
      );
    }
    if (photos == null) return const Center(child: CircularProgressIndicator());
    if (photos.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text('Todavía no tienes fotos. ¡Sube la primera para ver cómo cambias!', textAlign: TextAlign.center),
        ),
      );
    }

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [for (final photo in photos) _buildPhoto(photo)],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Fotos de progreso')),
      body: _buildBody(),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _busy ? null : _add,
        icon: const Icon(Icons.add_a_photo),
        label: const Text('Subir foto'),
      ),
    );
  }
}
