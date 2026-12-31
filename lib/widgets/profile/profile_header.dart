import 'package:flutter/material.dart';

import '../../models/user.dart';
import '../../theme/app_palette.dart';
import '../../utils/initials.dart';
import '../kit/kit.dart';
import '../kit/pressable.dart';

// La cabecera del Perfil: el @usuario, el nombre en letra de título y la foto, que se puede cambiar
class ProfileHeader extends StatelessWidget {
  const ProfileHeader({super.key, required this.user, required this.onPhoto});

  final User user;
  // Null mientras se sube o se quita la foto
  final VoidCallback? onPhoto;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final initials = Center(
      child: Text(initialsOf(user.name), style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: onMetal(context, Metal.steel))),
    );

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (user.username != null) Text('@${user.username}', style: TextStyle(fontSize: 15, color: p.inkMuted)),
                Semantics(header: true, child: Text(user.name, style: displayStyle(context, size: 32))),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Tooltip(
            message: 'Cambiar foto',
            excludeFromSemantics: true,
            child: Pressable(
              onTap: onPhoto,
              semanticLabel: 'Cambiar foto',
              borderRadius: BorderRadius.circular(48),
              child: DecoratedBox(
                decoration: metalDecoration(context, Metal.steel, borderRadius: BorderRadius.circular(48)),
                child: SizedBox.square(
                  dimension: 48,
                  child: user.avatarUrl == null
                      ? initials
                      : ClipOval(
                          child: Image.network(user.avatarUrl!, width: 48, height: 48, fit: BoxFit.cover, errorBuilder: (_, __, ___) => initials),
                        ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
