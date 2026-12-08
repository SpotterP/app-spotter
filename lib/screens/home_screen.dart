import 'package:flutter/material.dart';

import '../widgets/training_bar.dart';
import 'calendar_screen.dart';
import 'profile_screen.dart';
import 'progress_screen.dart';
import 'training_screen.dart';

// Pantalla principal cuando hay sesión. Tiene una barra de abajo con las 4 secciones de la app:
// Entrenar (con las rutinas), Calendario, Progreso y Perfil.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  // Pestaña que se está viendo (0 = Entrenar, 1 = Calendario, 2 = Progreso, 3 = Perfil)
  int _index = 0;
  // Las veces que se ha vuelto a Entrenar, para que pida otra vez las rutinas (pueden haber cambiado en el Calendario)
  int _trainingVisits = 0;
  // Lo mismo con el Perfil: puede haber un entrenamiento nuevo que enseñar
  int _profileVisits = 0;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      // IndexedStack mantiene las pestañas vivas y solo enseña la elegida
      body: IndexedStack(
        index: _index,
        children: [
          TrainingScreen(reload: _trainingVisits),
          const CalendarScreen(),
          const ProgressScreen(),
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
              if (i == 3 && _index != 3) _profileVisits++;
              _index = i;
            }),
            destinations: const [
              NavigationDestination(icon: Icon(Icons.play_circle_outline), selectedIcon: Icon(Icons.play_circle), label: 'Entrenar'),
              NavigationDestination(icon: Icon(Icons.calendar_month_outlined), selectedIcon: Icon(Icons.calendar_month), label: 'Calendario'),
              NavigationDestination(icon: Icon(Icons.show_chart), selectedIcon: Icon(Icons.show_chart), label: 'Progreso'),
              NavigationDestination(icon: Icon(Icons.person_outline), selectedIcon: Icon(Icons.person), label: 'Perfil'),
            ],
          ),
        ],
      ),
    );
  }
}
