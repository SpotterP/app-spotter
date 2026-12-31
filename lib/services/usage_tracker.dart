import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:matomo_tracker/matomo_tracker.dart';

import '../config/environment.dart';

// Avisa a Matomo de las pantallas que se abren, de los ejercicios que se buscan y no están y de los
// entrenamientos que se empiezan, terminan o descartan, solo si el usuario ha dado permiso (UsageProvider).
// Se manda el nombre fijo de la pantalla ("Plan", "Amigos"...), nunca nombres de personas o de rutinas.
class UsageTracker {
  // El que usa toda la app. Los tests ponen el suyo
  static UsageTracker instance = UsageTracker();

  final MatomoTracker _matomo;
  final http.Client? _client;

  UsageTracker({MatomoTracker? matomo, http.Client? client})
      : _matomo = matomo ?? MatomoTracker.instance,
        _client = client;

  // null = todavía no se ha leído lo que eligió el usuario
  bool? _sharing;
  Future<void>? _starting;
  // La pantalla que se ha abierto mientras Matomo arrancaba
  String? _waiting;

  // Lo llama UsageProvider al leer la elección y cada vez que cambia
  Future<void> setSharing(bool share) async {
    _sharing = share;
    if (!share) {
      // Lo que estaba en la cola sin mandar tampoco sale
      _waiting = null;
      if (_matomo.initialized) _matomo.dropActions();
      return;
    }

    if (Environment.matomoUrl.isEmpty) return;
    await (_starting ??= _start());

    // Mientras arrancaba ha podido decir que no: entonces _waiting ya está vacío
    final name = _waiting;
    _waiting = null;
    if (name != null) screen(name);
  }

  // Apunta que se ha abierto una pantalla. El paquete las manda cada 10 segundos en segundo plano:
  // si Matomo no responde, la app ni espera ni enseña ningún error
  void screen(String name) {
    if (_sharing == false || Environment.matomoUrl.isEmpty) return;

    if (_sharing == null || !_matomo.initialized) {
      _waiting = name;
      return;
    }
    _matomo.trackPageViewWithName(actionName: name, path: name);
  }

  // Apunta un ejercicio que se ha buscado y no está en el catálogo
  void exerciseNotFound(String search) {
    if (_sharing != true || !_matomo.initialized) return;
    _matomo.trackSearch(searchKeyword: search, searchCount: 0);
  }

  // Apunta que se ha empezado, terminado o descartado un entrenamiento.
  // No se manda nada más: ni la rutina, ni los ejercicios, ni los pesos
  void workoutStarted() => _workout('Empezado');
  void workoutFinished() => _workout('Terminado');
  void workoutDiscarded() => _workout('Descartado');

  void _workout(String action) {
    if (_sharing != true || !_matomo.initialized) return;
    _matomo.trackEvent(eventInfo: EventInfo(category: 'Entrenamiento', action: action));
  }

  Future<void> _start() async {
    try {
      await _matomo.initialize(
        siteId: Environment.matomoSiteId,
        url: '${Environment.matomoUrl}/matomo.php',
        contentBaseUrl: 'https://app-spotter',
        // Por defecto manda el modelo del móvil. No hace falta para saber qué pantallas se usan
        userAgent: 'Spotter',
        // Solo pantallas: sin avisos cada 30 segundos de que la app sigue abierta
        pingInterval: null,
        httpClient: _client,
      );
    } catch (e) {
      // Si Matomo no arranca, la app sigue igual, sin estadísticas
      debugPrint('Matomo no ha arrancado: $e');
    }
  }
}
