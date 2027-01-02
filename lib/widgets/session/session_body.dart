import 'package:flutter/material.dart';

import '../../models/training.dart';
import '../../theme/app_palette.dart';
import '../current_exercise_card.dart';
import '../exercise_media.dart';
import '../kit/kit.dart';
import '../set_table.dart';
import 'session_controller.dart';
import 'set_rows.dart';

// Lo de en medio del entreno: el ejercicio que se ve y sus series. Sin ejercicios, la invitación a
// añadir el primero
class SessionBody extends StatelessWidget {
  const SessionBody({
    super.key,
    required this.session,
    required this.readiness,
    required this.onOptions,
    required this.onSet,
    required this.onToggle,
    required this.onDelete,
    required this.onAddExercise,
    required this.onAddWarmup,
  });

  final SessionController session;
  // La pregunta de cómo viene, al empezar un entreno nuevo
  final Widget? readiness;
  final ValueChanged<ActiveExercise> onOptions;
  final void Function(SetRows rows, int index) onSet;
  final void Function(SetRows rows, int index) onToggle;
  final void Function(SetRows rows, int index) onDelete;
  final VoidCallback onAddExercise;
  // Se piden las series de calentamiento del ejercicio que se ve
  final ValueChanged<SetRows> onAddWarmup;

  @override
  Widget build(BuildContext context) {
    final viewed = session.viewed;
    final group = viewed?.supersetGroup;
    final target = session.target;

    return SingleChildScrollView(
      padding: const EdgeInsets.only(top: 8, bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // La pregunta de cómo viene, al empezar un entreno nuevo: va la primera porque sus
          // botones («Aplicar» y «Mantener mi plan») han de quedar por encima del panel de la
          // serie en pantallas pequeñas (#358)
          if (readiness != null)
            Padding(key: const ValueKey('readiness'), padding: const EdgeInsets.symmetric(horizontal: 14), child: readiness),
          if (viewed == null)
            _empty(context)
          else
            CurrentExerciseCard(
              key: ValueKey(viewed.exercise.id),
              exercise: viewed,
              partners: group == null ? const [] : [for (final e in session.exercises) if (e.supersetGroup == group && !identical(e, viewed)) e],
              onMedia: () => showExerciseMediaSheet(context, viewed),
              onOptions: () => onOptions(viewed),
            ),
          if (viewed != null)
            Padding(
              key: const ValueKey('sets'),
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: _table(session.rows.of(viewed), target == null || !identical(target.rows.exercise, viewed) ? null : target.index),
            ),
        ],
      ),
    );
  }

  Widget _table(SetRows rows, int? current) {
    return SetTable(
      rows: rows,
      current: current,
      onOpen: (i) => onSet(rows, i),
      onToggle: (i) => onToggle(rows, i),
      onDelete: (i) => onDelete(rows, i),
      onAdd: () => session.addSet(rows),
      onWarmup: () => onAddWarmup(rows),
      peek: true,
    );
  }

  Widget _empty(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 30, 14, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            header: true,
            child: Text('¿QUÉ VAS A HACER?', semanticsLabel: '¿Qué vas a hacer?', textAlign: TextAlign.center, style: displayStyle(context)),
          ),
          const SizedBox(height: 8),
          Text('Añade el primer ejercicio y apunta tus series.', textAlign: TextAlign.center, style: TextStyle(color: context.palette.inkMuted)),
          const SizedBox(height: 20),
          MetalButton(label: 'Añadir ejercicio', icon: Icons.add, kind: MetalButtonKind.gold, onPressed: onAddExercise),
        ],
      ),
    );
  }
}
