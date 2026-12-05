import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/training_draft.dart';

// Guarda en el móvil (SharedPreferences) el entrenamiento a medias. Solo hay uno: el último.
class TrainingDraftStore {
  static const _key = 'trainingDraft';

  static Future<void> save(TrainingDraft draft) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key, jsonEncode(draft.toJson()));
  }

  // El borrador de este usuario. Si no hay, está roto o es de otra persona que usó el móvil, devuelve null
  static Future<TrainingDraft?> load(String userId) async {
    final prefs = await SharedPreferences.getInstance();
    final text = prefs.getString(_key);
    if (text == null) return null;

    try {
      final draft = TrainingDraft.fromJson(jsonDecode(text));
      return draft != null && draft.userId == userId ? draft : null;
    } on FormatException {
      return null;
    }
  }

  static Future<void> clear() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_key);
  }
}
