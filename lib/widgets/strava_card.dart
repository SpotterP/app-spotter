import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/strava_status.dart';
import '../providers/auth_provider.dart';
import '../services/http_client.dart';
import '../services/strava_service.dart';
import 'profile/connection_row.dart';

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
    final status = _status;
    final connected = status?.connected ?? false;

    final String info;
    if (_loading) {
      info = 'Cargando…';
    } else if (_busy) {
      info = connected ? 'Desconectando…' : 'Conectando…';
    } else if (connected) {
      info = status!.athleteName == null ? 'Cuenta de Strava conectada' : 'Conectado como ${status.athleteName}';
    } else if (status != null && !status.configured) {
      info = 'La conexión con Strava no está disponible ahora.';
    } else {
      info = 'Envía tus entrenos como actividades de fuerza';
    }

    // Con un error pendiente no hay interruptor: ya está «Reintentar»
    final usable = !_loading && _error == null && status != null && (connected || (status.configured && status.authorizeUrl != null));

    return ConnectionRow(
      icon: Icons.directions_run,
      title: 'Strava',
      status: info,
      connected: usable ? connected : null,
      onChanged: _busy ? null : (on) => on ? _connect() : _confirmDisconnect(),
      notice: _error,
      onRetry: _error == null || _busy ? null : _retry,
      last: true,
    );
  }
}
