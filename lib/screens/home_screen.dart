import 'package:flutter/material.dart';

import '../services/usage_tracker.dart';
import '../theme/app_colors.dart';
import '../widgets/chrome_scaffold.dart';
import '../widgets/training_bar.dart';
import 'meals_screen.dart';
import 'plan_screen.dart';
import 'profile_screen.dart';
import 'progress_screen.dart';
import 'training_screen.dart';

// Pantalla principal cuando hay sesión. Tiene una barra de abajo con las 5 secciones de la app:
// Entrenar (lo que toca hoy), Plan (la semana con las rutinas, y el calendario), Progreso, Comidas y Perfil.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  // Pestaña que se está viendo (0 = Entrenar, 1 = Plan, 2 = Progreso, 3 = Comidas, 4 = Perfil)
  int _index = 0;
  // El nombre con el que se apunta cada pestaña en las estadísticas de uso
  static const _tabNames = ['Entrenar', 'Plan', 'Progreso', 'Comidas', 'Perfil'];
  // Contadores de recarga de cada pestaña. Solo suben cuando otra pestaña ha cambiado
  // datos de verdad (rutinas, entrenos terminados, comidas), nunca al tocar la barra:
  // cambiar de pestaña es instantáneo y sin peticiones de más. Al subir, la pestaña
  // afectada se recarga en silencio aunque esté oculta (el IndexedStack la mantiene viva).
  int _trainingReload = 0;
  int _planReload = 0;
  int _profileReload = 0;

  @override
  void initState() {
    super.initState();
    UsageTracker.instance.screen(_tabNames[_index]);
  }

  // Las cinco pestañas están siempre vivas, así que se apuntan aquí, al cambiar, y no en cada pantalla.
  // Tocar la pestaña que ya se está viendo no cuenta
  void _openTab(int index) {
    if (index == _index) return;
    setState(() => _index = index);
    UsageTracker.instance.screen(_tabNames[index]);
  }

  // El contenido de cada pestaña se construye en cada pintado (las cinco pestañas
  // vivas a la vez): el IndexedStack nunca se desmonta, así que su estado sobrevive
  // a cada cambio de pestaña tal cual. Al ser una lista nueva en cada build, los
  // contadores de recarga llegan a las pestañas (didUpdateWidget) en cuanto suben.
  List<Widget> get _tabs => [
    TrainingScreen(
      reload: _trainingReload,
      // "Ver plan" de Entrenar: lo mismo que tocar Plan en la barra de abajo
      onOpenPlan: () => _openTab(1),
      // Si aquí se crean o cambian rutinas, Plan se entera y se refresca en silencio
      onWorkoutsChanged: () => setState(() => _planReload++),
      // Un entreno terminado cambia los días entrenados (Plan) y las cifras (Perfil)
      onSessionCompleted: () => setState(() {
        _planReload++;
        _profileReload++;
      }),
    ),
    PlanScreen(
      reload: _planReload,
      onWorkoutsChanged: () => setState(() => _trainingReload++),
      onSessionCompleted: () => setState(() {
        _trainingReload++;
        _profileReload++;
      }),
    ),
    const ProgressScreen(),
    MealsScreen(
      // Al apuntar o borrar comidas cambian el día de Entrenar y las cifras de Perfil
      onMealsChanged: () => setState(() {
        _trainingReload++;
        _profileReload++;
      }),
    ),
    ProfileScreen(reload: _profileReload),
  ];

  // IndexedStack mantiene las pestañas vivas y solo enseña la elegida.
  Widget _tabsStack() => IndexedStack(
        // Clave estable a propósito: ver _tabTransition
        key: const ValueKey<int>(0),
        index: _index,
        children: _tabs,
      );

  // El AnimatedSwitcher se conserva con una clave ESTABLE: como la clave nunca cambia,
  // no conmuta ni desmonta nada y el IndexedStack sobrevive montado entre cambios de
  // pestaña (cambio instantáneo, estado conservado). La transición con la clave del
  // índice era la causa de la lentitud: desmontaba y remontaba las cinco pestañas en
  // cada toque, con sus cargas y esqueletos de nuevo.
  Widget _tabTransition(BuildContext context) {
    final disableAnimations = MediaQuery.disableAnimationsOf(context);

    return AnimatedSwitcher(
      duration: disableAnimations ? Duration.zero : const Duration(milliseconds: 220),
      reverseDuration: Duration.zero,
      switchInCurve: Curves.easeOutCubic,
      switchOutCurve: Curves.easeOutCubic,
      transitionBuilder: (child, animation) {
        if (disableAnimations) return child;
        final slide = Tween<Offset>(begin: const Offset(0.04, 0), end: Offset.zero).animate(animation);
        return FadeTransition(
          opacity: animation,
          child: SlideTransition(position: slide, child: child),
        );
      },
      child: _tabsStack(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    final barDuration = disableAnimations ? Duration.zero : const Duration(milliseconds: 260);

    // El fondo de Spotter lo pinta ChromeScaffold detrás de todo, y la barra de abajo va
    // flotando encima, como una chapa de acero pulido (la variante Metal)

    return ChromeScaffold(
      // IndexedStack mantiene las pestañas vivas y solo enseña la elegida; la transición
      // de abajo lo envuelve sin desmontarlo nunca.
      body: _tabTransition(context),
      // Encima de las pestañas va el entreno minimizado, si lo hay: entra y sale
      // deslizándose, sin saltos de layout
      bottomNavigationBar: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          AnimatedSize(
            duration: barDuration,
            curve: Curves.easeOutCubic,
            child: AnimatedSwitcher(
              duration: barDuration,
              switchInCurve: Curves.easeOutCubic,
              switchOutCurve: Curves.easeOutCubic,
              transitionBuilder: (child, animation) => FadeTransition(opacity: animation, child: child),
              child: const TrainingBar(key: ValueKey<bool>(true)),
            ),
          ),
          // La barra de abajo: la píldora flotante de la variante Metal
          _MetalNavBar(
            key: const ValueKey<String>('nav-bar'),
            index: _index,
            onDestinationSelected: _openTab,
          ),
        ],
      ),
    );
  }
}

