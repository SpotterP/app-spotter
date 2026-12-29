import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../models/group.dart';
import '../models/period_muscles.dart';
import '../providers/auth_provider.dart';
import '../services/group_service.dart';
import '../services/http_client.dart';
import '../services/socket_service.dart';
import '../theme/app_colors.dart';
import '../widgets/friend_tile.dart';
import '../widgets/state_view.dart';

class GroupScreen extends StatefulWidget {
  final String groupId;

  const GroupScreen({super.key, required this.groupId});

  @override
  State<GroupScreen> createState() => _GroupScreenState();
}

class _GroupScreenState extends State<GroupScreen> {
  final _inviteController = TextEditingController();
  final _messageController = TextEditingController();
  final _socket = SocketService();

  Group? _group;
  List<GroupMessage> _messages = [];
  GroupStats? _stats;
  int _days = 30;
  bool _loading = true;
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
    _inviteController.dispose();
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

  Future<void> _loadStats() async {
    final auth = context.read<AuthProvider>();

    try {
      final stats = await GroupService.stats(auth, widget.groupId, _days);
      if (!mounted) return;
      setState(() => _stats = stats);
    } catch (_) {
      // si fallan las graficas no bloqueamos la pantalla
    }
  }

  Future<void> _invite() async {
    final username =
        _inviteController.text.trim().replaceFirst('@', '').toLowerCase();
    if (username.isEmpty) return;

    final auth = context.read<AuthProvider>();

    try {
      await GroupService.invite(auth, widget.groupId, username);
      if (!mounted) return;
      _inviteController.clear();
      setState(() => _error = null);
      await _load();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e is ApiException && e.status == 404
            ? 'No hay nadie con el nombre de usuario @$username'
            : _message(e, 'No se ha podido enviar la invitación');
      });
    }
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
      _addMessage(message);
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = _message(e, 'No se ha podido enviar el mensaje'));
    }
  }

  Future<void> _removeMember(String memberId) async {
    final auth = context.read<AuthProvider>();

    try {
      await GroupService.removeMember(auth, widget.groupId, memberId);
      await _load();
      await _loadStats();
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = _message(e, 'No se ha podido quitar al miembro'));
    }
  }

  Future<void> _delete() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Borrar grupo'),
        content:
            const Text('¿Quieres borrar el grupo? También se borra el chat.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Cancelar')),
          TextButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: const Text('Borrar')),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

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
    final theme = Theme.of(context);
    final myId = context.watch<AuthProvider>().user?.id;
    final isOwner = group != null && group.owner.id == myId;

    return Scaffold(
      appBar: AppBar(
        title: Text(group?.name ?? 'Grupo'),
        actions: [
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
              ? Center(child: StateView.error(message: _error, onRetry: _load))
              : ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    Text(
                      'de ${group.owner.name}${group.date != null ? ' · ${DateFormat('dd/MM/yyyy').format(group.date!)}' : ''}',
                      style: theme.textTheme.bodyMedium,
                    ),
                    if (_error != null) ...[
                      const SizedBox(height: 8),
                      Text(_error!,
                          style: TextStyle(color: theme.colorScheme.error)),
                    ],
                    const SizedBox(height: 16),
                    if (group.workout != null) ...[
                      Card(
                        margin: EdgeInsets.zero,
                        child: Padding(
                          padding: const EdgeInsets.all(12),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('Rutina del grupo: ${group.workout!.name}',
                                  style: theme.textTheme.titleMedium),
                              const SizedBox(height: 8),
                              for (final exercise in group.workout!.exercises)
                                Text(
                                    '${exercise.name} · ${exercise.sets} × ${exercise.reps}'),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                    ],
                    Text('Miembros', style: theme.textTheme.titleLarge),
                    const SizedBox(height: 8),
                    Card(
                      margin: EdgeInsets.zero,
                      child: Column(
                        children: [
                          for (final member in group.members)
                            ListTile(
                              leading: FriendAvatar(name: member.name),
                              title: Text(member.name),
                              subtitle: member.username != null
                                  ? Text('@${member.username}')
                                  : null,
                              trailing: isOwner && member.id != group.owner.id
                                  ? IconButton(
                                      onPressed: () => _removeMember(member.id),
                                      icon: const Icon(
                                          Icons.person_remove_outlined),
                                      tooltip: 'Quitar',
                                    )
                                  : null,
                            ),
                          for (final person in group.invited)
                            ListTile(
                              leading: FriendAvatar(name: person.name),
                              title: Text(person.name),
                              subtitle: const Text('Invitación pendiente'),
                            ),
                        ],
                      ),
                    ),
                    if (isOwner) ...[
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: _inviteController,
                              autocorrect: false,
                              onSubmitted: (_) => _invite(),
                              decoration: const InputDecoration(
                                  hintText: 'Invitar por @usuario'),
                            ),
                          ),
                          const SizedBox(width: 8),
                          IconButton.filledTonal(
                            onPressed: _invite,
                            icon: const Icon(Icons.person_add_alt_outlined),
                            tooltip: 'Invitar',
                          ),
                        ],
                      ),
                    ],
                    const SizedBox(height: 24),
                    Row(
                      children: [
                        Expanded(
                            child: Text('Chat',
                                style: theme.textTheme.titleLarge)),
                        // tambien recarga las graficas, por si ha entrado alguien nuevo
                        IconButton(
                          onPressed: () {
                            _load();
                            _loadStats();
                          },
                          icon: const Icon(Icons.refresh),
                          tooltip: 'Actualizar',
                        ),
                      ],
                    ),
                    Card(
                      margin: EdgeInsets.zero,
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (_messages.isEmpty)
                              const Text('Todavía no hay mensajes'),
                            for (final message in _messages)
                              Padding(
                                padding: const EdgeInsets.only(bottom: 8),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      '${message.author.name} · ${DateFormat('HH:mm').format(message.createdAt)}',
                                      style: theme.textTheme.labelSmall,
                                    ),
                                    Text(message.text),
                                  ],
                                ),
                              ),
                            Row(
                              children: [
                                Expanded(
                                  child: TextField(
                                    controller: _messageController,
                                    maxLength: 500,
                                    onSubmitted: (_) => _send(),
                                    decoration: const InputDecoration(
                                        hintText: 'Escribe un mensaje',
                                        counterText: ''),
                                  ),
                                ),
                                IconButton(
                                    onPressed: _send,
                                    icon: const Icon(Icons.send_outlined),
                                    tooltip: 'Enviar'),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 24),
                    Text('Gráficas del grupo',
                        style: theme.textTheme.titleLarge),
                    const SizedBox(height: 8),
                    SegmentedButton<int>(
                      showSelectedIcon: false,
                      segments: const [
                        ButtonSegment(value: 7, label: Text('Semana')),
                        ButtonSegment(value: 30, label: Text('Mes')),
                      ],
                      selected: {_days},
                      onSelectionChanged: (selection) {
                        setState(() => _days = selection.first);
                        _loadStats();
                      },
                    ),
                    const SizedBox(height: 16),
                    if (_stats != null) ...[
                      Text('Volumen del grupo por músculo',
                          style: theme.textTheme.titleSmall),
                      const SizedBox(height: 8),
                      ..._bars(_stats!.muscles, true),
                      const SizedBox(height: 16),
                      Text('Volumen de cada miembro',
                          style: theme.textTheme.titleSmall),
                      const SizedBox(height: 8),
                      ..._bars(_stats!.members, false),
                      Text('Volumen en kg (repeticiones × peso)',
                          style: theme.textTheme.bodySmall),
                    ],
                  ],
                ),
    );
  }

  List<Widget> _bars(List<GroupBar> items, bool muscles) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final color = muscles
        ? (dark ? AppColors.spot : AppColors.lightSpotText)
        : (dark ? AppColors.darkSuccess : AppColors.lightSuccess);
    final maxVal = items.fold<double>(1, (m, item) => math.max(m, item.volume));

    return [
      for (final item in items)
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(muscles
                      ? (categoryNames[item.label] ?? item.label)
                      : item.label),
                  Text('${item.volume.round()} kg'),
                ],
              ),
              const SizedBox(height: 4),
              Align(
                alignment: Alignment.centerLeft,
                child: FractionallySizedBox(
                  widthFactor: (item.volume / maxVal).clamp(0.0, 1.0),
                  child: Container(
                    height: 10,
                    decoration: BoxDecoration(
                        color: color, borderRadius: BorderRadius.circular(6)),
                  ),
                ),
              ),
            ],
          ),
        ),
    ];
  }
}
