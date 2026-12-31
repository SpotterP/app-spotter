import 'package:shared_preferences/shared_preferences.dart';

// Lo que se recuerda de cada ejercicio para montar el peso: con qué barra y, mientras dura el entreno,
// los discos que se han puesto a mano
class LoadMemory {
  final Map<String, double> _bars = {};
  final Map<String, List<double>> plates = {};

  static const _barKey = 'load_bar_';

  double bar(String exerciseId) => _bars[exerciseId] ?? 20;

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    for (final key in prefs.getKeys()) {
      if (key.startsWith(_barKey)) _bars[key.substring(_barKey.length)] = prefs.getDouble(key) ?? 20;
    }
  }

  Future<void> setBar(String exerciseId, double bar) async {
    _bars[exerciseId] = bar;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble('$_barKey$exerciseId', bar);
  }
}
