import 'package:flutter/material.dart';
import 'package:flutter_rating_bar/flutter_rating_bar.dart';

import '../models/period_muscles.dart';
import '../models/soreness.dart';
import '../models/training.dart';
import '../services/usage_tracker.dart';
import '../theme/app_palette.dart';
import '../theme/app_theme.dart';
import '../widgets/chrome_card.dart';
import '../widgets/chrome_scaffold.dart';
import '../widgets/odometer_text.dart';
import '../widgets/session_detail_stats.dart';

// Lo que el usuario apunta al terminar: una nota, de 1 a 5 estrellas, dónde entrenó y las molestias por grupo. Todo es opcional
class SessionSummary {
  final String? note;
  final int? rating;
  final String? location;
  // Solo los grupos que duelen (nivel mayor que 0)
  final List<Soreness> soreness;

  SessionSummary({this.note, this.rating, this.location, this.soreness = const []});
}

// Sugerencias rápidas de lugar al terminar un entreno, sin limitarse a gimnasios
const sessionLocationSuggestions = [
  'Gimnasio',
  'Parque de calistenia',
  'Calle / aire libre',
  'Ruta de running',
  'Casa',
];

// Pantalla de resumen al pulsar Finalizar. Devuelve lo apuntado, o null si el usuario vuelve atrás.
Future<SessionSummary?> showSessionSummary(
  BuildContext context, {
  required DateTime startedAt,
  required List<ActiveExercise> exercises,
  String? recordText,
  String? achievementText,
}) {
  return Navigator.of(context).push<SessionSummary>(
    MaterialPageRoute(
      builder: (_) => SessionSummaryScreen(
        startedAt: startedAt,
        exercises: exercises,
        recordText: recordText,
        achievementText: achievementText,
      ),
    ),
  );
}

// Pantalla completa de resumen al terminar un entreno: Nuevo récord, Nuevo logro, Tiempo/Series/Volumen,
// Has trabajado, valoración, nota, agujetas, aviso de guardado sin conexión y botones Volver / Guardar entreno.
class SessionSummaryScreen extends StatefulWidget {
  final DateTime startedAt;
  final List<ActiveExercise> exercises;
  final String? recordText;
  final String? achievementText;

  const SessionSummaryScreen({
    super.key,
    required this.startedAt,
    required this.exercises,
    this.recordText,
    this.achievementText,
  });

  @override
  State<SessionSummaryScreen> createState() => _SessionSummaryScreenState();
}

class _SessionSummaryScreenState extends State<SessionSummaryScreen> {
  final _noteController = TextEditingController();
  final _locationController = TextEditingController();
  int? _rating;
  // El nivel de molestia de cada grupo. Lo que no se toca es 0 (ninguna)
  final _soreness = <String, int>{};

  @override
  void initState() {
    super.initState();
    UsageTracker.instance.screen('Resumen del entreno');
  }

  @override
  void dispose() {
    _noteController.dispose();
    _locationController.dispose();
    super.dispose();
  }

  int get _minutes {
    final diff = DateTime.now().difference(widget.startedAt).inMinutes;
    return diff < 1 ? 1 : diff;
  }

  int get _totalSets => widget.exercises.fold<int>(
        0,
        (sum, ex) => sum + ex.sets.where((s) => s.type != 'WARMUP').length,
      );

  num get _totalVolume => widget.exercises.fold<num>(
        0,
        (sum, ex) => sum + ex.sets.where((s) => s.type != 'WARMUP').fold<num>(0, (s, set) => s + set.reps * set.weight),
      );

  List<String> get _workedMuscles {
    final seen = <String>{};
    final list = <String>[];
    for (final ex in widget.exercises) {
      if (ex.sets.isEmpty) continue;
      final raw = ex.exercise.muscle?.trim();
      final label = (raw != null && raw.isNotEmpty)
          ? raw
          : (ex.exercise.category.isNotEmpty ? (categoryNames[ex.exercise.category] ?? ex.exercise.category) : '');
      if (label.isNotEmpty && seen.add(label)) list.add(label);
    }
    return list;
  }

