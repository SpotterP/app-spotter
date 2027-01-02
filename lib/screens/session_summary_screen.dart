import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/achievements.dart';
import '../models/body_muscles.dart';
import '../models/period_muscles.dart';
import '../models/progress.dart';
import '../models/soreness.dart';
import '../models/training.dart';
import '../providers/auth_provider.dart';
import '../services/session_photo_picker.dart';
import '../services/usage_tracker.dart';
import '../theme/app_palette.dart';
import '../utils/dumbbell_load.dart';
import '../widgets/body_figure.dart';
import '../widgets/finish/choice_pill.dart';
import '../widgets/finish/finish_celebration.dart';
import '../widgets/finish/finish_pet.dart';
import '../widgets/finish/lifted_list.dart';
import '../widgets/finish/rating_picker.dart';
import '../widgets/finish/record_card.dart';
import '../widgets/finish/soreness_picker.dart';
import '../widgets/finish/summary_header.dart';
import '../widgets/kit/kit.dart';
import '../widgets/session_detail_stats.dart';
import '../widgets/session_photos.dart';

// Lo que el usuario apunta al terminar: una nota, de 1 a 5, dónde entrenó y las molestias por grupo. Todo es opcional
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

// El final del entreno al pulsar Finalizar. Devuelve lo apuntado, o null si el usuario vuelve atrás.
// Sube desde abajo: primero la mancuerna que se carga y después el resumen
Future<SessionSummary?> showSessionSummary(
  BuildContext context, {
  required DateTime startedAt,
  required List<ActiveExercise> exercises,
  String? recordText,
  String? achievementText,
  String? routineName,
  NewRecord? record,
  num? previousBest,
  num? previousVolume,
}) {
  final duration = reducedMotion(context) ? Duration.zero : const Duration(milliseconds: 360);
  return Navigator.of(context).push<SessionSummary>(
    PageRouteBuilder(
      transitionDuration: duration,
      reverseTransitionDuration: duration,
      transitionsBuilder: (_, animation, __, child) => SlideTransition(
        position: animation.drive(Tween(begin: const Offset(0, 1), end: Offset.zero).chain(CurveTween(curve: Curves.easeOutCubic))),
        child: child,
      ),
      pageBuilder: (_, __, ___) => SessionSummaryScreen(
        startedAt: startedAt,
        exercises: exercises,
        recordText: recordText,
        achievementText: achievementText,
        routineName: routineName,
        record: record,
        previousBest: previousBest,
        previousVolume: previousVolume,
      ),
    ),
  );
}

// La pantalla de oro y, después, el resumen: récord, logro, lo levantado, músculos trabajados,
// valoración, molestias, nota y el botón Guardar entreno
class SessionSummaryScreen extends StatefulWidget {
  final DateTime startedAt;
  final List<ActiveExercise> exercises;
  final String? recordText;
  final String? achievementText;
  // Lo que se sabe de más: la rutina, el récord con su marca anterior y los kilos de la última vez
  final String? routineName;
  final NewRecord? record;
  final num? previousBest;
  final num? previousVolume;

