import 'package:flutter/material.dart';

import '../../models/body_muscles.dart';
import '../../models/progress.dart';
import '../../theme/app_palette.dart';
import '../../utils/exercise_groups.dart';
import '../../utils/month_weeks.dart';
import '../kit/kit.dart';
import 'group_thumb.dart';
import 'sparkline.dart';

// "Tus ejercicios": agrupados por músculo y con uno solo abierto, para que no sea una lista
// interminable. Con seis o menos salen todos seguidos; con más, la lupa busca
class ExerciseList extends StatefulWidget {
  final List<ProgressExercise> exercises;
  // Grupo muscular de cada ejercicio, por id
  final Map<String, String> categories;
  final Map<String, List<ExerciseTime>> history;
  // Mejor peso de cada ejercicio según el resumen, para lo que no esté en las sesiones cargadas
  final Map<String, num> records;
  final ValueChanged<ProgressExercise> onOpen;

  const ExerciseList({super.key, required this.exercises, required this.categories, required this.history, required this.records, required this.onOpen});

  @override
  State<ExerciseList> createState() => _ExerciseListState();
}

class _ExerciseListState extends State<ExerciseList> {
  static const _flat = 6;
  static const _perGroup = 5;

  // El grupo abierto; null es el del último ejercicio hecho y '' es ninguno
  String? _open;
  bool _all = false;
  bool _searching = false;
  String _query = '';
  int _shown = _flat;
  final _headers = {for (final key in groupNames.keys) key: GlobalKey()};

  // El grupo del ejercicio hecho más recientemente
  String _latest(Map<String, List<ProgressExercise>> groups) {
    DateTime? best;
    var group = groups.keys.first;
    for (final entry in groups.entries) {
      for (final exercise in entry.value) {
        final date = widget.history[exercise.id]?.last.session.startedAt;
        if (date != null && (best == null || date.isAfter(best))) {
          best = date;
          group = entry.key;
        }
      }
    }
    return group;
  }

  // Al abrir uno se cierra el otro: lo que se acaba de tocar se queda en su sitio, bajo el dedo
  void _toggle(String group, bool isOpen) {
    double? top() => (_headers[group]!.currentContext?.findRenderObject() as RenderBox?)?.localToGlobal(Offset.zero).dy;
    final before = top();
    setState(() {
      _open = isOpen ? '' : group;
      _all = false;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final after = mounted ? top() : null;
      if (before == null || after == null) return;
      final position = Scrollable.maybeOf(context)?.position;
      position?.jumpTo((position.pixels + after - before).clamp(position.minScrollExtent, position.maxScrollExtent));
    });
  }

