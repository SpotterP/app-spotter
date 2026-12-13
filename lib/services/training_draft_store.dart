import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/training_draft.dart';
import 'rest_timer.dart';

// Guarda en el móvil (SharedPreferences) el entrenamiento a medias. Solo hay uno: el último.
class TrainingDraftStore {
  static const _key = 'trainingDraft';

  // El entrenamiento a medias que hay ahora. La barra de abajo lo escucha
  static final current = ValueNotifier<TrainingDraft?>(null);

  // El temporizador de descanso mientras el entreno está minimizado, para que siga contando
  static RestTimer? _restTimer;

  static void keepRestTimer(RestTimer timer) => _restTimer = timer;

  // Devuelve el temporizador guardado (si lo hay) y deja de guardarlo
  static RestTimer? takeRestTimer() {
    final timer = _restTimer;
    _restTimer = null;
    return timer;
  }

  static Future<void> save(TrainingDraft draft) async {
    current.value = draft;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key, jsonEncode(draft.toJson()));
  }

  // El borrador de este usuario. Si no hay, está roto o es de otra persona que usó el móvil, devuelve null
  static Future<TrainingDraft?> load(String userId) async {
    final prefs = await SharedPreferences.getInstance();
    final text = prefs.getString(_key);

    TrainingDraft? draft;
    try {
      draft = text == null ? null : TrainingDraft.fromJson(jsonDecode(text));
    } on FormatException {
      draft = null;
    }
    if (draft != null && draft.userId != userId) draft = null;

    // Si es el mismo que ya está en memoria, se usa ese: conserva las filas sin tick
    final memory = current.value;
    if (draft != null && memory != null && memory.userId == userId && memory.startedAt.isAtSameMomentAs(draft.startedAt)) return memory;

    if (draft == null) takeRestTimer()?.dispose();
    current.value = draft;
    return draft;
  }

  static Future<void> clear() async {
    takeRestTimer()?.dispose();
    current.value = null;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_key);
  }
}
