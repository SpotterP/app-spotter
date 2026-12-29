import 'package:flutter/material.dart';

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
  // Las veces que se ha vuelto a Entrenar, para que pida otra vez las rutinas (pueden haber cambiado en el Calendario)
  int _trainingVisits = 0;
  // Lo mismo con el Perfil: puede haber un entrenamiento nuevo que enseñar
  int _profileVisits = 0;
  // Y con Plan: las rutinas pueden haber cambiado en Entrenar
  int _planVisits = 0;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      // IndexedStack mantiene las pestañas vivas y solo enseña la elegida
      body: IndexedStack(
        index: _index,
        children: [
          TrainingScreen(
            reload: _trainingVisits,
            // "Ver plan" de Entrenar: lo mismo que tocar Plan en la barra de abajo
            onOpenPlan: () => setState(() {
              if (_index != 1) _planVisits++;
              _index = 1;
            }),
          ),
          PlanScreen(reload: _planVisits),
          const ProgressScreen(),
          const MealsScreen(),
          ProfileScreen(reload: _profileVisits),
        ],
      ),
      // Encima de las pestañas va el entreno minimizado, si lo hay
      bottomNavigationBar: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const TrainingBar(),
          NavigationBar(
            selectedIndex: _index,
            onDestinationSelected: (i) => setState(() {
              if (i == 0 && _index != 0) _trainingVisits++;
              if (i == 1 && _index != 1) _planVisits++;
              if (i == 4 && _index != 4) _profileVisits++;
              _index = i;
            }),
            destinations: const [
              NavigationDestination(icon: Icon(Icons.fitness_center_outlined), selectedIcon: Icon(Icons.fitness_center), label: 'Entrenar', tooltip: 'Entrenar: lo que toca hoy'),
              NavigationDestination(icon: Icon(Icons.calendar_month_outlined), selectedIcon: Icon(Icons.calendar_month), label: 'Plan', tooltip: 'Plan: rutinas y calendario'),
              NavigationDestination(icon: Icon(Icons.bar_chart_outlined), selectedIcon: Icon(Icons.bar_chart), label: 'Progreso', tooltip: 'Progreso: tu evolución y logros'),
              NavigationDestination(icon: Icon(Icons.restaurant_outlined), selectedIcon: Icon(Icons.restaurant), label: 'Comidas', tooltip: 'Comidas: calorías y macros del día'),
              NavigationDestination(icon: Icon(Icons.person_outline), selectedIcon: Icon(Icons.person), label: 'Perfil', tooltip: 'Perfil: tu cuenta y ajustes'),
            ],
          ),
        ],
      ),
    );
  }
}