  Widget _row(ProgressExercise exercise, {bool thumb = false, bool last = false}) {
    final trend = trendOf(widget.history[exercise.id]);
    final record = widget.records[exercise.id];
    final times = exercise.timesDone == 1 ? '1 vez' : '${exercise.timesDone} veces';

    var detail = times;
    if (trend != null) {
      final since = '${trend.first.day} ${shortMonth(trend.first.month)}';
      detail = trend.values.length == 1
          ? 'Una vez, el $since'
          : trend.change == 0
              ? 'Igual que el $since'
              : '${trend.change > 0 ? '+' : '−'}${formatWeight(trend.change.abs())} ${trend.unit} desde el $since';
    }
    final top = trend?.top ?? record?.toDouble();

    return KitRow(
      key: ValueKey('exercise-${exercise.id}'),
      leading: thumb ? GroupThumb(category: widget.categories[exercise.id] ?? 'OTHER') : null,
      title: exercise.displayName(),
      subtitle: detail,
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (trend != null) Sparkline(values: trend.values),
          if (top != null) ...[
            const SizedBox(width: 12),
            Text.rich(TextSpan(children: [
              TextSpan(text: formatWeight(top), style: displayStyle(context, size: 20)),
              TextSpan(text: ' ${trend?.unit ?? 'kg'}', style: TextStyle(fontSize: 13, color: context.palette.inkMuted)),
            ])),
          ],
        ],
      ),
      last: last,
      onTap: () => widget.onOpen(exercise),
    );
  }

  @override
  Widget build(BuildContext context) {
    final exercises = widget.exercises;
    final muted = context.palette.inkMuted;
    final searchable = exercises.length > _flat;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionTitle(
          'Tus ejercicios',
          trailing: searchable
              ? IconButton(
                  icon: Icon(_searching ? Icons.close_rounded : Icons.search_rounded),
                  tooltip: _searching ? 'Cerrar la búsqueda' : 'Buscar un ejercicio',
                  onPressed: () => setState(() {
                    _searching = !_searching;
                    _query = '';
                    _shown = _flat;
                  }),
                )
              : null,
        ),
        if (exercises.isEmpty) Text('Aún no has hecho ningún ejercicio.', style: TextStyle(color: muted)),
        if (!searchable)
          for (final exercise in exercises) _row(exercise, thumb: true, last: exercise == exercises.last)
        else if (_searching)
          ..._search()
        else
          ..._groups(),
      ],
    );
  }

  List<Widget> _search() {
    final query = foldText(_query);
    bool matches(ProgressExercise e) {
      final category = widget.categories[e.id] ?? 'OTHER';
      final muscles = bodyMuscles.values.where((m) => m.category == category).map((m) => m.name);
      return foldText('${e.displayName()} ${groupNames[category]} ${muscles.join(' ')}').contains(query);
    }

    final found = widget.exercises.where(matches).toList();
    return [
      TextField(
        key: const ValueKey('exercise-search'),
        autofocus: true,
        decoration: const InputDecoration(hintText: 'Nombre o músculo'),
        onChanged: (value) => setState(() {
          _query = value;
          _shown = _flat;
        }),
      ),
      const SizedBox(height: 8),
      if (found.isEmpty)
        Padding(padding: const EdgeInsets.symmetric(vertical: 20), child: Text('No has hecho ninguno con «${_query.trim()}».', textAlign: TextAlign.center)),
      for (final exercise in found.take(_shown)) _row(exercise, thumb: true),
      if (found.length > _shown) ...[
        const SizedBox(height: 12),
        MetalButton(label: 'Ver ${found.length - _shown > 8 ? 8 : found.length - _shown} más', onPressed: () => setState(() => _shown += 8)),
      ],
    ];
  }

  List<Widget> _groups() {
    final groups = groupExercises(widget.exercises, widget.categories);
    final open = _open ?? _latest(groups);

    return [
      for (final entry in groups.entries) ...[
        KeyedSubtree(key: _headers[entry.key], child: _header(entry.key, entry.value, open == entry.key)),
        if (open == entry.key)
          MetalSurface(
            metal: Metal.plain,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            margin: const EdgeInsets.only(bottom: 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final exercise in entry.value.take(_all ? entry.value.length : _perGroup)) _row(exercise),
                if (!_all && entry.value.length > _perGroup)
                  TextButton(onPressed: () => setState(() => _all = true), child: Text('Ver ${entry.value.length - _perGroup} más')),
              ],
            ),
          ),
      ],
    ];
  }

  Widget _header(String group, List<ProgressExercise> exercises, bool isOpen) {
    final up = exercises.where((e) => (trendOf(widget.history[e.id])?.change ?? 0) > 0).length;
    final count = exercises.length == 1 ? '1 ejercicio' : '${exercises.length} ejercicios';
    final summary = up == 0
        ? count
        : up == exercises.length
            ? (up == 1 ? '1 ejercicio, y sube' : 'Suben los $up')
            : 'Sube${up > 1 ? 'n' : ''} $up de ${exercises.length}';

    return Semantics(
      expanded: isOpen,
      child: KitRow(
        key: ValueKey('group-$group'),
        leading: GroupThumb(category: group),
        title: groupNames[group]!,
        subtitle: summary,
        trailing: Icon(isOpen ? Icons.expand_less_rounded : Icons.expand_more_rounded),
        onTap: () => _toggle(group, isOpen),
      ),
    );
  }
}
