import 'package:flutter/material.dart';

import 'chrome_card.dart';

// Las kcal con punto de millar, como se escriben en español: 1450 -> 1.450
String formatKcal(int kcal) {
  final digits = kcal.toString();
  final buffer = StringBuffer();
  for (var i = 0; i < digits.length; i++) {
    if (i > 0 && (digits.length - i) % 3 == 0) buffer.write('.');
    buffer.write(digits[i]);
  }
  return buffer.toString();
}

// El acceso a Amigos dentro del Perfil (con número de amigos y solicitudes pendientes).
// Comidas tiene su propia pestaña en la barra inferior, así que aquí no se duplica.
class ProfileShortcuts extends StatelessWidget {
  final int? friends;
  final int? requests;
  final VoidCallback onFriends;
  // Acceso a los entrenamientos en grupo (opcional: si no se pasa, solo sale Amigos)
  final VoidCallback? onGroups;

  const ProfileShortcuts({super.key, this.friends, this.requests, required this.onFriends, this.onGroups});

  String get _friendsText {
    if (friends == null) return 'Tus amigos';
    final text = friends == 1 ? '1 amigo' : '$friends amigos';
    final pending = requests ?? 0;
    if (pending == 0) return text;
    return '$text · ${pending == 1 ? '1 solicitud' : '$pending solicitudes'}';
  }

  @override
  Widget build(BuildContext context) {
    final pending = requests ?? 0;

    final friendsCard = _Shortcut(
      icon: Icons.group_outlined,
      title: 'Amigos',
      subtitle: _friendsText,
      corner: pending > 0 ? _Badge(pending) : const Icon(Icons.chevron_right),
      onTap: onFriends,
    );

    if (onGroups == null) return friendsCard;

    // Amigos y Grupos, uno al lado del otro
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(child: friendsCard),
        const SizedBox(width: 12),
        Expanded(
          child: _Shortcut(
            icon: Icons.groups_outlined,
            title: 'Grupos',
            subtitle: 'Entrenar en grupo',
            corner: const Icon(Icons.chevron_right),
            onTap: onGroups!,
          ),
        ),
      ],
    );
  }
}

// Una tarjeta de acceso: icono sobre fondo amarillo suave, título, dato y algo en la esquina
class _Shortcut extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final Widget? corner;
  final VoidCallback onTap;

  const _Shortcut({required this.icon, required this.title, required this.subtitle, required this.onTap, this.corner});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return ChromeCard(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(color: scheme.primaryContainer, borderRadius: BorderRadius.circular(10)),
                    child: Icon(icon, size: 20, color: scheme.onPrimaryContainer),
                  ),
                  if (corner != null) corner!,
                ],
              ),
              const SizedBox(height: 12),
              Text(title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
              const SizedBox(height: 4),
              Text(subtitle, style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant)),
            ],
          ),
        ),
      ),
    );
  }
}

// El círculo amarillo con las solicitudes pendientes
class _Badge extends StatelessWidget {
  final int count;

  const _Badge(this.count);

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Container(
      constraints: const BoxConstraints(minWidth: 22, minHeight: 22),
      alignment: Alignment.center,
      padding: const EdgeInsets.symmetric(horizontal: 6),
      decoration: BoxDecoration(color: scheme.primary, borderRadius: BorderRadius.circular(11)),
      child: Text('$count', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: scheme.onPrimary)),
    );
  }
}
