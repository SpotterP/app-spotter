import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/heart_rate.dart';
import '../models/progress.dart';
import '../providers/auth_provider.dart';
import '../services/heart_rate_service.dart';
import '../services/http_client.dart';
import '../services/pulse_camera.dart';
import '../services/usage_tracker.dart';
import '../utils/camera_permission.dart';
import '../utils/heart_rate_math.dart';
import '../utils/meal_math.dart';
import '../widgets/chrome_card.dart';

// En qué punto está la medición
enum _Step { ready, opening, measuring, done, unreliable }

// Pantalla "Pulsaciones": se mide con el dedo en la cámara, se ve el resultado y se guarda en el historial
class HeartRateScreen extends StatefulWidget {
  // La cámara del móvil. Los tests ponen una falsa
  final PulseCamera? camera;

  const HeartRateScreen({super.key, this.camera});

  @override
  State<HeartRateScreen> createState() => _HeartRateScreenState();
}

class _HeartRateScreenState extends State<HeartRateScreen> with WidgetsBindingObserver {
  // Lo que dura la medición. Los primeros segundos no cuentan, porque la cámara aún se ajusta a la luz
  static const _seconds = 20;
  static const _usedSeconds = 15;
  // Si en este tiempo no se ha conseguido medir, se para para no dejar el flash encendido
  static const _maxSeconds = 60;

  late final PulseCamera _camera = widget.camera ?? PhonePulseCamera();

  _Step _step = _Step.ready;
  Timer? _timer;
  int _left = _seconds;
  int _elapsed = 0;
  final _frames = <PulseFrame>[];
  // La luz de los últimos fotogramas. Si cambia de golpe, el dedo se ha movido
  double? _light;
  // Si el dedo está bien puesto ahora, y si lo ha estado durante todo el último segundo
  bool _fingerOn = false;
  bool _steady = false;

  int? _bpm;
  bool _saving = false;
  bool _saved = false;
  // Por qué no se ha podido medir o guardar
  String? _error;

  // Las mediciones guardadas. null mientras cargan
  List<HeartRate>? _history;
  String? _historyError;

  @override
  void initState() {
    super.initState();
    UsageTracker.instance.screen('Pulsaciones');
    WidgetsBinding.instance.addObserver(this);
    _loadHistory();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    _camera.stop();
    super.dispose();
  }