// Los cinco destinos de la barra de abajo, en orden: icono en reposo, icono relleno (el elegido) y
// lo que se anuncia cada uno (el texto del tooltip y de accesibilidad; la barra no lleva etiquetas).
// Cada destino lleva además un id con el que se le pone una clave pública (nav-<id> al hueco y
// nav-bar / nav-bar-pill a la barra): el widget es privado, así que los tests tocan y miden los
// destinos por esas claves y no por la estructura interna
class _NavDestination {
  final String id;
  final IconData icon;
  final IconData selectedIcon;
  final String label;

  const _NavDestination({
    required this.id,
    required this.icon,
    required this.selectedIcon,
    required this.label,
  });
}

// La barra de abajo de la variante Metal (acero pulido): una píldora flotante, separada 12 pt de
// los lados y del borde inferior, con un degradado vertical de gris acero (surfaceContainerHigh
// arriba, surfaceContainerLow abajo), su borde fino y un filo claro de 1 px en el borde de arriba
// que es lo que la hace parecer metal y no un relleno plano. La sombra suave la despega del fondo.
//
// La NavigationBar de Material no sirve aquí: su indicador es un estadio de color liso de ancho
// fijo y no admite degradado, así que la pastilla del elegido se pinta a mano con un Row de huecos
// iguales (Expanded) y un AnimatedContainer detrás del icono.
class _MetalNavBar extends StatelessWidget {
  const _MetalNavBar({super.key, required this.index, required this.onDestinationSelected});

  final int index;
  final ValueChanged<int> onDestinationSelected;

  // Alto de la pastilla del elegido, dentro del margen 42-46 que pide el diseño
  static const _pillHeight = 44.0;
  // Lo que se le quita al ancho del hueco para la pastilla: 4 pt en total (2 por lado)
  static const _pillInset = 2.0;

  static const _destinations = [
    _NavDestination(id: 'entrenar', icon: Icons.fitness_center_outlined, selectedIcon: Icons.fitness_center, label: 'Entrenar: lo que toca hoy'),
    _NavDestination(id: 'plan', icon: Icons.calendar_month_outlined, selectedIcon: Icons.calendar_month, label: 'Plan: rutinas y calendario'),
    _NavDestination(id: 'progreso', icon: Icons.bar_chart_outlined, selectedIcon: Icons.bar_chart, label: 'Progreso: tu evolución y logros'),
    _NavDestination(id: 'comidas', icon: Icons.restaurant_outlined, selectedIcon: Icons.restaurant, label: 'Comidas: calorías y macros del día'),
    _NavDestination(id: 'perfil', icon: Icons.person_outline, selectedIcon: Icons.person, label: 'Perfil: tu cuenta y ajustes'),
  ];

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    final duration = disableAnimations ? Duration.zero : const Duration(milliseconds: 220);

