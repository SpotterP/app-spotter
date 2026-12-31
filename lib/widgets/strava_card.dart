// Este archivo usa widgets de material.dart, que Flutter 3.50 marca como obsoleto (el mismo aviso que
// tiene el resto de la app). Se silencia aquí para que este widget no sume incidencias nuevas.
// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/strava_status.dart';
import '../providers/auth_provider.dart';
import '../services/http_client.dart';
import '../services/strava_service.dart';
import 'chrome_card.dart';

// La tarjeta de Strava del Perfil: conectar la cuenta, ver el atleta y desconectar (issue #195).
// Si algo falla, enseña el error y un botón para reintentarlo.
class StravaCard extends StatefulWidget {
  // Cómo se abre Strava. Por defecto, el navegador del móvil; los tests ponen el suyo
  final StravaBrowser? browser;

  const StravaCard({super.key, this.browser});

  @override
  State<StravaCard> createState() => _StravaCardState();
}

class _StravaCardState extends State<StravaCard> {
  StravaStatus? _status;
  // true mientras se pide el estado a la API
  bool _loading = true;
  // true mientras se conecta o se desconecta
  bool _busy = false;
  // El error que se enseña, y la acción que lo reintenta
  String? _error;
  VoidCallback? _retry;

  @override
  void initState() {
    super.initState();
    // Esperamos a que termine de construirse la tarjeta antes de llamar a la API
    Future.microtask(_load);
  }

  // Un mensaje claro para el error. Los de la API ya vienen en español
  String _messageOf(Object error) {
    if (error is ApiException) return error.message;
    return 'No se ha podido completar la acción con Strava. Inténtalo de nuevo.';
  }

  // Pide si la cuenta está conectada (GET /users/me/strava)
  Future<void> _load() async {
    if (!mounted) return;
    final auth = context.read<AuthProvider>();
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final status = await StravaService.getStatus(auth);
      if (!mounted) return;
      setState(() {
        _status = status;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = _messageOf(e);
        _retry = _load;
      });
    }
  }

  // Abre Strava, espera el código y lo manda a la API (POST /users/me/strava).
  // Si la persona cancela el permiso, no pasa nada: se queda sin conectar y sin error
  Future<void> _connect() async {
    final url = _status?.authorizeUrl;
    if (url == null) return;
    final auth = context.read<AuthProvider>();

    setState(() {
      _busy = true;
      _error = null;
    });

    try {
      final code = await StravaService.askForCode(url, browser: widget.browser);
      if (code == null) {
        if (mounted) setState(() => _busy = false);
        return;
      }

      final name = await StravaService.connect(auth, code);
      if (!mounted) return;
      setState(() {
        _busy = false;
        _status = StravaStatus(connected: true, configured: true, athleteName: name);
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = _messageOf(e);
        _retry = _connect;
      });
    }
  }

  // Pide confirmación antes de desconectar: si la persona dice que no, no se toca nada
  Future<void> _confirmDisconnect() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('¿Desconectar Strava?'),
        content: const Text('Spotter dejará de enviar tus entrenamientos a Strava. Lo que ya esté en Strava no se borra.'),
        actions: [
          TextButton(onPressed: () => Navigator.of(dialogContext).pop(false), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.of(dialogContext).pop(true), child: const Text('Desconectar')),
        ],
      ),
    );

    if (confirmed == true) await _disconnect();
  }

  // Borra la conexión (DELETE /users/me/strava) y vuelve a pedir el estado para tener la url de autorización
  Future<void> _disconnect() async {
    final auth = context.read<AuthProvider>();

    setState(() {
      _busy = true;
      _error = null;
    });

    try {
      await StravaService.disconnect(auth);
      if (!mounted) return;
      setState(() => _busy = false);
      await _load();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = _messageOf(e);
        _retry = _disconnect;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final muted = TextStyle(fontSize: 13, color: scheme.onSurfaceVariant);
    final status = _status;

    return ChromeCard(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Strava', style: TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 12),
            if (_loading)
              Text('Cargando…', style: muted)
            else if (status != null && status.connected)
              Row(
                children: [
                  Icon(Icons.check_circle, color: scheme.primary),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(status.athleteName == null ? 'Cuenta de Strava conectada' : 'Conectado como ${status.athleteName}'),
                  ),
                ],
              )
            else if (status != null && !status.configured)
              Text('La conexión con Strava no está disponible ahora.', style: muted)
            else if (status != null && _error == null)
              Text('Envía tus entrenamientos a Strava como actividades de fuerza.', style: muted),
            // Conectar: solo si no hay un error pendiente, que ya trae su botón Reintentar
            if (!_loading && status != null && !status.connected && status.configured && _error == null) ...[
              const SizedBox(height: 12),
              FilledButton.icon(
                onPressed: _busy || status.authorizeUrl == null ? null : _connect,
                icon: const Icon(Icons.link),
                label: Text(_busy ? 'Conectando…' : 'Conectar con Strava'),
              ),
            ],
            // Desconectar: pide confirmación antes
            if (!_loading && status != null && status.connected && _error == null) ...[
              const SizedBox(height: 12),
              OutlinedButton(
                onPressed: _busy ? null : _confirmDisconnect,
                child: Text(_busy ? 'Desconectando…' : 'Desconectar'),
              ),
            ],
            // El error con su botón para volver a intentarlo
            if (_error != null) ...[
              const SizedBox(height: 12),
              Text(_error!, style: TextStyle(color: scheme.error)),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: _busy || _retry == null ? null : _retry,
                icon: const Icon(Icons.refresh),
                label: const Text('Reintentar'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
