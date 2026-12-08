import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/friend.dart';
import '../providers/auth_provider.dart';
import '../services/friend_service.dart';
import '../services/http_client.dart';
import 'compare_screen.dart';
import 'friend_profile_screen.dart';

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

    return Scaffold(
      appBar: AppBar(title: const Text('Amigos')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text('Añadir una amiga', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          TextField(
            controller: _usernameController,
            autocorrect: false,
            onSubmitted: (_) => _send(),
            decoration: const InputDecoration(labelText: 'Nombre de usuario', prefixText: '@', border: OutlineInputBorder()),
          ),
          const SizedBox(height: 8),
          FilledButton(onPressed: _sending ? null : _send, child: const Text('Añadir')),
          if (_error != null) ...[
            const SizedBox(height: 12),
            Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
          ],
          const SizedBox(height: 24),
          if (_loading)
            const Center(child: Padding(padding: EdgeInsets.all(16), child: CircularProgressIndicator()))
          else if (data != null) ..._lists(data),
        ],
      ),
    );
  }

  // Las solicitudes y las amigas. Sin nada de eso, un mensaje en vez de las listas vacías
  List<Widget> _lists(FriendsData data) {
    if (data.isEmpty) return [const Text('Todavía no tienes amigos. Añade a alguien con su nombre de usuario')];

    return [
      if (data.requests.isNotEmpty) ...[
        Text('Solicitudes recibidas', style: Theme.of(context).textTheme.titleMedium),
        for (final request in data.requests)
          Card(
            child: ListTile(
              title: Text(request.user.name),
              subtitle: request.user.username == null ? null : Text('@${request.user.username}'),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextButton(
                    onPressed: () => _deleteRequest(request, 'No se ha podido rechazar la solicitud'),
                    child: const Text('Rechazar'),
                  ),
                  TextButton(onPressed: () => _accept(request), child: const Text('Aceptar')),
                ],
              ),
            ),
          ),
        const SizedBox(height: 16),
      ],
      if (data.sent.isNotEmpty) ...[
        Text('Solicitudes enviadas', style: Theme.of(context).textTheme.titleMedium),
        for (final request in data.sent)
          Card(
            child: ListTile(
              title: Text(request.user.name),
              subtitle: request.user.username == null ? null : Text('@${request.user.username}'),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text('Pendiente'),
                  TextButton(
                    onPressed: () => _deleteRequest(request, 'No se ha podido cancelar la solicitud'),
                    child: const Text('Cancelar'),
                  ),
                ],
              ),
            ),
          ),
        const SizedBox(height: 16),
      ],
      if (data.friends.isNotEmpty) ...[
        Text('Mis amigas', style: Theme.of(context).textTheme.titleMedium),
        for (final friend in data.friends)
          Card(
            child: ListTile(
              title: Text(friend.name),
              subtitle: friend.username == null ? null : Text('@${friend.username}'),
              // Al tocarla se abre su perfil. A la derecha, comparar los músculos o quitarla
              onTap: () => _openProfile(friend),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextButton(
                    onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => CompareScreen(friend: friend))),
                    child: const Text('Comparar'),
                  ),
                  IconButton(onPressed: () => _remove(friend), icon: const Icon(Icons.person_remove_outlined), tooltip: 'Quitar'),
                ],
              ),
            ),
          ),
      ],
    ];
  }
}
