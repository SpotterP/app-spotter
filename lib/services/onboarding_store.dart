import 'package:shared_preferences/shared_preferences.dart';

// Guarda en el móvil, por cuenta, si ya se completó o se omitió el tutorial de bienvenida.
class OnboardingStore {
  static String _key(String userId) => 'onboardingDone.$userId';

  static Future<bool> isDone(String userId) async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_key(userId)) ?? false;
  }

  static Future<void> markDone(String userId) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_key(userId), true);
  }
}
