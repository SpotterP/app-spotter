import 'package:flutter/material.dart';

import '../../models/friend.dart';
import '../../models/group.dart';
import '../../theme/app_palette.dart';
import '../access_field.dart';
import '../friend_tile.dart';
import '../kit/kit.dart';
import 'group_dates.dart';

// Apartado "Grupo": cuándo se queda, qué se entrena y quién viene
class GroupInfo extends StatelessWidget {
  const GroupInfo({
    super.key,
    required this.group,
    required this.isOwner,
    required this.error,
    required this.onRefresh,
    required this.onInvite,
    required this.onRemove,
  });

  final Group group;
  final bool isOwner;
  final String? error;
  final Future<void> Function() onRefresh;
  final VoidCallback onInvite;
  final ValueChanged<Friend> onRemove;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final workout = group.workout;
    final people = group.members.length + group.invited.length;
    final date = group.date;

    return RefreshIndicator(
      onRefresh: onRefresh,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.fromLTRB(16, 4, 16, 24 + MediaQuery.paddingOf(context).bottom),
        children: [
          if (error != null) ...[FormMessage(error!), const SizedBox(height: 12)],
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 8, 4, 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(date == null ? 'Sin día puesto' : capitalized(longDay(date)), style: displayStyle(context, size: 28, height: 1.15)),
                const SizedBox(height: 4),
                Text('Lo creó ${group.owner.name}', style: TextStyle(color: p.inkMuted)),
              ],
            ),
          ),
          if (workout != null) ...[
            SectionTitle('Rutina del grupo', detail: workout.name),
            MetalSurface(
              metal: Metal.plain,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Column(
                children: [
                  for (final exercise in workout.exercises)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Row(
                        children: [
                          Expanded(child: Text(exercise.name)),
                          const SizedBox(width: 12),
                          Text('${exercise.sets} × ${exercise.reps}', style: displayStyle(context, size: 20)),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ],
          const SectionTitle('Personas'),
          for (var i = 0; i < group.members.length; i++) _member(group.members[i], i == people - 1),
          for (var i = 0; i < group.invited.length; i++)
            KitRow(
              leading: FriendAvatar(name: group.invited[i].name),
              title: group.invited[i].name,
              subtitle: 'Invitación pendiente',
              last: group.members.length + i == people - 1,
            ),
          if (isOwner) ...[
            const SizedBox(height: 16),
            MetalButton(label: 'Invitar', icon: Icons.person_add_alt_outlined, onPressed: onInvite),
          ],
        ],
      ),
    );
  }

  Widget _member(Friend member, bool last) {
    return KitRow(
      leading: FriendAvatar(name: member.name),
      title: member.name,
      subtitle: member.username == null ? null : '@${member.username}',
      last: last,
      trailing: isOwner && member.id != group.owner.id
          ? IconButton(
              key: ValueKey('remove-member-${member.id}'),
              onPressed: () => onRemove(member),
              icon: const Icon(Icons.person_remove_outlined),
              tooltip: 'Quitar',
            )
          : null,
    );
  }
}
