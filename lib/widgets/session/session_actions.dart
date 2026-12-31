import 'package:flutter/material.dart';

import '../load/load_sheet.dart';
import 'session_controller.dart';
import 'session_rows.dart';
import 'set_rows.dart';
import 'set_sheet.dart';

// La hoja de una serie: tipo, esfuerzo y, si no es la que toca, su peso y repeticiones
Future<void> openSetSheet(BuildContext context, SessionController session, SetRows rows, int index, {required VoidCallback onDelete}) async {
  session.hideKeypad();
  final target = session.target;
  final inConsole = target != null && identical(target.rows, rows) && target.index == index;
  final action = await showSetSheet(context, rows: rows, index: index, onChanged: session.changed, figures: !inConsole);
  if (!context.mounted) return;

  switch (action) {
    case SetSheetAction.editWeight || SetSheetAction.editReps:
      session.edit((rows: rows, index: index), action == SetSheetAction.editWeight);
    case SetSheetAction.delete:
      onDelete();
    case null:
  }
}

// La hoja de lo que hay que cargar para una serie
Future<void> openLoadSheet(BuildContext context, SessionController session, SetPlace place) async {
  final lastHeight = session.lastHeight[place.rows.exercise.exercise.id];
  await showLoadSheet(context, rows: place.rows, index: place.index, memory: session.memory, onChanged: session.changed, lastHeight: lastHeight);
  // Cambiar de barra no toca las series, pero sí lo que se enseña
  if (context.mounted) session.changed();
}
