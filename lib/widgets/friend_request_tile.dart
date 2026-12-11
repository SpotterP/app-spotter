import 'package:flutter/material.dart';

import '../models/friend.dart';
import 'friend_tile.dart';

// Una solicitud recibida, dentro del cuadro destacado: quién es y los botones Rechazar y Aceptar
class FriendRequestTile extends StatelessWidget {
  final FriendRequest request;
  final VoidCallback onReject;
  final VoidCallback onAccept;

  const FriendRequestTile({super.key, required this.request, required this.onReject, required this.onAccept});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final user = request.user;

    return Column(
      children: [
        Row(
          children: [
            FriendAvatar(name: user.name),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(user.name, style: textTheme.titleSmall),
                  if (user.username != null)
                    Text('@${user.username}', style: textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant)),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: OutlinedButton(
                onPressed: onReject,
                style: OutlinedButton.styleFrom(shape: const StadiumBorder(), foregroundColor: scheme.onSurface),
                child: const Text('Rechazar'),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: FilledButton(
                onPressed: onAccept,
                style: FilledButton.styleFrom(shape: const StadiumBorder()),
                child: const Text('Aceptar'),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
