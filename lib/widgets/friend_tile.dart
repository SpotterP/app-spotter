import 'package:flutter/material.dart';

import '../models/friend.dart';
import '../utils/initials.dart';

// El círculo con las iniciales, sobre el tono suave del amarillo (como en el mockup de Amigos)
class FriendAvatar extends StatelessWidget {
  final String name;

  const FriendAvatar({super.key, required this.name});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return CircleAvatar(
      radius: 20,
      backgroundColor: scheme.secondaryContainer,
      child: Text(initialsOf(name), style: TextStyle(color: scheme.primary, fontWeight: FontWeight.w700, fontSize: 14)),
    );
  }
}

// Una amiga en "Tus amigos": avatar, nombre, usuario, el botón Comparar y el menú con Quitar.
// Al tocar la fila se abre su perfil.
class FriendTile extends StatelessWidget {
  final Friend friend;
  final VoidCallback onOpen;
  final VoidCallback onCompare;
  final VoidCallback onRemove;

  const FriendTile({super.key, required this.friend, required this.onOpen, required this.onCompare, required this.onRemove});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return InkWell(
      onTap: onOpen,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        child: Row(
          children: [
            FriendAvatar(name: friend.name),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(friend.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: textTheme.titleSmall),
                  if (friend.username != null)
                    Text('@${friend.username}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant)),
                ],
              ),
            ),
            const SizedBox(width: 8),
            TextButton(
              onPressed: onCompare,
              style: TextButton.styleFrom(
                backgroundColor: scheme.secondaryContainer,
                foregroundColor: scheme.primary,
                shape: const StadiumBorder(),
                textStyle: const TextStyle(fontWeight: FontWeight.w700),
              ),
              child: const Text('Comparar'),
            ),
            PopupMenuButton<String>(
              tooltip: 'Más opciones',
              onSelected: (_) => onRemove(),
              itemBuilder: (_) => const [PopupMenuItem(value: 'remove', child: Text('Quitar'))],
            ),
          ],
        ),
      ),
    );
  }
}