    // SafeArea con 12 pt de mínimo: en los iPhone con indicador de inicio la píldora sube por encima
    // de él (34 pt) en vez de quedarle encima, y en el resto se queda a los 12 pt del diseño
    return SafeArea(
      top: false,
      left: false,
      right: false,
      minimum: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        child: Stack(
          children: [
            DecoratedBox(
              key: const ValueKey<String>('nav-bar-pill'),
              decoration: BoxDecoration(
                // El acero: gris un paso más alto arriba y más bajo abajo, el degradado vertical que
                // lee como metal pulido. Nada de amarillo en el fondo
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [scheme.surfaceContainerHigh, scheme.surfaceContainerLow],
                ),
                borderRadius: BorderRadius.circular(999),
                border: Border.all(color: scheme.outlineVariant),
                // La sombra suave de las chapas, para que la píldora flote sobre el contenido
                boxShadow: [
                  BoxShadow(
                    color: dark ? AppColors.chromeShadow : AppColors.chromeLightShadow,
                    blurRadius: dark ? 18 : 14,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
              child: Padding(
                padding: const EdgeInsets.all(6),
                child: Row(
                  children: [
                    for (var i = 0; i < _destinations.length; i++)
                      Expanded(
                        child: _NavSlot(
                          destination: _destinations[i],
                          selected: i == index,
                          duration: duration,
                          onTap: () => onDestinationSelected(i),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            // El filo de luz del borde superior: 1 px claro al 16 %, el brillo que remata el metal.
            // Va dentro del Stack (y no como lado del borde) porque un borde de colores distintos no
            // admite esquinas redondeadas; los 18 pt de los extremos lo dejan dentro de la curva
            Positioned(
              top: 0,
              left: 18,
              right: 18,
              child: IgnorePointer(
                child: Container(
                  height: 1,
                  decoration: BoxDecoration(
                    color: scheme.onSurface.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(999),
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

// Un hueco de la píldora: el icono del destino y, cuando es el elegido, la pastilla de metal más
// claro detrás (brillo blanco arriba, casi transparente abajo) con el icono en blanco
class _NavSlot extends StatelessWidget {
  const _NavSlot({
    required this.destination,
    required this.selected,
    required this.duration,
    required this.onTap,
  });

  final _NavDestination destination;
  final bool selected;
  final Duration duration;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    // En oscuro la pastilla es metal CLARO (blanco al 22 % arriba y al 8 % abajo, como el mockup).
    // En claro la chapa de la barra ya es casi blanca, así que el metal tiene que subir en oscuro:
    // con blanco la pastilla no se vería y el icono blanco desaparecería. La misma fórmula, con la
    // tinta del tema como base, deja el elegido tan claro de leer como en oscuro
    final dark = Theme.of(context).brightness == Brightness.dark;
    final pillMetal = dark ? Colors.white : scheme.onSurface;
    final pillInk = dark ? Colors.white : scheme.onSurface;

    return Semantics(
      key: ValueKey<String>('nav-${destination.id}'),
      button: true,
      selected: selected,
      label: destination.label,
      excludeSemantics: true,
      child: Tooltip(
        message: destination.label,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: MouseRegion(
            cursor: SystemMouseCursors.click,
            child: AnimatedContainer(
              duration: duration,
              curve: Curves.easeOutCubic,
              height: _MetalNavBar._pillHeight,
              margin: const EdgeInsets.symmetric(horizontal: _MetalNavBar._pillInset),
              decoration: BoxDecoration(
                // La pastilla del elegido: metal más claro que el fondo (blanco al 22 % arriba y al
                // 8 % abajo) con un borde al 18 %. El resto de huecos, sin fondo
                gradient: selected
                    ? LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          pillMetal.withValues(alpha: 0.22),
                          pillMetal.withValues(alpha: 0.08),
                        ],
                      )
                    : null,
                borderRadius: BorderRadius.circular(999),
                border: selected ? Border.all(color: pillMetal.withValues(alpha: 0.18)) : null,
              ),
              child: Icon(
                selected ? destination.selectedIcon : destination.icon,
                // El elegido va en claro sobre la pastilla; los demás, en el gris del tema
                color: selected ? pillInk : scheme.onSurfaceVariant,
                size: 24,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
