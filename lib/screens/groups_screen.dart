import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../models/group.dart';
import '../models/workout.dart';
import '../providers/auth_provider.dart';
import '../services/group_service.dart';
import '../services/http_client.dart';
import '../services/socket_service.dart';
import '../services/workout_service.dart';
import '../widgets/state_view.dart';
import 'group_screen.dart';

class GroupsScreen extends StatefulWidget {
  const GroupsScreen({super.key});

  @override
  State<GroupsScreen> createState() => _GroupsScreenState();
}

class _GroupsScreenState extends State<GroupsScreen> {
  final _nameController = TextEditingController();
  final _socket = SocketService();

  GroupsData? _data;
  DateTime? _date;
  List<Workout> _workouts = [];
  String? _workoutId;
  bool _loading = true;
  bool _creating = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
    _loadWorkouts();

    // Si me invitan a un grupo mientras estoy aquí, la lista se refresca sola
    final auth = context.read<AuthProvider>();
    _socket.connectGroupInvitations(() => auth.token, () {
      if (mounted) _load();
    });
  }

  @override
  void dispose() {
    _socket.disconnect();
    _nameController.dispose();
    super.dispose();
  }

  String _message(Object e, String fallback) =>
      e is ApiException ? e.message : fallback;

  Future<void> _load() async {
    final auth = context.read<AuthProvider>();

    try {
      final data = await GroupService.list(auth);
      if (!mounted) return;
      setState(() {
        _data = data;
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

  Future<void> _loadWorkouts() async {
    final auth = context.read<AuthProvider>();

    try {
      final workouts = await WorkoutService.myWorkouts(auth);
      if (!mounted) return;
      setState(() => _workouts = workouts);
    } catch (_) {}
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _date ?? now,
      firstDate: now.subtract(const Duration(days: 1)),
      lastDate: now.add(const Duration(days: 365)),
      // Los textos en español (la app no tiene las traducciones de Flutter, asi que los meses salen en ingles)
      helpText: 'Día del entreno',
      cancelText: 'Cancelar',
      confirmText: 'Aceptar',
    );
    if (picked != null) setState(() => _date = picked);
  }

  Future<void> _create() async {
    final name = _nameController.text.trim();
    if (name.isEmpty) {
      setState(() => _error = 'Escribe un nombre para el grupo');
      return;
    }

    final auth = context.read<AuthProvider>();
    setState(() {
      _creating = true;
      _error = null;
    });

    try {
      await GroupService.create(auth, name, _date, _workoutId);
      if (!mounted) return;
      _nameController.clear();
      setState(() {
        _date = null;
        _workoutId = null;
        _creating = false;
      });
      await _load();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = _message(e, 'No se ha podido crear el grupo');
        _creating = false;
      });
    }
  }

  Future<void> _accept(Group group) async {
    final auth = context.read<AuthProvider>();

    try {
      await GroupService.accept(auth, group.id);
      await _load();
    } catch (e) {
      if (!mounted) return;
      setState(
          () => _error = _message(e, 'No se ha podido aceptar la invitación'));
    }
  }

  Future<void> _reject(Group group) async {
    final auth = context.read<AuthProvider>();

    try {
      await GroupService.reject(auth, group.id);
      await _load();
    } catch (e) {
      if (!mounted) return;
      setState(
          () => _error = _message(e, 'No se ha podido rechazar la invitación'));
    }
  }

  // al volver del grupo se refresca la lista por si lo han borrado o me han echado
  Future<void> _open(Group group) async {
    await Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => GroupScreen(groupId: group.id)));
    if (mounted) await _load();
  }

  @override
  Widget build(BuildContext context) {
    final data = _data;
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text('Grupos')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text('Crear un grupo', style: theme.textTheme.titleLarge),
          const SizedBox(height: 8),
          TextField(
            controller: _nameController,
            maxLength: 60,
            decoration: const InputDecoration(hintText: 'Nombre del grupo'),
          ),
          DropdownButton<String?>(
            value: _workoutId,
            isExpanded: true,
            hint: const Text('Rutina del grupo (opcional)'),
            items: [
              const DropdownMenuItem<String?>(
                  value: null, child: Text('Rutina del grupo: sin rutina')),
              for (final workout in _workouts)
                DropdownMenuItem<String?>(
                    value: workout.id,
                    child: Text('Rutina del grupo: ${workout.name}')),
            ],
            onChanged: (value) => setState(() => _workoutId = value),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _pickDate,
                  icon: const Icon(Icons.calendar_today_outlined),
                  label: Text(_date == null
                      ? 'Día (opcional)'
                      : DateFormat('dd/MM/yyyy').format(_date!)),
                ),
              ),
              const SizedBox(width: 8),
              FilledButton(
                onPressed: _creating ? null : _create,
                child: const Text('Crear'),
              ),
            ],
          ),
          if (_error != null) ...[
            const SizedBox(height: 12),
            Text(_error!, style: TextStyle(color: theme.colorScheme.error)),
          ],
          const SizedBox(height: 24),
          if (_loading)
            const Center(child: StateView.loading())
          else if (data != null)
            ..._lists(data),
        ],
      ),
    );
  }

  List<Widget> _lists(GroupsData data) {
    final theme = Theme.of(context);

    return [
      if (data.invitations.isNotEmpty) ...[
        Text('Invitaciones', style: theme.textTheme.titleLarge),
        const SizedBox(height: 8),
        for (final group in data.invitations)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(group.name, style: theme.textTheme.titleSmall),
                  Text('de ${group.owner.name}',
                      style: theme.textTheme.bodySmall),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                          child: OutlinedButton(
                              onPressed: () => _reject(group),
                              child: const Text('Rechazar'))),
                      const SizedBox(width: 8),
                      Expanded(
                          child: FilledButton(
                              onPressed: () => _accept(group),
                              child: const Text('Aceptar'))),
                    ],
                  ),
                ],
              ),
            ),
          ),
        const SizedBox(height: 24),
      ],
      Text('Mis grupos', style: theme.textTheme.titleLarge),
      const SizedBox(height: 8),
      if (data.groups.isEmpty)
        const Center(
          child: StateView.empty(
            title: 'Todavía no estás en ningún grupo',
            message: 'Crea uno e invita a tus amigos',
          ),
        )
      else
        Card(
          margin: EdgeInsets.zero,
          child: Column(
            children: [
              for (final group in data.groups)
                ListTile(
                  leading: const Icon(Icons.groups_outlined),
                  title: Text(group.name),
                  subtitle: Text(
                    '${group.membersCount} ${group.membersCount == 1 ? 'miembro' : 'miembros'}'
                    '${group.date != null ? ' · ${DateFormat('dd/MM/yyyy').format(group.date!)}' : ''}',
                  ),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => _open(group),
                ),
            ],
          ),
        ),
    ];
  }
}
