import 'package:flutter/material.dart';

import '../models/friend.dart';
import '../utils/initials.dart';
import 'kit/kit.dart';
import 'tactile_press.dart';

// El círculo de acero con las iniciales
class FriendAvatar extends StatelessWidget {
  final String name;

  const FriendAvatar({super.key, required this.name});

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: DecoratedBox(
        decoration: metalDecoration(context, Metal.steel, borderRadius: BorderRadius.circular(40)),
        child: SizedBox.square(
          dimension: 40,
          child: Center(
            child: Text(initialsOf(name),
                style: TextStyle(color: onMetal(context, Metal.steel), fontWeight: FontWeight.w700, fontSize: 14)),
          ),
        ),
      ),
    );
  }
}

// Una amiga en «Tus amigos»: al tocar la fila se abre su ficha
class FriendTile extends StatelessWidget {
  final Friend friend;
  final VoidCallback onOpen;

  const FriendTile({super.key, required this.friend, required this.onOpen});

  @override
  Widget build(BuildContext context) {
    final avatar = FriendAvatar(name: friend.name);

    // El avatar vuela hasta la ficha con Hero; sin id no hay tag que compartir
    return TactilePress(
      child: KitRow(
        leading: friend.id.isEmpty ? avatar : Hero(tag: 'friend-avatar-${friend.id}', child: avatar),
        title: friend.name,
        subtitle: friend.username == null ? null : '@${friend.username}',
        trailing: const Icon(Icons.chevron_right),
        onTap: onOpen,
      ),
    );
  }
}
