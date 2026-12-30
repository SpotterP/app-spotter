import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:skeletonizer/skeletonizer.dart';

import '../models/progress.dart';
import '../providers/auth_provider.dart';
import '../services/http_client.dart';
import '../services/progress_service.dart';
import 'line_chart.dart';
import 'streak_pet.dart';

// Arriba del Progreso: la mascota que crece con la racha semanal, el récord de cada ejercicio y una gráfica con lo
// que se ha levantado cada semana (GET /users/me/progress/summary).
// Sin entrenamientos anima a hacer el primero. Si falla la carga, dice el error y deja reintentar.
// Se vuelve a pedir sola cuando cambia refreshKey (la pantalla de progreso lo cambia al llegar un entrenamiento nuevo).
class ProgressSummaryCard extends StatefulWidget {
  final Object refreshKey;
  // Cómo se pide el resumen. Por defecto, a la API con la sesión del usuario; los tests ponen la suya
  final Future<ProgressSummary> Function()? loader;

  // Id del usuario, para guardar la etapa de su mascota que ya ha visto
  final String? userId;

  const ProgressSummaryCard({super.key, required this.refreshKey, this.loader, this.userId});

  @override
  State<ProgressSummaryCard> createState() => _ProgressSummaryCardState();
}

class _ProgressSummaryCardState extends State<ProgressSummaryCard> {
  ProgressSummary? _summary;
  String? _error;
  // Cada petición lleva un número: si llega una vieja cuando ya se pidió otra, se ignora
  int _request = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(ProgressSummaryCard old) {
    super.didUpdateWidget(old);
    if (!identical(old.refreshKey, widget.refreshKey)) _load();
  }

  Future<void> _load() async {
    final request = ++_request;
    // Con un loader de prueba no hace falta sesion
    final loader = widget.loader ?? () => ProgressService.summary(context.read<AuthProvider>());

    try {
      final summary = await loader();
      if (!mounted || request != _request) return;
      setState(() {
        _summary = summary;
        _error = null;
      });
    } on ApiException catch (e) {
      if (!mounted || request != _request) return;
      // Si ya había datos se dejan; el error solo sustituye a la tarjeta cuando no hay nada que enseñar
      setState(() => _error = e.message);
    }
  }

  String _kg(num value) => '${formatWeight(value)} kg';

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final summary = _summary;

    Widget content;
    if (summary == null && _error != null) {
      content = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(_error!, style: TextStyle(color: scheme.error)),
          const SizedBox(height: 8),
          OutlinedButton(onPressed: _load, child: const Text('Reintentar')),
        ],
      );
    } else if (summary == null) {
      // Mientras carga se pintan récords de mentira y Skeletonizer los deja como esqueleto,
      // igual que hace el resto de la app con sus cargas
      content = const Skeletonizer(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Récords', style: TextStyle(fontWeight: FontWeight.bold)),
            SizedBox(height: 8),
            Text('Nombre del ejercicio'),
            SizedBox(height: 8),
            Text('Nombre del ejercicio'),
          ],
        ),
      );
    } else if (summary.isEmpty) {
      // Sin racha se ve el huevo, y debajo el mensaje de ánimo
      content = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          StreakPet(summary: summary, userId: widget.userId),
          const SizedBox(height: 16),
          Text('Todavía no has entrenado. Haz tu primer entreno y aquí verás tu racha y tus récords.', style: TextStyle(color: scheme.onSurfaceVariant)),
        ],
      );
    } else {
      content = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          StreakPet(summary: summary, userId: widget.userId),
          const SizedBox(height: 16),
          const Text('Récords', style: TextStyle(fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          for (final record in summary.records)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 2),
              child: Row(
                children: [
                  Expanded(child: Text(record.displayName())),
                  Text('${_kg(record.weight)} · ${formatDate(record.date)}'),
                ],
              ),
            ),
          const SizedBox(height: 16),
          const Text('Volumen por semana', style: TextStyle(fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          LineChart(
            points: [for (final week in summary.weeks) ChartPoint(date: week.weekStart, value: week.volume.toDouble())],
            formatValue: _kg,
            formatDate: formatDate,
            semanticsLabel: 'Lo que has levantado cada semana (repeticiones × peso)',
          ),
        ],
      );
    }

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: SizedBox(width: double.infinity, child: content),
      ),
    );
  }
}
