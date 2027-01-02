import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/group.dart';
import '../models/workout.dart';
import '../providers/auth_provider.dart';
import '../services/group_service.dart';
import '../services/http_client.dart';
import '../services/socket_service.dart';
import '../services/workout_service.dart';
import '../widgets/access_field.dart';
import '../widgets/chrome_scaffold.dart';
import '../widgets/friend_tile.dart';
import '../widgets/groups/group_dates.dart';
import '../widgets/groups/new_group_sheet.dart';
import '../widgets/kit/kit.dart';
import '../widgets/state_view.dart';
import 'group_screen.dart';

// Tus grupos para entrenar juntos: las invitaciones primero, luego tus grupos y "Nuevo grupo"
class GroupsScreen extends StatefulWidget {
  const GroupsScreen({super.key});

  @override
  State<GroupsScreen> createState() => _GroupsScreenState();
}

class _GroupsScreenState extends State<GroupsScreen> {
  final _socket = SocketService();

  GroupsData? _data;
  late final Future<List<Workout>> _workouts;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
    _workouts = _loadWorkouts();

    // Si me invitan a un grupo mientras estoy aquí, la lista se refresca sola
    final auth = context.read<AuthProvider>();
    _socket.connectGroupInvitations(() => auth.token, () {
      if (mounted) _load();
    });
  }

  @override
  void dispose() {
    _socket.disconnect();
    super.dispose();
  }

  String _message(Object e, String fallback) => e is ApiException ? e.message : fallback;

  Future<void> _load() async {
    final auth = context.read<AuthProvider>();

    try {
      final data = await GroupService.list(auth);
      if (!mounted) return;
      setState(() {
        _data = data;
        _error = null;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = _message(e, 'No se han podido cargar tus grupos');
        _loading = false;
      });
    }
  }

  Future<void> _retry() async {
    setState(() {
      _error = null;
      _loading = true;
    });
    await _load();
  }

  // Las rutinas son opcionales: sin ellas se puede crear el grupo igual
  Future<List<Workout>> _loadWorkouts() async {
    final auth = context.read<AuthProvider>();

    try {
      return await WorkoutService.myWorkouts(auth);
    } catch (_) {
      return [];
    }
  }

  Future<String?> _create(String name, DateTime? date, String? workoutId) async {
    final auth = context.read<AuthProvider>();

    try {
      await GroupService.create(auth, name, date, workoutId);
    } catch (e) {
      return _message(e, 'No se ha podido crear el grupo');
    }
    if (mounted) {
      setState(() => _error = null);
      await _load();
    }
    return null;
  }

  void _openNewGroup() {
    showKitSheet<void>(
      context,
      title: 'Nuevo grupo',
      builder: (_) => NewGroupSheet(workouts: _workouts, onCreate: _create),
    );
  }

  Future<void> _accept(Group group) async {
    final auth = context.read<AuthProvider>();

    try {
      await GroupService.accept(auth, group.id);
      if (!mounted) return;
      setState(() => _error = null);
      await _load();
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = _message(e, 'No se ha podido aceptar la invitación'));
    }
  }

  Future<void> _reject(Group group) async {
    final auth = context.read<AuthProvider>();

    try {
      await GroupService.reject(auth, group.id);
      if (!mounted) return;
      setState(() => _error = null);
      await _load();
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = _message(e, 'No se ha podido rechazar la invitación'));
    }
  }

  // al volver del grupo se refresca la lista por si lo han borrado o me han echado
  Future<void> _open(Group group) async {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => GroupScreen(groupId: group.id)));
    if (mounted) await _load();
  }

  @override
  Widget build(BuildContext context) {
    final data = _data;

    return ChromeScaffold(
      appBar: AppBar(title: Text('GRUPOS', semanticsLabel: 'Grupos', style: displayStyle(context, size: 24))),
      body: _loading
          ? const Center(child: StateView.loading())
          : data == null
              ? Center(child: SingleChildScrollView(child: StateView.error(message: _error, onRetry: _retry)))
              : RefreshIndicator(
                  onRefresh: _load,
                  child: ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: EdgeInsets.fromLTRB(16, 8, 16, 24 + MediaQuery.paddingOf(context).bottom),
                    children: [
                      if (_error != null) ...[FormMessage(_error!), const SizedBox(height: 12)],
                      ..._lists(data),
                    ],
                  ),
                ),
    );
  }

  List<Widget> _lists(GroupsData data) {
    final empty = data.groups.isEmpty;

    return [
      if (data.invitations.isNotEmpty) ...[
        const SectionTitle('Invitaciones'),
        for (final group in data.invitations) _Invitation(group: group, onAccept: _accept, onReject: _reject),
      ],
      const SectionTitle('Tus grupos'),
      if (empty)
        StateView.empty(
          icon: Icons.groups_outlined,
          title: 'Todavía no estás en ningún grupo',
          message: 'Crea uno para quedar a entrenar e invita a tus amigos',
          actionLabel: 'Nuevo grupo',
          onAction: _openNewGroup,
        )
      else ...[
        for (var i = 0; i < data.groups.length; i++) _row(data.groups[i], i == data.groups.length - 1),
        const SizedBox(height: 16),
        MetalButton(label: 'Nuevo grupo', icon: Icons.add, onPressed: _openNewGroup),
      ],
    ];
  }

  Widget _row(Group group, bool last) {
    final people = '${group.membersCount} ${group.membersCount == 1 ? 'persona' : 'personas'}';

    return KitRow(
      leading: FriendAvatar(name: group.name),
      title: group.name,
      subtitle: group.date == null ? people : '$people, el ${longDay(group.date!)}',
      trailing: const Icon(Icons.chevron_right),
      last: last,
      onTap: () => _open(group),
    );
  }
}

class _Invitation extends StatelessWidget {
  const _Invitation({required this.group, required this.onAccept, required this.onReject});

  final Group group;
  final ValueChanged<Group> onAccept;
  final ValueChanged<Group> onReject;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return MetalSurface(
      metal: Metal.plain,
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(group.name, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
          Text('Te invita ${group.owner.name}', style: TextStyle(color: theme.colorScheme.onSurfaceVariant)),
          const SizedBox(height: 12),
          // Si no caben lado a lado, se ponen uno debajo del otro
          OverflowBar(
            spacing: 8,
            overflowSpacing: 4,
            children: [
              MetalButton(label: 'Aceptar', height: 46, expand: false, onPressed: () => onAccept(group)),
              MetalButton(label: 'Rechazar', kind: MetalButtonKind.text, height: 46, expand: false, onPressed: () => onReject(group)),
            ],
          ),
        ],
      ),
    );
  }
}
