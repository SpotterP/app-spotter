import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:skeletonizer/skeletonizer.dart';

import '../models/body_weight.dart';
import '../models/progress.dart';
import '../providers/auth_provider.dart';
import '../services/body_weight_service.dart';
import '../services/http_client.dart';
import '../utils/meal_math.dart';
import '../utils/weight_input.dart';
import 'chrome_card.dart';
import 'line_chart.dart';

// La tarjeta "Peso corporal" de Progreso: un campo para apuntar el peso de hoy, la gráfica de cómo cambia y los
// últimos pesos apuntados, con una papelera por si alguno se apuntó mal (GET, POST y DELETE /users/me/body-weights)
class BodyWeightCard extends StatefulWidget {
  const BodyWeightCard({super.key});

  @override
  State<BodyWeightCard> createState() => _BodyWeightCardState();
}

class _BodyWeightCardState extends State<BodyWeightCard> {
  final _controller = TextEditingController();

  // Los pesos, del más reciente al más viejo. null mientras cargan
  List<BodyWeight>? _weights;
  String? _loadError;
  // El motivo por el que no vale lo que se ha escrito, o por el que la API ha dicho que no
  String? _inputError;
  bool _saving = false;

  // Cuántos pesos recientes se enseñan en la lista de abajo
  static const _recent = 5;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  static String _kg(num value) => '${formatWeight(value)} kg';

  Future<void> _load() async {
    final auth = context.read<AuthProvider>();

    try {
      final weights = await BodyWeightService.list(auth);
      if (!mounted) return;
      setState(() {
        _weights = weights;
        _loadError = null;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _loadError = e.message);
    }
  }

  // El texto no vale si está vacío, no es un número o se sale de lo que acepta la app
  String? _validate(String text) {
    if (text.trim().isEmpty) return 'Escribe tu peso';
    return weightError(text);
  }

  Future<void> _save() async {
    final text = _controller.text;
    final error = _validate(text);
    if (error != null) {
      setState(() => _inputError = error);
      return;
    }

    final auth = context.read<AuthProvider>();
    setState(() {
      _saving = true;
      _inputError = null;
    });

    try {
      await BodyWeightService.add(auth,
          weightKg: parseWeightKg(text)!, date: dayKey(DateTime.now()));
      _controller.clear();
      await _load();
    } on ApiException catch (e) {
      _inputError = e.message;
    }

    if (!mounted) return;
    setState(() => _saving = false);
  }

  Future<void> _delete(BodyWeight weight) async {
    final auth = context.read<AuthProvider>();

    try {
      await BodyWeightService.delete(auth, weight.id);
      await _load();
    } on ApiException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final weights = _weights;

    return ChromeCard(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Peso corporal',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            const SizedBox(height: 12),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: TextField(
                    controller: _controller,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    decoration: InputDecoration(
                        labelText: 'Tu peso de hoy (kg)',
                        border: const OutlineInputBorder(),
                        isDense: true,
                        errorText: _inputError),
                    onChanged: (_) {
                      if (_inputError != null) {
                        setState(() => _inputError = null);
                      }
                    },
                    onSubmitted: (_) => _save(),
                  ),
                ),
                const SizedBox(width: 8),
                FilledButton(
                    onPressed: _saving ? null : _save,
                    child: const Text('Guardar')),
              ],
            ),
            const SizedBox(height: 16),
            if (_loadError != null)
              Text(_loadError!, style: TextStyle(color: scheme.error))
            else if (weights == null)
              // Mientras cargan se pintan pesos de mentira y Skeletonizer los deja como esqueleto,
              // igual que hace el resto de la app con sus cargas
              const Skeletonizer(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('78,0 kg'),
                    SizedBox(height: 4),
                    Text('2/12/2026'),
                    SizedBox(height: 12),
                    Text('77,5 kg'),
                    SizedBox(height: 4),
                    Text('1/12/2026'),
                  ],
                ),
              )
            else if (weights.isEmpty)
              Text(
                  'Todavía no has apuntado tu peso. Apunta el de hoy y aquí verás cómo cambia.',
                  style: TextStyle(color: scheme.onSurfaceVariant))
            else ...[
              LineChart(
                points: bodyWeightPoints(weights),
                formatValue: _kg,
                formatDate: formatDate,
                semanticsLabel: 'Gráfica de tu peso corporal en el tiempo',
              ),
              const SizedBox(height: 8),
              for (final weight in weights.take(_recent))
                ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  title: Text(_kg(weight.weightKg)),
                  subtitle: Text(formatDate(weight.day)),
                  trailing: IconButton(
                      icon: const Icon(Icons.delete_outline),
                      tooltip: 'Borrar este peso',
                      onPressed: () => _delete(weight)),
                ),
            ],
          ],
        ),
      ),
    );
  }
}
