import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/progress.dart';
import '../models/soreness.dart';
import '../models/training.dart';
import '../providers/auth_provider.dart';
import '../services/http_client.dart';
import '../services/share_service.dart';
import '../services/usage_tracker.dart';
import '../services/workout_service.dart';
import '../theme/app_palette.dart';
import '../utils/session_stats.dart';
import '../widgets/finish/finish_pet.dart';
import '../widgets/finish/rating_picker.dart';
import '../widgets/finish/record_card.dart';
import '../widgets/kit/kit.dart';
import '../widgets/mascot_art.dart';
import '../widgets/chrome_scaffold.dart';
import '../widgets/session_detail_exercise.dart';
import '../widgets/session_detail_stats.dart';
import '../widgets/session_photos.dart';
import '../widgets/session_tracks.dart';
import 'start_session.dart';
import 'training_session_screen.dart';

// Detalle de un entrenamiento: sus ejercicios con las series que se hicieron.
// Recibe el entrenamiento ya cargado, porque la lista de la API ya trae los ejercicios y las series.
class SessionDetailScreen extends StatefulWidget {
  final TrainingSession session;
  final String routineName;
  // Los entrenamientos ya cargados, para comparar con la última vez de la misma rutina
  final List<TrainingSession> allSessions;
  // Cómo se abre el menú de compartir con el enlace. Por defecto el del móvil; los tests ponen el suyo
  final LinkSharer linkSharer;
  // Se llama con el nuevo estado justo después de compartir o dejar de compartir (no si falla ni si se
  // cancela), para que quien abrió el detalle lo recuerde al volver a abrirlo
  final ValueChanged<bool>? onSharedChanged;

  const SessionDetailScreen(
      {super.key,
      required this.session,
      required this.routineName,
      this.allSessions = const [],
      this.linkSharer = shareLinkWithPhone,
      this.onSharedChanged});

  @override
  State<SessionDetailScreen> createState() => _SessionDetailScreenState();
}

class _SessionDetailScreenState extends State<SessionDetailScreen> {
  TrainingSession get session => widget.session;

  // Empieza con lo que dice la API ("shared"), así un entrenamiento ya compartido se abre con
  // Dejar de compartir aunque se haya reiniciado la app. Luego cambia con lo que se hace en esta pantalla
  late bool _shared = widget.session.shared;
  bool _busy = false;
  // La mascota que pone la cara de cómo le fue
  FinishPet _pet = defaultFinishPet;

  @override
  void initState() {
    super.initState();
    UsageTracker.instance.screen('Detalle del entreno');
    _loadPet();
  }

  Future<void> _loadPet() async {
    final userId = context.read<AuthProvider?>()?.user?.id;
    if (userId == null || session.rating == null) return;
    final pet = await loadFinishPet(userId);
    if (mounted) setState(() => _pet = pet);
  }