  // Si se sale de la app a medias, se suelta la cámara y hay que volver a empezar
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused && _step == _Step.measuring) _finish(_Step.ready);
  }

  Future<void> _loadHistory() async {
    final auth = context.read<AuthProvider>();

    try {
      final history = await HeartRateService.list(auth);
      if (!mounted) return;
      setState(() {
        _history = history;
        _historyError = null;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _historyError = e.message);
    }
  }

  Future<void> _start() async {
    setState(() {
      _step = _Step.opening;
      _error = null;
      _bpm = null;
      _saved = false;
      _left = _seconds;
      _elapsed = 0;
      _frames.clear();
      _light = null;
      _fingerOn = false;
      _steady = false;
    });

    try {
      await _camera.start(_onFrame);
    } catch (e) {
      await _camera.stop();
      if (!mounted) return;
      setState(() {
        _step = _Step.ready;
        _error = e is CameraDeniedException ? cameraDeniedMessage() : 'No se ha podido abrir la cámara. Inténtalo de nuevo.';
      });
      return;
    }

    // Se ha salido de la pantalla mientras se abría la cámara
    if (!mounted) {
      _camera.stop();
      return;
    }
    setState(() => _step = _Step.measuring);
    _timer = Timer.periodic(const Duration(seconds: 1), (_) => _tick());
  }

  // Llega un fotograma: se mira si el dedo sigue bien puesto y se guarda su color
  void _onFrame(PulseFrame frame) {
    if (_step != _Step.measuring) return;

    final light = frameLight(frame);
    final average = _light ?? light;
    final moved = (light - average).abs() > average * 0.1;
    _light = average * 0.9 + light * 0.1;

    final fingerOn = isFingerOn(frame) && !moved;
    if (!fingerOn) _steady = false;
    if (fingerOn != _fingerOn) setState(() => _fingerOn = fingerOn);
    if (_left <= _usedSeconds) _frames.add(frame);
  }

  // Cada segundo: la cuenta atrás solo baja con el dedo quieto. Si se quita o se mueve, vuelve a empezar
  void _tick() {
    _elapsed++;
    setState(() {
      if (_steady && _fingerOn) {
        _left--;
      } else {
        _left = _seconds;
        _frames.clear();
      }
      _steady = _fingerOn;
    });

    if (_left == 0) {
      _bpm = heartRateFrom(_frames);
      _finish(_bpm == null ? _Step.unreliable : _Step.done);
    } else if (_elapsed >= _maxSeconds) {
      _finish(_Step.unreliable);
    }
  }

  void _finish(_Step step) {
    _timer?.cancel();
    _camera.stop();
    setState(() => _step = step);
  }

  Future<void> _save() async {
    final auth = context.read<AuthProvider>();
    setState(() {
      _saving = true;
      _error = null;
    });

    try {
      await HeartRateService.add(auth, bpm: _bpm!, date: dayKey(DateTime.now()));
      _saved = true;
      await _loadHistory();
    } on ApiException catch (e) {
      _error = e.message;
    }

    if (!mounted) return;
    setState(() => _saving = false);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(title: const Text('Pulsaciones')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          ChromeCard(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  ..._buildStep(scheme),
                  if (_error != null) ...[
                    const SizedBox(height: 12),
                    Semantics(liveRegion: true, child: Text(_error!, style: TextStyle(color: scheme.error))),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.info_outline, size: 20, color: scheme.onSurfaceVariant),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                    'El resultado es orientativo: no es un dato médico y no sirve para diagnosticar. '
                    'El vídeo se analiza en tu móvil, no se guarda ni se envía.',
                    style: TextStyle(fontSize: 13, color: scheme.onSurfaceVariant)),
              ),
            ],
          ),
          const SizedBox(height: 24),
          const Text('Tu historial', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          ..._buildHistory(scheme),
        ],
      ),
    );
  }

  // Lo que se ve en la tarjeta según el punto de la medición
  List<Widget> _buildStep(ColorScheme scheme) {
    switch (_step) {
      case _Step.ready:
        return [
          const Text('Tapa con la yema del dedo la cámara de atrás y el flash, sin apretar, y no te muevas durante $_seconds segundos.'),
          const SizedBox(height: 16),
          FilledButton.icon(onPressed: _start, icon: const Icon(Icons.favorite), label: const Text('Empezar a medir')),
        ];

      case _Step.opening:
        return const [Center(child: CircularProgressIndicator())];

      case _Step.measuring:
        return [
          Center(
            child: SizedBox(
              width: 120,
              height: 120,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  CircularProgressIndicator(
                      value: 1 - _left / _seconds, strokeWidth: 8, backgroundColor: scheme.surfaceContainerHighest),
                  Center(child: Text('$_left', style: const TextStyle(fontSize: 40, fontWeight: FontWeight.bold))),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          Semantics(
            liveRegion: true,
            child: Text(
                _fingerOn
                    ? 'Midiendo… No muevas el dedo.'
                    : 'Coloca bien el dedo: tapa la cámara y el flash, y no lo muevas.',
                textAlign: TextAlign.center,
                style: _fingerOn ? null : TextStyle(color: scheme.error)),
          ),
          const SizedBox(height: 8),
          TextButton(onPressed: () => _finish(_Step.ready), child: const Text('Cancelar')),
        ];

      case _Step.done:
        return [
          Text('$_bpm', textAlign: TextAlign.center, style: const TextStyle(fontSize: 56, fontWeight: FontWeight.bold)),
          const Text('pulsaciones por minuto', textAlign: TextAlign.center),
          const SizedBox(height: 16),
          FilledButton(onPressed: _saving || _saved ? null : _save, child: Text(_saved ? 'Guardado' : 'Guardar')),
          TextButton(onPressed: _saving ? null : _start, child: const Text('Medir otra vez')),
        ];

      case _Step.unreliable:
        return [
          const Text('No se han podido medir tus pulsaciones', style: TextStyle(fontWeight: FontWeight.bold)),
          const SizedBox(height: 4),
          const Text('La señal no es fiable. Tapa del todo la cámara y el flash, sin apretar mucho, y no muevas la mano.'),
          const SizedBox(height: 16),
          FilledButton(onPressed: _start, child: const Text('Repetir')),
        ];
    }
  }

  List<Widget> _buildHistory(ColorScheme scheme) {
    final history = _history;
    if (_historyError != null) return [Text(_historyError!, style: TextStyle(color: scheme.error))];
    if (history == null) return const [Center(child: CircularProgressIndicator())];
    if (history.isEmpty) {
      return [Text('Todavía no has guardado ninguna medición.', style: TextStyle(color: scheme.onSurfaceVariant))];
    }

    return [
      for (final heartRate in history)
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: Icon(Icons.favorite, color: scheme.primary),
          title: Text('${heartRate.bpm} ppm'),
          subtitle: Text([
            formatDay(heartRate.date),
            if (heartRate.createdAt != null) formatTime(heartRate.createdAt!),
          ].join(' · ')),
        ),
    ];
  }
}
