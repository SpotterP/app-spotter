import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../services/usage_tracker.dart';

// Guarda si el usuario quiere compartir sus datos de uso y avisa a la app cuando cambia.
// La elección se guarda en el móvil (SharedPreferences), igual que el tema.
class UsageProvider extends ChangeNotifier {
  // true mientras no se ha leído lo guardado: hasta entonces no se pregunta nada
  bool loading = true;
  // null = todavía no ha contestado
  bool? _choice;

  bool get answered => _choice != null;
  // Sin respuesta es como un no: solo se comparte si ha dicho que sí
  bool get canShare => _choice ?? false;

  // Lee la elección guardada. Se llama una vez al crear el provider
  Future<void> loadChoice() async {
    final prefs = await SharedPreferences.getInstance();
    // Si ha elegido mientras se leía, vale lo que acaba de elegir
    _choice ??= prefs.getBool('shareUsage');
    loading = false;
    notifyListeners();
    UsageTracker.instance.setSharing(canShare);
  }

  // Cambia la elección, avisa a la app y la guarda
  Future<void> setShare(bool share) async {
    _choice = share;
    notifyListeners();
    // Antes de guardar: si dice que no, se deja de mandar desde este momento
    UsageTracker.instance.setSharing(share);

    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('shareUsage', share);
  }
}
