import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/friend.dart';
import '../providers/auth_provider.dart';
import '../services/friend_service.dart';
import '../services/http_client.dart';
import '../services/usage_tracker.dart';
import '../theme/app_palette.dart';
import '../widgets/chrome_scaffold.dart';
import '../widgets/friend_request_tile.dart';
import '../widgets/friend_tile.dart';
import '../widgets/kit/kit.dart';
import '../widgets/profile/add_friend_sheet.dart';
import '../widgets/state_view.dart';
import 'friend_profile_screen.dart';

// Amigos: la lista completa, las solicitudes recibidas y enviadas y «Añadir a alguien». Se llega desde el Perfil.
class FriendsScreen extends StatefulWidget {
  const FriendsScreen({super.key});

  @override
  State<FriendsScreen> createState() => _FriendsScreenState();
}

class _FriendsScreenState extends State<FriendsScreen> {
  FriendsData? _data;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    UsageTracker.instance.screen('Amigos');
    _load();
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
        _error = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = _message(e, 'No se han podido cargar tus amigos');
        _loading = false;
      });
    }
  }

  Future<void> _add() async {
    if (await showAddFriendSheet(context) && mounted) await _load();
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

  // Su ficha. Al volver se refresca la lista, por si ha dejado de ser amiga
  Future<void> _openProfile(Friend friend) async {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => FriendProfileScreen(friend: friend)));
    if (mounted) await _load();
  }

  @override
  Widget build(BuildContext context) {
    final data = _data;

    return ChromeScaffold(
      appBar: AppBar(title: Text('AMIGOS', semanticsLabel: 'Amigos', style: displayStyle(context, size: 24))),
      body: ListView(
        padding: EdgeInsets.fromLTRB(16, 8, 16, 24 + MediaQuery.paddingOf(context).bottom),
        children: [
          MetalButton(
              label: 'Añadir a alguien',
              icon: Icons.person_add_alt,
              // Con solicitudes por contestar, el oro es para «Aceptar»
              kind: data != null && data.requests.isNotEmpty ? MetalButtonKind.steel : MetalButtonKind.gold,
              onPressed: _add),
          if (_error != null) ...[
            const SizedBox(height: 12),
            Text(_error!, style: TextStyle(color: context.palette.danger)),
          ],
          if (_loading)
            const Center(child: StateView.loading())
          else if (data == null) ...[
            const SizedBox(height: 8),
            MetalButton(label: 'Reintentar', height: 44, onPressed: _load),
          ] else
            ..._lists(data),
        ],
      ),
    );
  }

  // Las solicitudes y las amigas. Sin nada de eso, un mensaje en vez de las listas vacías
  List<Widget> _lists(FriendsData data) {
    if (data.isEmpty) {
      return const [
        SizedBox(height: 16),
        StateView.empty(title: 'Todavía no tienes amigos', message: 'Añade a alguien con su nombre de usuario'),
      ];
    }

    return [
      if (data.requests.isNotEmpty) ...[
        const SectionTitle('Solicitudes recibidas'),
        for (final request in data.requests)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: FriendRequestTile(
              request: request,
              onReject: () => _deleteRequest(request, 'No se ha podido rechazar la solicitud'),
              onAccept: () => _accept(request),
            ),
          ),
      ],
      if (data.friends.isNotEmpty) ...[
        const SectionTitle('Tus amigos'),
        for (final friend in data.friends) FriendTile(friend: friend, onOpen: () => _openProfile(friend)),
      ],
      if (data.sent.isNotEmpty) ...[
        const SectionTitle('Solicitudes enviadas'),
        for (final request in data.sent)
          KitRow(
            leading: FriendAvatar(name: request.user.name),
            title: request.user.username == null ? request.user.name : '@${request.user.username}',
            subtitle: 'Pendiente',
            trailing: MetalButton(
              label: 'Cancelar',
              expand: false,
              height: 44,
              fontSize: 14,
              onPressed: () => _deleteRequest(request, 'No se ha podido cancelar la solicitud'),
            ),
          ),
      ],
    ];
  }
}
