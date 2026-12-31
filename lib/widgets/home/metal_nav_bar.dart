import 'package:flutter/material.dart';

import '../../theme/app_palette.dart';

// Un destino de la barra: el id da la clave pública (nav-<id>) que usan los tests
class _NavDestination {
  final String id;
  final IconData icon;
  final IconData selectedIcon;
  final String name;
  final String label;

  const _NavDestination(this.id, this.name, this.icon, this.selectedIcon, this.label);
}

// La barra de abajo: una píldora flotante de acero con el icono y el nombre de cada sección.
// El elegido lleva detrás un pasador que se desliza de un hueco a otro.
class MetalNavBar extends StatelessWidget {
  const MetalNavBar({super.key, required this.index, required this.onDestinationSelected});

  final int index;
  final ValueChanged<int> onDestinationSelected;

  static const _height = 66.0;
  static const _padding = 6.0;

  static const _destinations = [
    _NavDestination('entrenar', 'Entrenar', Icons.fitness_center_outlined, Icons.fitness_center, 'Entrenar: lo que toca hoy'),
    _NavDestination('plan', 'Plan', Icons.calendar_month_outlined, Icons.calendar_month, 'Plan: rutinas y calendario'),
    _NavDestination('progreso', 'Progreso', Icons.bar_chart_outlined, Icons.bar_chart, 'Progreso: tu evolución y logros'),
    _NavDestination('comidas', 'Comidas', Icons.restaurant_outlined, Icons.restaurant, 'Comidas: calorías y macros del día'),
    _NavDestination('perfil', 'Perfil', Icons.person_outline, Icons.person, 'Perfil: tu cuenta y ajustes'),
  ];

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final still = MediaQuery.disableAnimationsOf(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    // En oscuro el pasador es metal claro; en claro la chapa ya es casi blanca y tiene que oscurecer
    final metal = dark ? Colors.white : scheme.onSurface;

    // 12 pt de mínimo por abajo: con indicador de inicio la píldora sube por encima de él
    return SafeArea(
      top: false,
      left: false,
      right: false,
      minimum: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        child: Stack(
          children: [
            Container(
              key: const ValueKey<String>('nav-bar-pill'),
              height: _height,
              padding: const EdgeInsets.all(_padding),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [scheme.surfaceContainerHigh, scheme.surfaceContainerLow],
                ),
                borderRadius: BorderRadius.circular(999),
                boxShadow: context.palette.cardShadows,
              ),
              // El borde va por delante para no quitarle sitio al contenido
              foregroundDecoration: BoxDecoration(
                borderRadius: BorderRadius.circular(999),
                border: Border.all(color: scheme.outlineVariant),
              ),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  AnimatedAlign(
                    duration: still ? Duration.zero : const Duration(milliseconds: 360),
                    curve: const Cubic(0.3, 1.3, 0.45, 1),
                    alignment: Alignment(-1 + 2 * index / (_destinations.length - 1), 0),
                    child: FractionallySizedBox(
                      widthFactor: 1 / _destinations.length,
                      heightFactor: 1,
                      child: DecoratedBox(
                        key: const ValueKey<String>('nav-bar-thumb'),
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [metal.withValues(alpha: 0.2), metal.withValues(alpha: 0.08)],
                          ),
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(color: metal.withValues(alpha: 0.17)),
                        ),
                      ),
                    ),
                  ),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (var i = 0; i < _destinations.length; i++)
                        Expanded(
                          child: _NavSlot(
                            destination: _destinations[i],
                            selected: i == index,
                            onTap: () => onDestinationSelected(i),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
            // El filo de luz del borde de arriba, que se apaga hacia los extremos
            Positioned(
              top: 0,
              left: 32,
              right: 32,
              child: IgnorePointer(
                child: Container(
                  height: 1,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [
                        Colors.white.withValues(alpha: 0),
                        Colors.white.withValues(alpha: 0.4),
                        Colors.white.withValues(alpha: 0.4),
                        Colors.white.withValues(alpha: 0),
                      ],
                      stops: const [0, 0.25, 0.75, 1],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// Un hueco de la píldora: el icono y el nombre
class _NavSlot extends StatelessWidget {
  const _NavSlot({required this.destination, required this.selected, required this.onTap});

  final _NavDestination destination;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = selected ? theme.colorScheme.onSurface : theme.colorScheme.onSurfaceVariant;

    return Semantics(
      key: ValueKey<String>('nav-${destination.id}'),
      button: true,
      selected: selected,
      label: destination.label,
      excludeSemantics: true,
      onTap: onTap,
      child: Tooltip(
        message: destination.label,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: MouseRegion(
            cursor: SystemMouseCursors.click,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(selected ? destination.selectedIcon : destination.icon, color: color, size: 24),
                const SizedBox(height: 2),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 3),
                  // A 320 px o con la letra grande el nombre encoge en vez de cortarse
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      destination.name,
                      maxLines: 1,
                      style: theme.textTheme.labelSmall?.copyWith(
                        fontSize: 11.5,
                        height: 1.2,
                        letterSpacing: 0,
                        color: color,
                        fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