  void _say(String message) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));

  Future<void> _share() async {
    final auth = context.read<AuthProvider>();
    setState(() => _busy = true);
    try {
      final result = await ShareService.shareLink(auth, session.id, sharer: widget.linkSharer);
      widget.onSharedChanged?.call(true);
      if (mounted) setState(() => _shared = true);
      // Sin menú de compartir del sistema (p. ej. en la build web) el enlace se copia al
      // portapapeles: se le enseña en pantalla y se le avisa (#357)
      if (result.copied && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: SelectableText('Enlace copiado al portapapeles: ${result.link}')));
      }
    } on ApiException catch (e) {
      if (mounted) _say('No se ha podido compartir: ${e.message}');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _unshare() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Dejar de compartir'),
        content: const Text('El enlace que mandaste dejará de funcionar.'),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(false), child: const Text('Cancelar')),
          TextButton(onPressed: () => Navigator.of(context).pop(true), child: const Text('Dejar de compartir')),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    final auth = context.read<AuthProvider>();
    setState(() => _busy = true);
    try {
      await ShareService.unshare(auth, session.id);
      widget.onSharedChanged?.call(false);
      if (!mounted) return;
      setState(() => _shared = false);
      _say('Has dejado de compartir este entrenamiento');
    } on ApiException catch (e) {
      if (mounted) _say('No se ha podido dejar de compartir: ${e.message}');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  // El menú «⋯»: repetir el entreno, compartirlo con un enlace o dejar de compartirlo
  Future<void> _options() async {
    final share = _shared;
    final choice = await showKitSheet<String>(
      context,
      title: 'Este entreno',
      builder: (sheet) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          KitRow(
            key: const ValueKey('repeat-session'),
            leading: const Icon(Icons.replay),
            title: 'Repetir este entreno',
            subtitle: 'Los mismos ejercicios y series, vacíos para apuntar',
            onTap: () => Navigator.of(sheet).pop('repeat'),
          ),
          KitRow(
            leading: Icon(share ? Icons.link_off : Icons.share),
            title: share ? 'Dejar de compartir' : 'Compartir con un enlace',
            subtitle: share ? 'El enlace que mandaste dejará de funcionar' : 'Lo ve quien tenga el enlace, sin tu nota ni tus fotos',
            last: true,
            onTap: () => Navigator.of(sheet).pop('share'),
          ),
        ],
      ),
    );
    if (choice == null || !mounted) return;
    if (choice == 'repeat') return _repeat();
    await (_shared ? _unshare() : _share());
  }

  // Repetir este entreno: los mismos ejercicios, con sus series de trabajo previstas y vacíos de series
  // hechas. Se piden al catálogo, así que el ejercicio que ya no existe no se puede poner: se avisa
  Future<void> _repeat() async {
    final auth = context.read<AuthProvider>();
    setState(() => _busy = true);

    final ({List<ActiveExercise> exercises, List<String> missing}) repeat;
    try {
      repeat = await WorkoutService.repeatSession(auth, session);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      _say('No se ha podido repetir: ${e.message}');
      return;
    }
    if (!mounted) return;
    setState(() => _busy = false);

    if (repeat.exercises.isEmpty) return _say('Este entreno no tiene ejercicios que se puedan repetir');
    // Con un entreno a medias se pregunta antes qué hacer con él
    if (!await confirmFreeToStart(context) || !mounted) return;

    // El aviso de lo que no se ha podido poner se lee al empezar: viaja a la pantalla del entreno
    final names = repeat.missing.join(', ');
    if (names.isNotEmpty) {
      _say(repeat.missing.length == 1 ? 'No se ha podido añadir $names: ya no está en el catálogo' : 'No se han podido añadir $names: ya no están en el catálogo');
    }
    await Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => TrainingSessionScreen(
        repeat: RepeatWorkout(exercises: repeat.exercises, routineId: session.workoutId, routineName: widget.routineName),
      ),
    ));
  }

  // El mejor peso de ese ejercicio en los entrenos anteriores. null si no se sabe
  num? _previousBest(SessionExercise exercise) {
    num? best;
    for (final other in widget.allSessions) {
      if (!other.startedAt.isBefore(session.startedAt)) continue;
      for (final e in other.exercises.where((e) => e.id == exercise.id)) {
        for (final set in e.sets.where((s) => s.type != 'WARMUP')) {
          if (best == null || set.weight > best) best = set.weight;
        }
      }
    }
    return best;
  }

  // Una tarjeta por cada ejercicio con récord, con su mejor serie de récord
  List<Widget> _records() {
    final cards = <Widget>[];
    for (final exercise in session.exercises) {
      final records = exercise.sets.where((s) => s.isRecord).toList();
      if (records.isEmpty) continue;
      final best = records.reduce((a, b) => b.weight > a.weight ? b : a);
      final before = _previousBest(exercise);
      cards.add(RecordCard(
        title: 'Récord en ${exercise.displayName()}',
        detail: before != null && before < best.weight
            ? 'Antes, ${formatThousands(before)} kg.'
            : 'Tu mejor marca hasta ese día.',
        coin: formatThousands(best.weight),
      ));
    }
    return cards;
  }

  // La cara que eligió, la nota y lo que le molestaba. Solo lo que haya
  List<Widget> _howItWent(BuildContext context) {
    final rating = session.rating;
    final note = session.note;
    final soreness = sortedSoreness(session.soreness);
    if (rating == null && note == null && soreness.isEmpty) return const [];
    final muted = TextStyle(color: context.palette.inkMuted);
    final hasFace = rating != null && rating >= 1 && rating <= ratingNames.length;

    return [
      const SectionTitle('Cómo te fue'),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (hasFace) ...[
              ExcludeSemantics(child: MascotFace(species: _pet.species, stage: _pet.stage, mood: rating, size: 56)),
              const SizedBox(width: 12),
            ],
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (hasFace) Text(ratingNames[rating - 1], style: const TextStyle(fontWeight: FontWeight.w700)),
                  if (note != null) Text(note),
                  if (soreness.isNotEmpty)
                    Text(
                      'Te molestaba: ${soreness.map((s) => '${sorenessGroupName(s.category).toLowerCase()}, ${s.level} de $maxSorenessLevel').join('; ')}.',
                      style: muted,
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    // Sin la lista de entrenos no se sabe si es la primera vez
    final comparison = widget.allSessions.isEmpty ? null : comparisonText(session, widget.allSessions);
    final muted = TextStyle(fontSize: 14, color: context.palette.inkMuted);
    // Sin AuthProvider (el detalle pintado suelto, como en algunos tests) no hay nada que compartir
    final canShare = context.read<AuthProvider?>() != null;

    return ChromeScaffold(
      appBar: AppBar(
        title: Text(widget.routineName.toUpperCase(), semanticsLabel: widget.routineName, style: displayStyle(context, size: 24)),
        actions: [
          if (canShare)
            IconButton(
              tooltip: 'Opciones del entreno',
              icon: const Icon(Icons.more_horiz),
              onPressed: _busy ? null : _options,
            ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
        children: [
          Wrap(
            spacing: 10,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(sessionDateLine(session), style: muted),
              if (session.location != null)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.place_outlined, size: 16, color: context.palette.inkMuted),
                    const SizedBox(width: 4),
                    Flexible(child: Text(session.location!, style: muted)),
                  ],
                ),
            ],
          ),
          const SizedBox(height: 12),
          SessionDetailStats(session: session),
          // La frase de comparación trae los decimales con punto: aquí van con coma
          if (comparison != null)
            Text(comparison.replaceAll('.', ','), textAlign: TextAlign.center, style: muted),
          const SizedBox(height: 14),
          ..._records(),
          const SectionTitle('Lo que hiciste'),
          SessionDetailExercises(session: session),
          ..._howItWent(context),
          // Las canciones que sonaron, si el entrenamiento tiene
          if (session.tracks.isNotEmpty) SessionTracks(tracks: session.tracks),
          // Las fotos del entrenamiento
          SessionPhotos(sessionId: session.id),
        ],
      ),
    );
  }
}
