import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../services/health_platform_adapter.dart';
import '../services/health_sync_service.dart';
import 'profile/connection_row.dart';

// La tarjeta de salud del Perfil: conectar o desconectar Health Connect (Android) o Apple Salud (iPhone).
// Si la app de salud no se puede usar, dice qué hace falta. Si algo falla, nunca bloquea Spotter.
class HealthCard extends StatefulWidget {
  // El servicio que habla con la app de salud. Por defecto, el real; los tests ponen uno falso
  final HealthSyncService? service;

  const HealthCard({super.key, this.service});

  @override
  State<HealthCard> createState() => _HealthCardState();
}

class _HealthCardState extends State<HealthCard> {
  late final HealthSyncService _service = widget.service ?? HealthSyncService();

  HealthStatus? _status;
  // true mientras se pide el estado
  bool _loading = true;
  // true mientras se conecta o se desconecta
  bool _busy = false;
  // Lo que ha pasado al conectar (permiso denegado o error), y si es un error
  String? _notice;
  bool _noticeIsError = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  bool get _ios => defaultTargetPlatform == TargetPlatform.iOS;

  String get _appName => _ios ? 'Apple Salud' : 'Health Connect';

  // Pide cómo está la app de salud y si Spotter está conectada
  Future<void> _load() async {
    final status = await _service.status();
    if (!mounted) return;
    setState(() {
      _status = status;
      _loading = false;
    });
  }

  // Pide permiso. Si la persona dice que no, se queda sin conectar y se le explica
  Future<void> _connect() async {
    setState(() {
      _busy = true;
      _notice = null;
    });

    final result = await _service.connect();
    if (!mounted) return;
    setState(() {
      _busy = false;
      _noticeIsError = result == HealthConnectResult.error;
      _notice = switch (result) {
        HealthConnectResult.denied =>
          'No has dado permiso para escribir entrenamientos en $_appName. Spotter sigue funcionando igual; puedes volver a intentarlo cuando quieras.',
        HealthConnectResult.error => 'No se ha podido conectar con $_appName. Inténtalo de nuevo.',
        _ => null,
      };
    });
    await _load();
  }

  // Desconecta: los entrenamientos nuevos dejan de enviarse
  Future<void> _disconnect() async {
    setState(() {
      _busy = true;
      _notice = null;
    });

    await _service.disconnect();
    if (!mounted) return;
    setState(() => _busy = false);
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    final status = _status;
    // Solo se puede conectar o desconectar si la app de salud está lista en este móvil
    final usable = !_loading && status != null && status.availability == HealthAvailability.available;

    final String info;
    if (_loading || status == null) {
      info = 'Cargando…';
    } else if (!usable) {
      info = healthUnavailableMessage(status.availability, ios: _ios);
    } else if (_busy) {
      info = status.connected ? 'Desconectando…' : 'Conectando…';
    } else if (status.connected) {
      info = 'Conectado: envía tus entrenos y lee tu sueño';
    } else {
      info = 'Envía tus entrenos y lee tu sueño';
    }

    return ConnectionRow(
      icon: Icons.favorite_border,
      title: _appName,
      status: info,
      connected: usable ? status.connected : null,
      onChanged: _busy ? null : (on) => on ? _connect() : _disconnect(),
      notice: _notice,
      noticeIsError: _noticeIsError,
    );
  }
}
