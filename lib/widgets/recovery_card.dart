import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/body_muscles.dart';
import '../models/period_muscles.dart';
import '../models/progress.dart';
import '../models/recovery.dart';
import '../providers/auth_provider.dart';
import '../services/http_client.dart';
import '../services/progress_service.dart';
import 'body_figure.dart';
import 'health_buffer_bar.dart';
import 'odometer_text.dart';

import 'chrome_card.dart';

// Recuperación muscular: la figura del cuerpo (frente y espalda, una al lado de la otra) en rojo, naranja o verde
// según el tiempo que ha pasado desde que se entrenó cada grupo, con la leyenda y la lista de grupos.
// Pide los músculos de los últimos 7 días (GET /users/me/progress/muscles) y usa la última vez de cada grupo.
// Guarda lo ya cargado: si se cae la conexión, la figura sigue con los datos que había.
// Se vuelve a pedir sola cuando cambia refreshKey (la pantalla de progreso lo cambia al llegar un entrenamiento nuevo).
// Con embedded, sale sin tarjeta ni título: la pone dentro otra tarjeta (la de Músculos del Progreso).
class RecoveryCard extends StatefulWidget {
  final Object refreshKey;
  // Cómo se piden los músculos. Por defecto, a la API con la sesión del usuario; los tests ponen la suya
  final Future<PeriodMuscles> Function(PeriodRange range)? loader;
  // La hora de ahora. Por defecto la del dispositivo; los tests ponen la suya
  final DateTime Function() now;
  // true: solo el contenido, sin la tarjeta ni el título
  final bool embedded;

  const RecoveryCard({super.key, required this.refreshKey, this.loader, this.now = DateTime.now, this.embedded = false});

  @override
  State<RecoveryCard> createState() => _RecoveryCardState();
}

// El icono de cada estado, para que no dependa solo del color
const _stateIcons = {
  RecoveryState.loaded: Icons.local_fire_department,
  RecoveryState.almost: Icons.hourglass_bottom,
  RecoveryState.recovered: Icons.check_circle,
  RecoveryState.noData: Icons.remove_circle_outline,
};

class _RecoveryCardState extends State<RecoveryCard> {
  // Lo último cargado
  PeriodMuscles? _data;
  bool _loading = false;
  String? _error;
  String? _selectedId;
  // Cada petición lleva un número: si llega una vieja cuando ya se pidió otra, se ignora
  int _request = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(RecoveryCard old) {
    super.didUpdateWidget(old);
    if (!identical(old.refreshKey, widget.refreshKey)) _load();
  }

