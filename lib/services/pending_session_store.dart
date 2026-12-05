import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/pending_session.dart';

// Guarda en el móvil (SharedPreferences) los entrenamientos terminados que aún no están en el servidor.
class PendingSessionStore {
  static const _key = 'pendingSessions';

  // Todos los guardados, de cualquier usuario. Lo roto se salta
  static Future<List<PendingSession>> _all() async {
    final prefs = await SharedPreferences.getInstance();
    final text = prefs.getString(_key);
    if (text == null) return [];

    try {
      final list = jsonDecode(text);
      if (list is! List) return [];
      return [for (final item in list) if (PendingSession.fromJson(item) != null) PendingSession.fromJson(item)!];
    } on FormatException {
      return [];
    }
  }

  static Future<void> _saveAll(List<PendingSession> all) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key, jsonEncode([for (final p in all) p.toJson()]));
  }

  // Los pendientes de este usuario, del más antiguo al más reciente
  static Future<List<PendingSession>> list(String userId) async {
    final mine = (await _all()).where((p) => p.userId == userId).toList();
    mine.sort((a, b) => a.startedAt.compareTo(b.startedAt));
    return mine;
  }

  // Añade uno. Si ya había uno que empezó en el mismo momento, lo sustituye
  static Future<void> add(PendingSession session) async {
    final all = await _all();
    all.removeWhere((p) => p.userId == session.userId && p.id == session.id);
    all.add(session);
    await _saveAll(all);
  }

  static Future<void> remove(PendingSession session) async {
    final all = await _all();
    all.removeWhere((p) => p.userId == session.userId && p.id == session.id);
    await _saveAll(all);
  }

  // Apunta que el servidor lo rechazó y por qué
  static Future<void> markError(PendingSession session, String message) async {
    session.error = message;
    await add(session);
  }
}
