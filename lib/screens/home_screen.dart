import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/auth_provider.dart';
import '../services/pet_service.dart';
import '../services/usage_tracker.dart';
import '../utils/streak_pet.dart';
import '../widgets/chrome_scaffold.dart';
import '../widgets/home/history_request.dart';
import '../widgets/home/metal_nav_bar.dart';
import '../widgets/training_bar.dart';
import 'meals_screen.dart';
import 'plan_screen.dart';
import 'profile_screen.dart';
import 'progress_screen.dart';
import 'training_screen.dart';

// Pantalla principal cuando hay sesión. Tiene una barra de abajo con las 5 secciones de la app:
// Entrenar (lo que toca hoy), Plan (la semana y las rutinas), Progreso, Comidas y Perfil.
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
  // La mascota ya se ha sincronizado con la cuenta en esta sesión
  bool _petSynced = false;

  @override
  void initState() {
    super.initState();
    UsageTracker.instance.screen(_tabNames[_index]);
    _syncPetOnce();
  }

  // Al entrar, la mascota elegida se sincroniza con la cuenta (app-spotter#364): en otro
  // dispositivo se carga la de la cuenta y, si la cuenta aún no tiene mascota, se sube la
  // elegida en este dispositivo. Sin conexión o sin usuario no pasa nada: se usa la local.
  void _syncPetOnce() {
    if (_petSynced) return;
    final auth = context.read<AuthProvider>();
    if (auth.user?.id == null) return;
    _petSynced = true;
    unawaited(PetService.syncPetSpecies(auth).catchError((_) => PetSpecies.osi));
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
      visible: _index == 0,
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
      // "Ver semanas anteriores": a Progreso, pidiendo su Historial
      onOpenHistory: () {
        _openTab(2);
        historyRequests.value++;
      },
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
    const barDuration = Duration(milliseconds: 260);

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
          // Con "reducir movimiento" no hay nada que animar (y AnimatedSize no admite duración cero)
          if (disableAnimations)
            TrainingBar(key: const ValueKey<bool>(true), hidden: _index == 0)
          else
            AnimatedSize(
              duration: barDuration,
              curve: Curves.easeOutCubic,
              child: AnimatedSwitcher(
                duration: barDuration,
                switchInCurve: Curves.easeOutCubic,
                switchOutCurve: Curves.easeOutCubic,
                transitionBuilder: (child, animation) => FadeTransition(opacity: animation, child: child),
                child: TrainingBar(key: const ValueKey<bool>(true), hidden: _index == 0),
              ),
            ),
          // La barra de abajo: la píldora flotante de acero
          MetalNavBar(
            key: const ValueKey<String>('nav-bar'),
            index: _index,
            onDestinationSelected: _openTab,
          ),
        ],
      ),
    );
  }
}