  void _save() {
    final note = _noteController.text.trim();
    final location = _locationController.text.trim();
    final soreness = [
      for (final (category, _) in sorenessGroups)
        if ((_soreness[category] ?? 0) > 0) Soreness(category: category, level: _soreness[category]!),
    ];
    Navigator.of(context).pop(SessionSummary(
      note: note.isEmpty ? null : note,
      rating: _rating,
      location: location.isEmpty ? null : location,
      soreness: soreness,
    ));
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final muscles = _workedMuscles;

    return ChromeScaffold(
      appBar: AppBar(title: const Text('Resumen')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (widget.recordText != null) ...[
            _highlightCard(context, icon: Icons.emoji_events, title: 'Nuevo récord', subtitle: widget.recordText!),
            const SizedBox(height: 10),
          ],
          if (widget.achievementText != null) ...[
            _highlightCard(context, icon: Icons.military_tech, title: 'Nuevo logro', subtitle: widget.achievementText!),
            const SizedBox(height: 10),
          ],
          Row(
            children: [
              Expanded(child: _statBox(context, 'TIEMPO', '$_minutes min', 0)),
              const SizedBox(width: 8),
              Expanded(child: _statBox(context, 'SERIES', '$_totalSets', 1)),
              const SizedBox(width: 8),
              Expanded(child: _statBox(context, 'VOLUMEN', '${formatThousands(_totalVolume)} kg', 2)),
            ],
          ),
          if (muscles.isNotEmpty) ...[
            const SizedBox(height: 14),
            ChromeCard(
              margin: EdgeInsets.zero,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Has trabajado', style: AppTheme.section(context, size: 11)),
                    const SizedBox(height: 6),
                    Text(muscles.join(', '), style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
                  ],
                ),
              ),
            ),
          ],
          const SizedBox(height: 18),
          const Text('¿Qué tal ha ido?', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerLeft,
            child: RatingBar.builder(
              initialRating: 0,
              minRating: 1,
              itemCount: 5,
              itemSize: 36,
              glow: false,
              itemBuilder: (_, __) => Icon(Icons.star, color: context.palette.accent),
              onRatingUpdate: (value) => setState(() => _rating = value.round()),
            ),
          ),
          const SizedBox(height: 18),
          const Text('¿Dónde has entrenado?', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              for (final preset in sessionLocationSuggestions)
                ChoiceChip(
                  label: Text(preset),
                  selected: _locationController.text.trim().toLowerCase() == preset.toLowerCase(),
                  onSelected: (selected) {
                    setState(() {
                      _locationController.text = selected ? preset : '';
                    });
                  },
                ),
            ],
          ),
          const SizedBox(height: 10),
          TextField(
            key: const ValueKey('session-location-input'),
            controller: _locationController,
            maxLength: 120,
            onChanged: (_) => setState(() {}),
            decoration: const InputDecoration(
              labelText: 'Lugar del entrenamiento',
              hintText: 'Ej. Parque de calistenia, ruta del río, gimnasio...',
              prefixIcon: Icon(Icons.place_outlined),
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _noteController,
            maxLength: 500,
            maxLines: 3,
            decoration: const InputDecoration(
              labelText: 'Nota',
              hintText: 'Por ejemplo: me dolió el hombro',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 12),
          const Text('¿Qué músculos te duelen?', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
          const SizedBox(height: 6),
          for (final (category, name) in sorenessGroups)
            Row(
              children: [
                Expanded(child: Text(name)),
                DropdownButton<int>(
                  key: ValueKey('soreness-$category'),
                  value: _soreness[category] ?? 0,
                  items: [
                    for (var level = 0; level <= maxSorenessLevel; level++)
                      DropdownMenuItem(value: level, child: Text(level == 0 ? 'Ninguna' : '$level')),
                  ],
                  onChanged: (value) => setState(() => _soreness[category] = value ?? 0),
                ),
              ],
            ),
          const SizedBox(height: 12),
          Text(
            'Todo es opcional. Si no hay conexión, se guarda en el móvil y se sube después.',
            style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
          ),
          const SizedBox(height: 16),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: Row(
            children: [
              TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Volver')),
              const SizedBox(width: 12),
              Expanded(child: FilledButton(onPressed: _save, child: const Text('Guardar entreno'))),
            ],
          ),
        ),
      ),
    );
  }

  // Las tarjetas de récord y logro entran con resorte (escala + opacidad) y una vez dentro
  // les pasa un brillo metálico único. Con "menos movimiento" salen quietas y sin brillo.
  Widget _highlightCard(BuildContext context, {required IconData icon, required String title, required String subtitle}) {
    final scheme = Theme.of(context).colorScheme;
    final palette = context.palette;
    final reduced = MediaQuery.disableAnimationsOf(context);

    // El récord va en la chapa del tema, con un tinte suave y el borde del acento: es lo destacado
    final card = ChromeCard(
      radius: 14,
      tint: palette.accent.withValues(alpha: 0.06),
      borderColor: palette.accent.withValues(alpha: 0.55),
      child: ListTile(
        leading: Icon(icon, color: palette.accent),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
        subtitle: Text(subtitle, style: TextStyle(color: scheme.onSurfaceVariant)),
      ),
    );

    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: reduced ? Duration.zero : const Duration(milliseconds: 550),
      curve: Curves.easeOutBack,
      builder: (context, t, _) => Opacity(
        opacity: t.clamp(0.0, 1.0),
        child: Transform.scale(
          scale: 0.9 + 0.1 * t,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: Stack(
              children: [
                card,
                if (!reduced) const Positioned.fill(child: _ShimmerSweep()),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // Cada caja de cifra entra con un pequeño retraso respecto a la anterior (escalonada)
  Widget _statBox(BuildContext context, String label, String value, int index) {
    final reduced = MediaQuery.disableAnimationsOf(context);

    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: reduced ? Duration.zero : const Duration(milliseconds: 450),
      curve: Interval((index * 0.15).clamp(0.0, 0.85), 1.0, curve: Curves.easeOutCubic),
      builder: (context, t, child) => Opacity(
        opacity: t.clamp(0.0, 1.0),
        child: Transform.translate(offset: Offset(0, 10 * (1 - t)), child: child),
      ),
      child: ChromeCard(
        radius: 16,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // La etiqueta en MAYÚSCULAS con aire y la cifra en Spotter Display: la jerarquía del diseño
              Text(label, style: AppTheme.label(context, size: 9)),
              const SizedBox(height: 4),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                // El KPI rueda dígito a dígito cuando cambian las cifras
                child: OdometerText(value: value, style: AppTheme.figure(context, size: 19)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// Un barrido de brillo metálico único sobre la tarjeta: una banda de luz que cruza
// la tarjeta de izquierda a derecha y desaparece. Se apaga sola al terminar.
class _ShimmerSweep extends StatelessWidget {
  const _ShimmerSweep();

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final sheen = Colors.white.withValues(alpha: dark ? 0.20 : 0.45);

    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 1100),
      curve: const Interval(0.2, 1.0, curve: Curves.easeInOut),
      builder: (context, t, _) => t >= 1 ? const SizedBox.shrink() : CustomPaint(painter: _ShimmerPainter(progress: t, color: sheen)),
    );
  }
}

class _ShimmerPainter extends CustomPainter {
  final double progress;
  final Color color;

  _ShimmerPainter({required this.progress, required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    if (progress <= 0 || progress >= 1) return;

    // La banda mide casi la mitad del ancho y atraviesa la tarjeta entera
    final band = size.width * 0.45;
    final x = -band + progress * (size.width + 2 * band);
    final rect = Rect.fromLTWH(x, 0, band, size.height);
    canvas.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(
          colors: [Colors.transparent, color, Colors.transparent],
        ).createShader(rect),
    );
  }

  @override
  bool shouldRepaint(_ShimmerPainter old) => old.progress != progress || old.color != color;
}
