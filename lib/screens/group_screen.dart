import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/friend.dart';
import '../models/group.dart';
import '../providers/auth_provider.dart';
import '../services/group_service.dart';
import '../services/http_client.dart';
import '../services/socket_service.dart';
import '../widgets/chrome_scaffold.dart';
import '../widgets/groups/group_chat.dart';
import '../widgets/groups/group_info.dart';
import '../widgets/groups/group_volume.dart';
import '../widgets/groups/invite_sheet.dart';
import '../widgets/kit/kit.dart';
import '../widgets/state_view.dart';

enum _Tab { info, chat, volume }

// Un grupo, repartido en tres apartados: Grupo, Chat y Volumen
class GroupScreen extends StatefulWidget {
  final String groupId;

  const GroupScreen({super.key, required this.groupId});

  @override
  State<GroupScreen> createState() => _GroupScreenState();
}

class _GroupScreenState extends State<GroupScreen> {
  final _messageController = TextEditingController();
  final _socket = SocketService();

  Group? _group;
  List<GroupMessage> _messages = [];
  GroupStats? _stats;
  bool _statsFailed = false;
  int _days = 30;
  _Tab _tab = _Tab.info;
  bool _loading = true;
  // Se enseña en el apartado en el que se está
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
    _loadStats();

    final auth = context.read<AuthProvider>();
    _socket.connectGroupChat(() => auth.token, (json) {
      final message = GroupMessage.fromJson(json);
      if (!mounted || message.group != widget.groupId) return;
      _addMessage(message);
    });
  }

  @override
  void dispose() {
    _socket.disconnect();
    _messageController.dispose();
    super.dispose();
  }

  String _message(Object e, String fallback) =>
      e is ApiException ? e.message : fallback;

  // añade un mensaje si no estaba ya (puede llegar por el socket y por la respuesta del POST)
  void _addMessage(GroupMessage message) {
    if (_messages.any((m) => m.id == message.id)) return;
    setState(() => _messages = [..._messages, message]);
  }

  Future<void> _load() async {
    final auth = context.read<AuthProvider>();

    try {
      final group = await GroupService.get(auth, widget.groupId);
      final messages = await GroupService.messages(auth, widget.groupId);
      if (!mounted) return;
      setState(() {
        _group = group;
        _messages = messages;
        _error = null;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = _message(e, 'No se ha podido cargar el grupo');
        _loading = false;
      });
    }
  }

  Future<void> _retry() async {
    setState(() {
      _error = null;
      _loading = true;
    });
    await Future.wait([_load(), _loadStats()]);
  }

  // Al tirar hacia abajo se recargan el grupo y las gráficas, por si ha entrado alguien nuevo
  Future<void> _refresh() => Future.wait([_load(), _loadStats()]);

  Future<void> _loadStats() async {
    final auth = context.read<AuthProvider>();
    // Si mientras tanto se cambia entre semana y mes, la respuesta vieja ya no vale
    final days = _days;
    if (_statsFailed) setState(() => _statsFailed = false);

    try {
      final stats = await GroupService.stats(auth, widget.groupId, days);
      if (!mounted || days != _days) return;
      setState(() => _stats = stats);
    } catch (_) {
      // si fallan las graficas no bloqueamos la pantalla: se ve el error en su apartado
      if (mounted && days == _days) setState(() => _statsFailed = true);
    }
  }

  Future<String?> _invite(String username) async {
    final auth = context.read<AuthProvider>();

    try {
      await GroupService.invite(auth, widget.groupId, username);
    } catch (e) {
      return e is ApiException && e.status == 404
          ? 'No hay nadie con el nombre de usuario @$username'
          : _message(e, 'No se ha podido enviar la invitación');
    }
    if (mounted) await _load();
    return null;
  }

  void _openInvite() {
    showKitSheet<void>(context, title: 'Invitar', builder: (_) => InviteSheet(onInvite: _invite));
  }

  Future<void> _send() async {
    final text = _messageController.text.trim();
    if (text.isEmpty) return;

    final auth = context.read<AuthProvider>();

    try {
      final message =
          await GroupService.sendMessage(auth, widget.groupId, text);
      if (!mounted) return;
      _messageController.clear();
      setState(() => _error = null);
      _addMessage(message);
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = _message(e, 'No se ha podido enviar el mensaje'));
    }
  }

  // Pregunta corta antes de algo que no se puede deshacer
  Future<bool> _confirm(String title, String text, String action) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(title),
        content: Text(text),
        actions: [
          TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Cancelar')),
          TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: Text(action,
                  style: TextStyle(color: Theme.of(dialogContext).colorScheme.error))),
        ],
      ),
    );
    return confirmed == true && mounted;
  }

  Future<void> _removeMember(Friend member) async {
    if (!await _confirm('Quitar del grupo', '¿Quitar a ${member.name} del grupo?', 'Quitar')) return;
    if (!mounted) return;

    final auth = context.read<AuthProvider>();

    try {
      await GroupService.removeMember(auth, widget.groupId, member.id);
      await _load();
      await _loadStats();
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = _message(e, 'No se ha podido quitar al miembro'));
    }
  }

  Future<void> _delete() async {
    if (!await _confirm('Borrar grupo', '¿Quieres borrar el grupo? También se borra el chat.', 'Borrar')) return;
    if (!mounted) return;

    final auth = context.read<AuthProvider>();

    try {
      await GroupService.delete(auth, widget.groupId);
      if (!mounted) return;
      Navigator.of(context).pop();
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = _message(e, 'No se ha podido borrar el grupo'));
    }
  }

  @override
  Widget build(BuildContext context) {
    final group = _group;
    final myId = context.watch<AuthProvider>().user?.id;
    final isOwner = group != null && group.owner.id == myId;
    final title = group?.name ?? 'Grupo';

    return ChromeScaffold(
      appBar: AppBar(
        title: Text(title.toUpperCase(),
            semanticsLabel: title, softWrap: false, overflow: TextOverflow.fade, style: displayStyle(context, size: 24)),
        actions: [
          // La alternativa a tirar hacia abajo
          if (group != null)
            IconButton(onPressed: _refresh, icon: const Icon(Icons.refresh), tooltip: 'Actualizar'),
          if (isOwner)
            IconButton(
                onPressed: _delete,
                icon: const Icon(Icons.delete_outline),
                tooltip: 'Borrar grupo'),
        ],
      ),
      body: _loading
          ? const Center(child: StateView.loading())
          : group == null
              ? Center(child: SingleChildScrollView(child: StateView.error(message: _error, onRetry: _retry)))
              : Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                      child: PillSelector<_Tab>(
                        semanticLabel: 'Apartados del grupo',
                        options: const [
                          PillOption(_Tab.info, 'Grupo', key: ValueKey('group-tab-info')),
                          PillOption(_Tab.chat, 'Chat', key: ValueKey('group-tab-chat')),
                          PillOption(_Tab.volume, 'Volumen', key: ValueKey('group-tab-volume')),
                        ],
                        value: _tab,
                        onChanged: (tab) => setState(() {
                          _tab = tab;
                          _error = null;
                        }),
                      ),
                    ),
                    Expanded(child: _body(group, myId, isOwner)),
                  ],
                ),
    );
  }

  Widget _body(Group group, String? myId, bool isOwner) {
    return switch (_tab) {
      _Tab.info => GroupInfo(
          group: group,
          isOwner: isOwner,
          error: _error,
          onRefresh: _refresh,
          onInvite: _openInvite,
          onRemove: _removeMember,
        ),
      _Tab.chat => GroupChat(
          messages: _messages,
          myId: myId,
          controller: _messageController,
          error: _error,
          onSend: _send,
          onRefresh: _refresh,
        ),
      _Tab.volume => GroupVolume(
          stats: _stats,
          failed: _statsFailed,
          days: _days,
          error: _error,
          onDays: (days) {
            setState(() => _days = days);
            _loadStats();
          },
          onRefresh: _refresh,
        ),
    };
  }
}
