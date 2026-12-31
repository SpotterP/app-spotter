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

    // El fondo de Spotter lo pinta ChromeScaffold detrás de todo, y la píldora de abajo va
    // pintada como una chapa más, con la pestaña elegida en el amarillo del diseño
    final dark = Theme.of(context).brightness == Brightness.dark;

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
          // Barra de navegación compacta (62 pt de contenido): la barra Material por
          // defecto mide 80 y además sumaba el SafeArea inferior (34 pt en los iPhone
          // con indicador de inicio), dejando una banda gris vacía de más de 110 pt.
          // El padding inferior de abajo deja solo 12 pt de holgura sobre el indicador
          // de inicio (clamp 0..24), y el ColoredBox pinta el fondo de la barra hasta
          // el borde inferior de la pantalla para que no quede ninguna franja negra.
          // removeTop y removeBottom neutralizan el SafeArea interno de la
          // NavigationBar, que sino también consume el inset superior (59 pt) y
          // vuelve a hinchar la barra.
          DecoratedBox(
            // La barra es la superficie elevada del tema, con su borde fino arriba: la píldora Tinte
            decoration: BoxDecoration(
              color: dark ? AppColors.darkSurfaceRaised : AppColors.lightSurface,
              border: Border(top: BorderSide(color: dark ? AppColors.chromeEdge : AppColors.chromeLightEdge)),
            ),
            child: Padding(
              padding: EdgeInsets.only(bottom: (MediaQuery.paddingOf(context).bottom - 12).clamp(0.0, 24.0)),
              child: MediaQuery.removePadding(
                context: context,
                removeTop: true,
                removeBottom: true,
                child: NavigationBarTheme(
                  // La pestaña elegida se marca con la pastilla AMARILLA y el icono oscuro; las
                  // demás, en el gris del tema
                  data: NavigationBarThemeData(
                    backgroundColor: Colors.transparent,
                    surfaceTintColor: Colors.transparent,
                    elevation: 0,
                    indicatorColor: AppColors.spot,
                    indicatorShape: const StadiumBorder(),
                    iconTheme: WidgetStateProperty.resolveWith(
                      (states) => IconThemeData(
                        color: states.contains(WidgetState.selected) ? AppColors.onSpotMetal : Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                    labelTextStyle: WidgetStateProperty.resolveWith(
                      (states) => TextStyle(
                        fontFamily: 'Hanken Grotesk',
                        fontSize: 11,
                        fontWeight: states.contains(WidgetState.selected) ? FontWeight.w800 : FontWeight.w600,
                        color: states.contains(WidgetState.selected) ? Theme.of(context).colorScheme.onSurface : Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                  child: NavigationBar(
                  height: 62,
                  selectedIndex: _index,
                  onDestinationSelected: _openTab,
                  destinations: const [
                    NavigationDestination(icon: Icon(Icons.fitness_center_outlined), selectedIcon: Icon(Icons.fitness_center), label: 'Entrenar', tooltip: 'Entrenar: lo que toca hoy'),
                    NavigationDestination(icon: Icon(Icons.calendar_month_outlined), selectedIcon: Icon(Icons.calendar_month), label: 'Plan', tooltip: 'Plan: rutinas y calendario'),
                    NavigationDestination(icon: Icon(Icons.bar_chart_outlined), selectedIcon: Icon(Icons.bar_chart), label: 'Progreso', tooltip: 'Progreso: tu evolución y logros'),
                    NavigationDestination(icon: Icon(Icons.restaurant_outlined), selectedIcon: Icon(Icons.restaurant), label: 'Comidas', tooltip: 'Comidas: calorías y macros del día'),
                    NavigationDestination(icon: Icon(Icons.person_outline), selectedIcon: Icon(Icons.person), label: 'Perfil', tooltip: 'Perfil: tu cuenta y ajustes'),
                  ],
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
