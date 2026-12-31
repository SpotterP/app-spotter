// Este archivo usa widgets de material.dart, que Flutter 3.50 marca como obsoleto (el mismo aviso que
// tiene el resto de la app). Se silencia aquí para que este widget no sume incidencias nuevas.
// ignore_for_file: deprecated_member_use

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../services/health_platform_adapter.dart';
import '../services/health_sync_service.dart';
import 'chrome_card.dart';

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
    final scheme = Theme.of(context).colorScheme;
    final muted = TextStyle(fontSize: 13, color: scheme.onSurfaceVariant);
    final status = _status;
    // Solo se puede conectar o desconectar si la app de salud está lista en este móvil
    final usable = status != null && status.availability == HealthAvailability.available;

    Widget info;
    if (_loading || status == null) {
      info = Text('Cargando…', style: muted);
    } else if (!usable) {
      info = Text(healthUnavailableMessage(status.availability, ios: _ios), style: muted);
    } else if (status.connected) {
      info = Row(
        children: [
          Icon(Icons.check_circle, color: scheme.primary),
          const SizedBox(width: 8),
          Expanded(child: Text('Conectado: los entrenamientos que guardes se envían a $_appName como entrenamientos de fuerza.')),
        ],
      );
    } else {
      info = Text('Envía tus entrenamientos a $_appName con su fecha y su duración.', style: muted);
    }

    return ChromeCard(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(_appName, style: const TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 12),
            info,
            if (!_loading && usable) ...[
              const SizedBox(height: 12),
              if (status.connected)
                OutlinedButton(
                  onPressed: _busy ? null : _disconnect,
                  child: Text(_busy ? 'Desconectando…' : 'Desconectar'),
                )
              else
                FilledButton.icon(
                  onPressed: _busy ? null : _connect,
                  icon: const Icon(Icons.favorite_border),
                  label: Text(_busy ? 'Conectando…' : 'Conectar'),
                ),
            ],
            if (_notice != null) ...[
              const SizedBox(height: 12),
              Text(_notice!, style: TextStyle(color: _noticeIsError ? scheme.error : scheme.onSurfaceVariant)),
            ],
          ],
        ),
      ),
    );
  }
}