  const SessionSummaryScreen({
    super.key,
    required this.startedAt,
    required this.exercises,
    this.recordText,
    this.achievementText,
    this.routineName,
    this.record,
    this.previousBest,
    this.previousVolume,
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
  bool _celebrating = true;
  FinishPet _pet = defaultFinishPet;
  late final DumbbellLoad _load = DumbbellLoad.fromActive(widget.exercises);
  late final int _minutes;

  @override
  void initState() {
    super.initState();
    UsageTracker.instance.screen('Resumen del entreno');
    final diff = DateTime.now().difference(widget.startedAt).inMinutes;
    _minutes = diff < 1 ? 1 : diff;
    _loadPet();
  }

  Future<void> _loadPet() async {
    final userId = context.read<AuthProvider?>()?.user?.id;
    if (userId == null) return;
    final pet = await loadFinishPet(userId);
    if (mounted) setState(() => _pet = pet);
  }

  @override
  void dispose() {
    _noteController.dispose();
    _locationController.dispose();
    super.dispose();
  }

  List<String> get _workedMuscles {
    final seen = <String>{};
    final list = <String>[];
    for (final ex in widget.exercises) {
      if (ex.sets.isEmpty) continue;
      final category = ex.exercise.category;
      final label = muscleName(ex.exercise.muscle) ?? categoryNames[category] ?? category;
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
    if (_celebrating) {
      return FinishCelebration(load: _load, minutes: _minutes, pet: _pet, onDone: () => setState(() => _celebrating = false));
    }

    final palette = context.palette;

    return Scaffold(
      backgroundColor: palette.bg,
      body: ListView(
        padding: EdgeInsets.zero,
        children: [
          SummaryHeader(
            load: _load,
            minutes: _minutes,
            routineName: widget.routineName,
            pet: _pet,
            onBack: () => Navigator.of(context).pop(),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: _sections(context)),
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: MetalButton(label: 'Guardar entreno', kind: MetalButtonKind.gold, height: 56, onPressed: _save),
        ),
      ),
    );
  }

  List<Widget> _sections(BuildContext context) {
    final muted = TextStyle(color: context.palette.inkMuted);
    final muscles = _workedMuscles;
    final record = widget.record;
    final previous = widget.previousVolume;
    String kilos(num value) => formatWeight(value).replaceAll('.', ',');

    return [
      if (record != null)
        RecordCard(
          title: 'Récord en ${record.name}',
          detail: '${kilos(record.weight)} kg × ${record.reps}.'
              '${widget.previousBest == null ? '' : ' Antes, ${kilos(widget.previousBest!)} kg.'}',
          coin: kilos(record.weight),
        )
      else if (widget.recordText != null)
        RecordCard(title: 'Nuevo récord', detail: widget.recordText!),
      if (widget.achievementText != null)
        RecordCard(title: 'Nuevo logro', detail: widget.achievementText!, icon: Icons.military_tech),
      const SectionTitle('Lo que has levantado'),
      LiftedList(load: _load),
      if (previous != null) Padding(padding: const EdgeInsets.fromLTRB(4, 10, 4, 0), child: Text(_comparison(previous), style: muted)),
      if (muscles.isNotEmpty) ...[
        const SectionTitle('Has trabajado'),
        ExcludeSemantics(
          child: BodyFigure(
            levels: muscleLevels(TrainingProgress(widget.exercises).levelByCategory),
            maxWidth: 90,
            showLabels: false,
          ),
        ),
        const SizedBox(height: 8),
        Text(muscles.join(', '), textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w700)),
      ],
      const SectionTitle('¿Qué tal ha ido?'),
      RatingPicker(value: _rating, pet: _pet, onChanged: (value) => setState(() => _rating = value)),
      const SectionTitle('¿Te molesta algo?'),
      SorenessPicker(levels: _soreness, onChanged: (category, level) => setState(() => _soreness[category] = level)),
      const SectionTitle('Una nota'),
      TextField(
        key: const ValueKey('session-note-input'),
        controller: _noteController,
        maxLength: 500,
        minLines: 2,
        maxLines: 4,
        decoration: const InputDecoration(hintText: 'Por ejemplo: subir la prensa la próxima vez', border: OutlineInputBorder()),
      ),
      const SectionTitle('¿Dónde has entrenado?'),
      Wrap(
        spacing: 6,
        runSpacing: 6,
        children: [
          for (final preset in sessionLocationSuggestions) _locationPill(preset),
        ],
      ),
      const SizedBox(height: 10),
      TextField(
        key: const ValueKey('session-location-input'),
        controller: _locationController,
        maxLength: 120,
        onChanged: (_) => setState(() {}),
        decoration: const InputDecoration(
          labelText: 'Lugar',
          hintText: 'Por ejemplo: la ruta del río',
          prefixIcon: Icon(Icons.place_outlined),
          border: OutlineInputBorder(),
        ),
      ),
      Text('Todo es opcional. Sin conexión se queda en el móvil y se sube después.', style: muted.copyWith(fontSize: 14)),
    ];
  }

  // Tocar la sugerencia elegida la quita
  Widget _locationPill(String preset) {
    final selected = _locationController.text.trim().toLowerCase() == preset.toLowerCase();
    return ChoicePill(
      label: preset,
      selected: selected,
      onTap: () => setState(() => _locationController.text = selected ? '' : preset),
    );
  }

  String _comparison(num previous) {
    final difference = _load.totalKg - previous;
    if (difference == 0) return 'Lo mismo que la última vez';
    return '${formatThousands(difference.abs())} kg ${difference > 0 ? 'más' : 'menos'} que la última vez';
  }
}

// La pantalla que sale después de guardar el entreno: lo que ha conseguido (récords y logros, si los
// hubo), la foto del entreno y «Genial» para cerrar. Van dentro de tarjetas, como en el resumen, y no
// en dos diálogos seguidos (#354). La foto se pone aquí, con el entreno recién guardado, sin tener que
// buscarlo luego en el historial (#376)
Future<void> showSessionSaved(
  BuildContext context, {
  required String? sessionId,
  required List<NewRecord> records,
  required List<NewAchievement> achievements,
  SessionPhotoPicker? pick,
}) {
  return Navigator.of(context).push(
    MaterialPageRoute(builder: (_) => SessionSavedScreen(sessionId: sessionId, records: records, achievements: achievements, pick: pick)),
  );
}

class SessionSavedScreen extends StatelessWidget {
  // El entrenamiento guardado, que es el que recibe la foto. Si la API no manda el id, no hay fotos
  final String? sessionId;
  final List<NewRecord> records;
  final List<NewAchievement> achievements;
  // Cómo se elige la foto. Por defecto, la cámara o la galería del móvil; los tests ponen la suya
  final SessionPhotoPicker? pick;

  const SessionSavedScreen({super.key, this.sessionId, this.records = const [], this.achievements = const [], this.pick});

  bool get _hasMarks => records.isNotEmpty || achievements.isNotEmpty;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    String kilos(num value) => formatWeight(value).replaceAll('.', ',');

    return Scaffold(
      backgroundColor: palette.bg,
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 24, 16, 16),
          children: [
            Semantics(header: true, child: Text(_hasMarks ? 'Lo que has conseguido hoy' : 'Entreno guardado', style: displayStyle(context, size: 28))),
            const SizedBox(height: 16),
            for (final r in records)
              RecordCard(
                title: 'Récord en ${r.name}',
                detail: '${kilos(r.weight)} kg × ${r.reps}',
                coin: kilos(r.weight),
              ),
            for (final a in achievements)
              RecordCard(title: 'Nuevo logro', detail: '${kilos(a.weight)} kg en ${a.name}', icon: Icons.military_tech),
            if (!_hasMarks)
              Text('Ya está guardado. Puedes añadirle una foto del entreno.', style: TextStyle(color: palette.inkMuted)),
            if (sessionId != null) ...[
              const SizedBox(height: 8),
              SessionPhotos(sessionId: sessionId!, pick: pick ?? pickSessionPhoto),
            ],
            const SizedBox(height: 8),
            MetalButton(label: 'Genial', kind: MetalButtonKind.gold, height: 56, onPressed: () => Navigator.of(context).pop()),
          ],
        ),
      ),
    );
  }
}
