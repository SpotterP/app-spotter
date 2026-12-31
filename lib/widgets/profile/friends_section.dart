import 'package:flutter/material.dart';

import '../../models/friend.dart';
import '../../theme/app_palette.dart';
import '../friend_request_tile.dart';
import '../friend_tile.dart';
import '../kit/kit.dart';

// «Amigos» en el Perfil: la primera solicitud, hasta tres amigos y el acceso a los grupos
class FriendsSection extends StatelessWidget {
  const FriendsSection({
    super.key,
    required this.data,
    required this.failed,
    required this.answering,
    required this.onAdd,
    required this.onAccept,
    required this.onReject,
    required this.onOpen,
    required this.onSeeAll,
    required this.onGroups,
    required this.onRetry,
  });

  // Null mientras carga o si ha fallado
  final FriendsData? data;
  final bool failed;
  // true mientras se contesta una solicitud
  final bool answering;
  final VoidCallback onAdd;
  final ValueChanged<FriendRequest> onAccept;
  final ValueChanged<FriendRequest> onReject;
  final ValueChanged<Friend> onOpen;
  final VoidCallback onSeeAll;
  final VoidCallback onGroups;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final data = this.data;
    final requests = data?.requests ?? const [];
    final friends = data?.friends ?? const [];
    final muted = TextStyle(color: context.palette.inkMuted);
    // La lista completa también es donde están las solicitudes enviadas
    final more = friends.length > 3 || (data?.sent.isNotEmpty ?? false);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionTitle('Amigos', action: 'Añadir', onAction: onAdd),
        if (data == null) ...[
          KitRow(title: failed ? 'No se han podido cargar tus amigos' : 'Cargando…', last: failed),
          if (failed) MetalButton(label: 'Reintentar', height: 44, onPressed: onRetry),
        ] else ...[
          if (requests.isNotEmpty) ...[
            FriendRequestTile(
              request: requests.first,
              onAccept: answering ? null : () => onAccept(requests.first),
              onReject: answering ? null : () => onReject(requests.first),
            ),
            const SizedBox(height: 6),
          ],
          if (requests.length > 1)
            MetalButton(label: 'Ver las ${requests.length} solicitudes', kind: MetalButtonKind.text, onPressed: onSeeAll),
          for (final friend in friends.take(3))
            KitRow(
              leading: FriendAvatar(name: friend.name),
              title: friend.name,
              subtitle: friend.username == null ? null : '@${friend.username}',
              trailing: const Icon(Icons.chevron_right),
              onTap: () => onOpen(friend),
            ),
          if (friends.isEmpty && requests.isEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 0, 4, 10),
              child: Text('Añade a alguien para comparar entrenos y copiaros rutinas.', style: muted),
            ),
          if (more) MetalButton(label: 'Ver todos', kind: MetalButtonKind.text, onPressed: onSeeAll),
        ],
        KitRow(
          // Del tamaño del círculo de los amigos, para que los nombres queden en línea
          leading: const SizedBox.square(dimension: 40, child: Icon(Icons.groups_outlined)),
          title: 'Grupos',
          subtitle: 'Entrena en grupo',
          trailing: const Icon(Icons.chevron_right),
          onTap: onGroups,
          last: true,
        ),
      ],
    );
  }
}
