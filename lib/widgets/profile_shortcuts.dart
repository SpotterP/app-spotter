import 'package:flutter/material.dart';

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

// Los dos accesos del Perfil: Comidas (con las kcal de hoy) y Amigos (con amigos y solicitudes).
// Un dato null (cargando o sin conexión) no se enseña, pero el acceso sigue funcionando
class ProfileShortcuts extends StatelessWidget {
  // Lo que se ha comido hoy y el objetivo de calorías al día
  final int? kcalToday;
  final int? kcalGoal;
  final int? friends;
  final int? requests;
  final VoidCallback onMeals;
  final VoidCallback onFriends;

  const ProfileShortcuts({super.key, this.kcalToday, this.kcalGoal, this.friends, this.requests, required this.onMeals, required this.onFriends});

  String get _mealsText {
    if (kcalToday == null) return 'Lo que comes hoy';
    final eaten = formatKcal(kcalToday!);
    return kcalGoal == null ? '$eaten kcal hoy' : '$eaten de ${formatKcal(kcalGoal!)} kcal hoy';
  }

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

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: _Shortcut(icon: Icons.restaurant_outlined, title: 'Comidas', subtitle: _mealsText, corner: const Icon(Icons.chevron_right), onTap: onMeals),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: _Shortcut(icon: Icons.group_outlined, title: 'Amigos', subtitle: _friendsText, corner: pending > 0 ? _Badge(pending) : null, onTap: onFriends),
          ),
        ],
      ),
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

    return Card(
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