  Future<void> _load() async {
    final request = ++_request;
    final range = recoveryRange(widget.now());

    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final loader = widget.loader ?? (range) => ProgressService.muscles(context.read<AuthProvider>(), range);
      final muscles = await loader(range);
      if (!mounted || request != _request) return;

      setState(() {
        _data = muscles;
        _loading = false;
      });
    } on ApiException catch (e) {
      if (!mounted || request != _request) return;
      setState(() {
        _loading = false;
        _error = e.message;
      });
    }
  }

  // El color de un estado en el tema actual
  Color _color(RecoveryState state, BodyFigureColors colors) => colors.levelColor(recoveryLevel(state), BodyFigureMode.recovery);

  // El color del icono de un estado: el de la figura, salvo el gris de sin datos, que se leería poco sobre la tarjeta
  Color _iconColor(RecoveryState state, BodyFigureColors colors) =>
      state == RecoveryState.noData ? Theme.of(context).colorScheme.onSurfaceVariant : _color(state, colors);

  // "recuperado en 20 h", "recuperado" o "sin entrenar esta semana"
  static String _status(GroupRecovery g) => switch (g.state) {
        RecoveryState.noData => 'sin entrenar esta semana',
        RecoveryState.recovered => 'recuperado',
        _ => 'recuperado en ${g.hoursLeft} h',
      };

  // "hace 10 h" o "hace 3 días"
  static String _ago(DateTime date, DateTime now) {
    final hours = now.difference(date).inHours;
    if (hours < 1) return 'hace menos de 1 h';
    if (hours < 48) return 'hace $hours h';
    return 'hace ${hours ~/ 24} días';
  }

  // El detalle de un grupo: su estado, cuándo se entrenó por última vez y cuándo estará recuperado
  void _showDetail(String category, {String? muscleName}) {
    final now = widget.now();
    final g = groupsRecovery(_data, now).firstWhere((g) => g.category == category);
    final colors = BodyFigureColors.of(context);
    final name = categoryNames[category] ?? category;

    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (context) {
        final muted = Theme.of(context).colorScheme.onSurfaceVariant;

        return SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(name, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
                if (muscleName != null) Text(muscleName, style: TextStyle(color: muted)),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Icon(_stateIcons[g.state], color: _iconColor(g.state, colors)),
                    const SizedBox(width: 8),
                    Expanded(child: Text(recoveryLabels[g.state]!, style: const TextStyle(fontWeight: FontWeight.bold))),
                  ],
                ),
                const SizedBox(height: 12),
                if (g.lastDate == null)
                  Text('No has entrenado ${name.toLowerCase()} en los últimos 7 días.')
                else ...[
                  Text('Último entrenamiento: ${formatDate(g.lastDate!)} (${_ago(g.lastDate!, now)})'),
                  const SizedBox(height: 4),
                  Text(g.hoursLeft == 0 ? 'Ya está recuperado.' : 'Estará recuperado en ${g.hoursLeft} h.'),
                ],
                const SizedBox(height: 12),
                Text(
                  'Orientativo: ${recoveryHours[category]} h para recuperarse después de entrenarlo.',
                  style: TextStyle(fontSize: 12, color: muted),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  // La leyenda: los cuatro estados, cada uno con su color y su icono
  Widget _legend(BodyFigureColors colors) {
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;

    return Wrap(
      spacing: 14,
      runSpacing: 6,
      children: [
        for (final state in [RecoveryState.loaded, RecoveryState.almost, RecoveryState.recovered, RecoveryState.noData])
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Con borde, para que el gris de "sin datos" se vea también sobre la tarjeta clara
              Container(
                width: 14,
                height: 14,
                decoration: BoxDecoration(
                  color: _color(state, colors),
                  borderRadius: BorderRadius.circular(4),
                  border: Border.all(color: Theme.of(context).colorScheme.outlineVariant),
                ),
              ),
              const SizedBox(width: 4),
              Icon(_stateIcons[state], size: 14, color: muted),
              const SizedBox(width: 2),
              // Flexible: en una pantalla muy estrecha el texto baja de línea en vez de salirse
              Flexible(child: Text(recoveryLabels[state]!, style: TextStyle(fontSize: 12, color: muted))),
            ],
          ),
      ],
    );
  }

  // El porcentaje de grupos entrenados en los últimos 7 días que ya están recuperados:
  // barra de buffer con muesca y porcentaje en odómetro, al estilo de las pantallas de salud
  Widget _recoveryKpi(List<GroupRecovery> groups, BodyFigureColors colors) {
    final trained = groups.where((g) => g.state != RecoveryState.noData).toList();
    final recovered = trained.where((g) => g.state == RecoveryState.recovered).length;
    final percent = trained.isEmpty ? 0 : (recovered / trained.length * 100).round();

    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text('Grupos recuperados', style: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.onSurfaceVariant)),
              const Spacer(),
              OdometerText(value: '$percent %', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
            ],
          ),
          const SizedBox(height: 6),
          HealthBufferBar(
            value: percent / 100,
            fillColor: colors.recovery[2],
            semanticsLabel: '$percent % de los grupos entrenados recuperados',
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final data = _data;
    final scheme = Theme.of(context).colorScheme;
    final colors = BodyFigureColors.of(context);
    final now = widget.now();

    // El estado de cada grupo, y de ahí el tono de cada músculo. Sin datos, todo en gris
    final groups = groupsRecovery(data, now);
    final levelByCategory = {for (final g in groups) g.category: recoveryLevel(g.state)};
    final selectedCategory = bodyMuscles[_selectedId]?.category;

    // La lista: primero lo cargado, luego lo casi recuperado, lo recuperado y lo que no tiene datos
    final sorted = [...groups]..sort((a, b) => a.state.index.compareTo(b.state.index));
    final nothingTrained = data != null && data.isEmpty;

    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (!widget.embedded) ...[
          const Text('Recuperación muscular', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          const SizedBox(height: 4),
        ],
        Text('Según cuándo entrenaste cada grupo en los últimos 7 días', style: TextStyle(color: scheme.onSurfaceVariant)),
        if (_loading) const Padding(padding: EdgeInsets.only(top: 8), child: LinearProgressIndicator()),
        if (data != null && !nothingTrained) _recoveryKpi(groups, colors),
        const SizedBox(height: 16),
        Center(
          child: BodyFigure(
            levels: muscleLevels(levelByCategory),
            mode: BodyFigureMode.recovery,
            selectedId: _selectedId,
            onMuscleTap: (id) {
              setState(() => _selectedId = id);
              _showDetail(bodyMuscles[id]!.category, muscleName: bodyMuscles[id]!.name);
            },
          ),
        ),
        const SizedBox(height: 12),
        // Sin conexión y sin nada guardado: se dice, con la opción de reintentar
        if (_error != null && data == null) ...[
          Text(_error!, style: TextStyle(color: scheme.error)),
          TextButton(onPressed: _load, child: const Text('Reintentar')),
        ] else if (_error != null)
          Text('Sin conexión: se ven los últimos datos cargados.', style: TextStyle(color: scheme.onSurfaceVariant)),
        if (nothingTrained)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: scheme.surfaceContainerHighest, borderRadius: BorderRadius.circular(10)),
            child: const Text(
              'No has entrenado en los últimos 7 días.',
              textAlign: TextAlign.center,
              style: TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
        const SizedBox(height: 12),
        _legend(colors),
        if (data != null && !nothingTrained) ...[
          const SizedBox(height: 12),
          for (final g in sorted)
            InkWell(
              onTap: () => _showDetail(g.category),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Row(
                  children: [
                    Icon(_stateIcons[g.state], size: 18, color: _iconColor(g.state, colors)),
                    const SizedBox(width: 10),
                    Text(
                      categoryNames[g.category] ?? g.category,
                      style: TextStyle(fontWeight: g.category == selectedCategory ? FontWeight.bold : FontWeight.normal),
                    ),
                    const SizedBox(width: 12),
                    // El estado ocupa el resto, alineado a la derecha; si no cabe, baja de línea
                    Expanded(child: Text(_status(g), textAlign: TextAlign.end, style: TextStyle(color: scheme.onSurfaceVariant))),
                  ],
                ),
              ),
            ),
        ],
        const SizedBox(height: 8),
        Text(
          'Orientativo: los grupos grandes (pecho, espalda, pierna) necesitan unas 72 h y los pequeños (hombro, brazo, core) unas 48 h.',
          style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
        ),
      ],
    );

    if (widget.embedded) return content;
    return ChromeCard(child: Padding(padding: const EdgeInsets.all(16), child: content));
  }
}
