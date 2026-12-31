import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/progress.dart';
import '../models/progress_photo.dart';
import '../providers/auth_provider.dart';
import '../services/http_client.dart';
import '../services/progress_photo_picker.dart';
import '../services/progress_photo_service.dart';
import '../services/usage_tracker.dart';
import '../theme/app_palette.dart';
import '../widgets/state_view.dart';
import 'progress_photo_compare_screen.dart';
import '../widgets/kit/kit.dart';
import '../widgets/kit/pressable.dart';
import '../widgets/chrome_scaffold.dart';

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
  // Modo comparar: las fotos elegidas (como mucho dos)
  bool _comparing = false;
  final _selected = <String>[];

  AuthProvider get _auth => context.read<AuthProvider>();

  @override
  void initState() {
    super.initState();
    UsageTracker.instance.screen('Fotos de progreso');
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
    showNotice(context, message, icon: Icons.error_outline_rounded, bottom: 96);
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

  void _toggleComparing() {
    setState(() {
      _comparing = !_comparing;
      _selected.clear();
    });
  }

  // Elige o quita una foto. Una tercera no se suma: antes hay que quitar una de las dos
  void _toggleSelected(ProgressPhoto photo) {
    setState(() {
      if (_selected.contains(photo.id)) {
        _selected.remove(photo.id);
      } else if (_selected.length < 2) {
        _selected.add(photo.id);
      }
    });
  }

  // Abre las dos fotos elegidas lado a lado, la más antigua a la izquierda
  void _openComparison() {
    final chosen = (_photos ?? []).where((p) => _selected.contains(p.id)).toList();
    if (chosen.length != 2) return;
    chosen.sort((a, b) => a.date.compareTo(b.date));

    UsageTracker.instance.screen('Comparar fotos');
    Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => ProgressPhotoCompareScreen(
        older: chosen[0],
        newer: chosen[1],
        olderImage: _images.putIfAbsent(chosen[0].id, () => ProgressPhotoService.image(_auth, chosen[0].id)),
        newerImage: _images.putIfAbsent(chosen[1].id, () => ProgressPhotoService.image(_auth, chosen[1].id)),
      ),
    ));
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
        _selected.remove(photo.id);
      });
    } on ApiException catch (e) {
      if (mounted) _say(e.message);
    }
  }

  Widget _buildPhoto(ProgressPhoto photo) {
    final image = _images.putIfAbsent(photo.id, () => ProgressPhotoService.image(_auth, photo.id));

    final selected = _selected.contains(photo.id);

    final shape = BorderRadius.circular(18);
    final picture = ClipRRect(
      borderRadius: shape,
      child: SizedBox(
        height: 240,
        child: FutureBuilder<List<int>>(
          future: image,
          builder: (context, snapshot) {
            if (snapshot.hasError) return const Center(child: Icon(Icons.broken_image_outlined));
            if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());

            return Image.memory(
              Uint8List.fromList(snapshot.data!),
              fit: BoxFit.cover,
              width: double.infinity,
              errorBuilder: (_, __, ___) => const Center(child: Icon(Icons.broken_image_outlined)),
            );
          },
        ),
      ),
    );
    final card = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // La foto elegida para comparar se marca con un marco del color de acento
        DecoratedBox(
          position: DecorationPosition.foreground,
          decoration: BoxDecoration(borderRadius: shape, border: selected ? Border.all(color: context.palette.accent, width: 3) : null),
          child: picture,
        ),
        KitRow(
          title: formatDate(photo.date),
          trailing: _comparing
              ? Icon(selected ? Icons.check_circle : Icons.circle_outlined)
              : IconButton(
                  icon: const Icon(Icons.delete_outline),
                  tooltip: 'Borrar foto',
                  onPressed: () => _delete(photo),
                ),
          last: true,
        ),
      ],
    );

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: _comparing ? Pressable(onTap: () => _toggleSelected(photo), selected: selected, borderRadius: shape, child: card) : card,
    );
  }

  Widget _buildBody() {
    final photos = _photos;

    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: StateView.error(message: _error, onRetry: _load),
        ),
      );
    }
    if (photos == null) return const Center(child: StateView.loading());
    if (photos.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: StateView.empty(
            title: 'Todavía no tienes fotos',
            message: '¡Sube la primera para ver cómo cambias!',
          ),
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
    return ChromeScaffold(
      appBar: AppBar(
        title: Text(_comparing ? 'Elige dos fotos' : 'Fotos de progreso'),
        leading: _comparing ? IconButton(icon: const Icon(Icons.close), tooltip: 'Cancelar', onPressed: _toggleComparing) : null,
        actions: [
          if (_comparing)
            TextButton(onPressed: _selected.length == 2 ? _openComparison : null, child: const Text('Comparar'))
          else if ((_photos?.length ?? 0) >= 2)
            IconButton(icon: const Icon(Icons.compare), tooltip: 'Comparar', onPressed: _toggleComparing),
        ],
      ),
      body: _buildBody(),
      bottomNavigationBar: _comparing
          ? null
          : SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                child: MetalButton(label: 'Subir foto', kind: MetalButtonKind.gold, icon: Icons.add_a_photo_outlined, busy: _busy, onPressed: _add),
              ),
            ),
    );
  }
}
