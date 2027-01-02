import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../theme/app_palette.dart';

// Guarda el tema que ha elegido el usuario (claro, oscuro o el del móvil) y el tema visual (Cromo,
// Neón, Pastel u Océano), y avisa a la app cuando cambian. La elección se guarda en el móvil
// (SharedPreferences) para que siga al cerrar la app.
class ThemeProvider extends ChangeNotifier {
  // Por defecto la app sigue el tema del móvil
  ThemeMode mode = ThemeMode.system;

  // Por defecto el aspecto de siempre: Cromo
  VisualTheme visualTheme = VisualTheme.cromo;

  // Lee el tema guardado. Se llama una vez al crear el provider
  Future<void> loadTheme() async {
    final prefs = await SharedPreferences.getInstance();

    // Si hay un tema guardado lo usamos; si no, nos quedamos con el del móvil
    final savedMode = prefs.getString('themeMode');
    mode = ThemeMode.values.firstWhere((m) => m.name == savedMode, orElse: () => ThemeMode.system);

    // El tema visual guardado; si no hay ninguno, Cromo
    final savedVisual = prefs.getString('visualTheme');
    visualTheme = VisualTheme.values.firstWhere((t) => t.name == savedVisual, orElse: () => VisualTheme.cromo);

    notifyListeners();
  }

  // Cambia el modo claro/oscuro/sistema, avisa a la app para que se repinte y lo guarda
  Future<void> setMode(ThemeMode newMode) async {
    mode = newMode;
    notifyListeners();

    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('themeMode', newMode.name);
  }

  // Cambia el tema visual, avisa a la app para que se repinte y lo guarda
  Future<void> setVisual(VisualTheme newTheme) async {
    visualTheme = newTheme;
    notifyListeners();

    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('visualTheme', newTheme.name);
  }
}
