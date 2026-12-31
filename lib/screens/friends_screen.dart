import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/friend.dart';
import '../providers/auth_provider.dart';
import '../services/friend_service.dart';
import '../services/http_client.dart';
import '../services/usage_tracker.dart';
import '../widgets/friend_request_tile.dart';
import '../widgets/friend_tile.dart';
import '../widgets/state_view.dart';
import 'compare_screen.dart';
import 'friend_profile_screen.dart';
import '../widgets/chrome_card.dart';
import '../widgets/chrome_scaffold.dart';

// Amigos: el usuario añade a alguien por su nombre de usuario, acepta las solicitudes que le llegan
// y ve a quién tiene de amigo. Se llega desde el Perfil.
class FriendsScreen extends StatefulWidget {
  const FriendsScreen({super.key});

  @override
  State<FriendsScreen> createState() => _FriendsScreenState();
}

class _FriendsScreenState extends State<FriendsScreen> {
  final _usernameController = TextEditingController();

  FriendsData? _data;
  bool _loading = true;
  bool _sending = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    UsageTracker.instance.screen('Amigos');
    _load();
  }

  @override
  void dispose() {
    _usernameController.dispose();
    super.dispose();
  }

  // Mensaje legible de un fallo de la API
  String _message(Object e, String fallback) => e is ApiException ? e.message : fallback;

  Future<void> _load() async {
    final auth = context.read<AuthProvider>();

    try {
      final data = await FriendService.list(auth);
      if (!mounted) return;
      setState(() {
        _data = data;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = _message(e, 'No se han podido cargar tus amigos');
        _loading = false;
      });
    }
  }

  Future<void> _send() async {
    // La @ se puede escribir o no
    final username = _usernameController.text.trim().replaceFirst('@', '').toLowerCase();
    if (username.isEmpty) return;

    final auth = context.read<AuthProvider>();
    setState(() {
      _sending = true;
      _error = null;
    });

    try {
      await FriendService.sendRequest(auth, username);
      if (!mounted) return;
      _usernameController.clear();
      setState(() => _sending = false);
      await _load();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e is ApiException && e.status == 404
            ? 'No hay nadie con el nombre de usuario @$username'
            : _message(e, 'No se ha podido enviar la solicitud');
        _sending = false;
      });
    }
  }

  Future<void> _accept(FriendRequest request) async {
    final auth = context.read<AuthProvider>();

    try {
      await FriendService.accept(auth, request.id);
      if (!mounted) return;
      setState(() => _error = null);
      await _load();
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = _message(e, 'No se ha podido aceptar la solicitud'));
    }
  }

  // Cancela una solicitud que envié o rechaza una que recibí: es la misma llamada
  Future<void> _deleteRequest(FriendRequest request, String fallback) async {
    final auth = context.read<AuthProvider>();

    try {
      await FriendService.deleteRequest(auth, request.id);
      if (!mounted) return;
      setState(() => _error = null);
      await _load();
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = _message(e, fallback));
    }
  }

  // Antes de quitar a una amiga pide confirmación
  Future<void> _remove(Friend friend) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Quitar amiga'),
        content: Text('¿Quieres quitar a ${friend.name} de tus amigos?'),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(false), child: const Text('Cancelar')),
          TextButton(onPressed: () => Navigator.of(context).pop(true), child: const Text('Quitar')),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    final auth = context.read<AuthProvider>();

    try {
      await FriendService.remove(auth, friend.id);
      if (!mounted) return;
      setState(() => _error = null);
      await _load();
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = _message(e, 'No se ha podido quitar a tu amiga'));
    }
  }

  // Su perfil, con sus entrenos. Al volver se refresca la lista, por si ha dejado de ser amiga
  Future<void> _openProfile(Friend friend) async {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => FriendProfileScreen(friend: friend)));
    if (mounted) await _load();
  }

  @override
  Widget build(BuildContext context) {
    final data = _data;

    return ChromeScaffold(
      appBar: AppBar(title: const Text('Amigos')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // Buscador: el usuario se escribe con o sin @ y el botón de la derecha envía la solicitud
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _usernameController,
                  autocorrect: false,
                  onSubmitted: (_) => _send(),
                  decoration: const InputDecoration(hintText: 'Añadir por @usuario'),
                ),
              ),
              const SizedBox(width: 8),
              IconButton.filledTonal(
                onPressed: _sending ? null : _send,
                icon: const Icon(Icons.send_outlined),
                tooltip: 'Añadir',
              ),
            ],
          ),
          if (_error != null) ...[
            const SizedBox(height: 12),
            Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
          ],
          const SizedBox(height: 24),
          if (_loading)
            const Center(child: StateView.loading())
          else if (data != null) ..._lists(data),
        ],
      ),
    );
  }

  // Las solicitudes y las amigas. Sin nada de eso, un mensaje en vez de las listas vacías
  List<Widget> _lists(FriendsData data) {
    if (data.isEmpty) {
      // Sin el Center, la tarjeta ocupa el ancho de la pantalla como las demás
      return const [
        StateView.empty(
          title: 'Todavía no tienes amigos',
          message: 'Añade a alguien con su nombre de usuario',
        ),
      ];
    }

    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return [
      // Solicitudes recibidas: cuadro destacado en amarillo, con el contador
      if (data.requests.isNotEmpty) ...[
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: scheme.secondaryContainer,
            border: Border.all(color: scheme.primary),
            borderRadius: BorderRadius.circular(16),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(child: Text('Solicitudes recibidas', style: theme.textTheme.titleSmall)),
                  CircleAvatar(
                    radius: 10,
                    backgroundColor: scheme.primary,
                    child: Text('${data.requests.length}',
                        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: scheme.onPrimary)),
                  ),
                ],
              ),
              for (final request in data.requests) ...[
                const SizedBox(height: 12),
                FriendRequestTile(
                  request: request,
                  onReject: () => _deleteRequest(request, 'No se ha podido rechazar la solicitud'),
                  onAccept: () => _accept(request),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 24),
      ],
      if (data.friends.isNotEmpty) ...[
        Text('Tus amigos', style: theme.textTheme.titleLarge),
        const SizedBox(height: 8),
        ChromeCard(
          margin: EdgeInsets.zero,
          clipBehavior: Clip.antiAlias,
          child: Column(
            children: [
              for (var i = 0; i < data.friends.length; i++) ...[
                if (i > 0) const Divider(height: 1),
                FriendTile(
                  friend: data.friends[i],
                  onOpen: () => _openProfile(data.friends[i]),
                  onCompare: () =>
                      Navigator.of(context).push(MaterialPageRoute(builder: (_) => CompareScreen(friend: data.friends[i]))),
                  onRemove: () => _remove(data.friends[i]),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 24),
      ],
      if (data.sent.isNotEmpty) ...[
        Text('Solicitudes enviadas', style: theme.textTheme.labelMedium?.copyWith(color: scheme.onSurfaceVariant)),
        const SizedBox(height: 8),
        ChromeCard(
          margin: EdgeInsets.zero,
          child: Column(
            children: [
              for (final request in data.sent)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  child: Row(
                    children: [
                      FriendAvatar(name: request.user.name),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(request.user.username == null ? request.user.name : '@${request.user.username}',
                                style: theme.textTheme.titleSmall),
                            Text('Pendiente', style: theme.textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant)),
                          ],
                        ),
                      ),
                      OutlinedButton(
                        onPressed: () => _deleteRequest(request, 'No se ha podido cancelar la solicitud'),
                        style: OutlinedButton.styleFrom(shape: const StadiumBorder(), foregroundColor: scheme.onSurface),
                        child: const Text('Cancelar'),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ],
    ];
  }
}
