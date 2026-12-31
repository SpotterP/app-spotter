import 'package:flutter/material.dart';

import '../models/friend.dart';
import '../theme/app_palette.dart';
import 'friend_tile.dart';
import 'kit/kit.dart';

// Una solicitud recibida: quién es y los botones Aceptar y Ahora no
class FriendRequestTile extends StatelessWidget {
  final FriendRequest request;
  // Null mientras se está contestando
  final VoidCallback? onReject;
  final VoidCallback? onAccept;

  const FriendRequestTile({super.key, required this.request, required this.onReject, required this.onAccept});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final user = request.user;

    return MetalSurface(
      metal: Metal.steel,
      padding: const EdgeInsets.all(14),
      child: Column(
        children: [
          Row(
            children: [
              FriendAvatar(name: user.name),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(user.name, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: p.ink)),
                    Text(
                      user.username == null ? 'Quiere añadirte' : '@${user.username} quiere añadirte',
                      style: TextStyle(fontSize: 14, color: p.inkMuted),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(child: MetalButton(label: 'Aceptar', kind: MetalButtonKind.gold, height: 48, onPressed: onAccept)),
              const SizedBox(width: 8),
              Expanded(child: MetalButton(label: 'Ahora no', height: 48, onPressed: onReject)),
            ],
          ),
        ],
      ),
    );
  }
}
