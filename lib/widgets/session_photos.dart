import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../models/session_photo.dart';
import '../providers/auth_provider.dart';
import '../services/http_client.dart';
import '../services/session_photo_picker.dart';
import '../services/session_photo_service.dart';
import '../utils/camera_permission.dart';

import 'chrome_card.dart';
// Las fotos de un entrenamiento, dentro de su detalle: añadir, elegir quién las ve y borrar
class SessionPhotos extends StatefulWidget {
  final String sessionId;
  final SessionPhotoPicker pick;

  const SessionPhotos({super.key, required this.sessionId, this.pick = pickSessionPhoto});

  @override
  State<SessionPhotos> createState() => _SessionPhotosState();
}

class _SessionPhotosState extends State<SessionPhotos> {
  // null mientras cargan
  List<SessionPhoto>? _photos;
  // Las imágenes ya descargadas, por id de foto
  final _images = <String, Future<List<int>>>{};
  String? _error;
  bool _busy = false;

  AuthProvider get _auth => context.read<AuthProvider>();

  @override
  void initState() {
    super.initState();
    if (_hasSession) _load();
  }

  // Sin sesión (el detalle pintado suelto, como en algunos tests) no hay fotos que pedir
  bool get _hasSession => context.read<AuthProvider?>() != null;

  Future<void> _load() async {
    try {
      final photos = await SessionPhotoService.list(_auth, widget.sessionId);
      if (!mounted) return;
      setState(() => _photos = photos);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _error = 'No se han podido cargar las fotos: ${e.message}');
    }
  }

  // Hace un cambio en la API y vuelve a pedir la lista. Si falla, se enseña el motivo
  Future<void> _change(Future<void> Function() action) async {
    setState(() {
      _busy = true;
      _error = null;
    });

    try {
      await action();
    } on ApiException catch (e) {
      _error = e.message;
    }

    await _load();
    if (!mounted) return;
    setState(() => _busy = false);
  }

  // Abre la cámara o la galería. Si no puede (por ejemplo, sin permiso para la cámara), dice por qué
  Future<PickedPhoto?> _pick({required bool camera}) async {
    try {
      return await widget.pick(camera: camera);
    } on PlatformException catch (e) {
      if (mounted) setState(() => _error = photoPickError(e));
      return null;
    }
  }

  Future<void> _add() async {
    if ((_photos?.length ?? 0) >= maxSessionPhotos) {
      setState(() => _error = 'El máximo son $maxSessionPhotos fotos por entrenamiento');
      return;
    }

    final choice = await showModalBottomSheet<({bool camera, bool forFriends})>(
      context: context,
      builder: (_) => const _AddPhotoSheet(),
    );
    if (choice == null || !mounted) return;

    final picked = await _pick(camera: choice.camera);
    if (picked == null || !mounted) return;

    final type = sessionPhotoType(picked.name);
    if (type == null) {
      setState(() => _error = 'Solo valen fotos JPG o PNG');
      return;
    }
    if (picked.bytes.length > maxSessionPhotoBytes) {
      setState(() => _error = 'La foto no puede pasar de 10 MB');
      return;
    }

    final auth = _auth;
    await _change(() async {
      final photo = await SessionPhotoService.add(auth, widget.sessionId,
          bytes: picked.bytes, filename: picked.name, contentType: type);
      if (choice.forFriends) {
        await SessionPhotoService.setVisibility(auth, widget.sessionId, photo.id, forFriends: true);
      }
    });
  }

  Future<void> _delete(SessionPhoto photo) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: const Text('¿Borrar la foto?'),
        content: const Text('No se puede deshacer.'),
        actions: [
          TextButton(onPressed: () => Navigator.of(dialog).pop(false), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.of(dialog).pop(true), child: const Text('Borrar')),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    final auth = _auth;
    await _change(() => SessionPhotoService.delete(auth, widget.sessionId, photo.id));
  }

  Widget _tile(SessionPhoto photo) {
    final image = _images.putIfAbsent(
        photo.id, () => SessionPhotoService.image(_auth, widget.sessionId, photo.id));

    return SizedBox(
      width: 160,
      child: ChromeCard(
        clipBehavior: Clip.antiAlias,
        child: Column(
          children: [
            SizedBox(
              height: 160,
              width: double.infinity,
              child: FutureBuilder<List<int>>(
                future: image,
                builder: (_, snapshot) {
                  if (snapshot.hasError) return const Icon(Icons.broken_image_outlined);
                  if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());

                  return Image.memory(Uint8List.fromList(snapshot.data!),
                      fit: BoxFit.cover,
                      semanticLabel: 'Foto del entrenamiento',
                      errorBuilder: (_, __, ___) => const Icon(Icons.broken_image_outlined));
                },
              ),
            ),
            Row(
              children: [
                const SizedBox(width: 8),
                Expanded(child: Text(photo.visibilityLabel, style: const TextStyle(fontSize: 12))),
                PopupMenuButton<String>(
                  tooltip: 'Opciones de la foto',
                  enabled: !_busy,
                  onSelected: (value) {
                    if (value == 'delete') {
                      _delete(photo);
                      return;
                    }
                    final auth = _auth;
                    _change(() => SessionPhotoService.setVisibility(auth, widget.sessionId, photo.id,
                        forFriends: !photo.forFriends));
                  },
                  itemBuilder: (_) => [
                    PopupMenuItem(
                        value: 'visibility',
                        child: Text(photo.forFriends ? 'Que la vea solo yo' : 'Que la vean mis amigas')),
                    const PopupMenuItem(value: 'delete', child: Text('Borrar foto')),
                  ],
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final photos = _photos;
    if (!_hasSession) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('Fotos', style: TextStyle(fontWeight: FontWeight.bold)),
        const SizedBox(height: 8),
        if (photos != null && photos.isNotEmpty)
          Wrap(spacing: 8, runSpacing: 8, children: [for (final photo in photos) _tile(photo)]),
        if (_error != null)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
          ),
        if (_busy) const LinearProgressIndicator(),
        OutlinedButton.icon(
            onPressed: _busy ? null : _add,
            icon: const Icon(Icons.add_a_photo_outlined),
            label: const Text('Añadir foto')),
      ],
    );
  }
}

// De dónde sale la foto y quién la verá. Por defecto, solo yo
class _AddPhotoSheet extends StatefulWidget {
  const _AddPhotoSheet();

  @override
  State<_AddPhotoSheet> createState() => _AddPhotoSheetState();
}

class _AddPhotoSheetState extends State<_AddPhotoSheet> {
  bool _forFriends = false;

  void _choose(bool camera) =>
      Navigator.of(context).pop((camera: camera, forFriends: _forFriends));

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SwitchListTile(
              title: const Text('Que la vean mis amigas'),
              subtitle: Text(_forFriends ? 'La veréis tú y tus amigas' : 'Solo la verás tú'),
              value: _forFriends,
              onChanged: (value) => setState(() => _forFriends = value)),
          ListTile(
              leading: const Icon(Icons.photo_camera_outlined),
              title: const Text('Hacer una foto'),
              onTap: () => _choose(true)),
          ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: const Text('Elegir de la galería'),
              onTap: () => _choose(false)),
        ],
      ),
    );
  }
}
