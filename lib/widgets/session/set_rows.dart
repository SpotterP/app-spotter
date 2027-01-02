import 'package:flutter/material.dart';

import '../../models/progress.dart';
import '../../models/training.dart';
import '../../utils/equipment.dart';
import '../../utils/warmup.dart';
import '../../utils/weight_load.dart';

// Una fila de series: lo escrito en sus casillas, el tipo y, si ya está hecha, la serie
class SetRow {
  final TextEditingController weight;
  final TextEditingController reps;
  String type;
  int? rpe;
  // Nota de la serie: es donde acaba lo que se dicta desde el reloj
  String? note;
  ActiveSet? saved;

  SetRow({this.saved})
      : weight = TextEditingController(text: saved == null ? '' : kilos(saved.weight)),
        reps = TextEditingController(text: saved?.reps.toString() ?? ''),
        type = saved?.type ?? 'NORMAL',
        rpe = saved?.rpe,
        note = saved?.note;

  // Una fila vacía con el peso ya puesto: la del calentamiento que propone la app. Las repeticiones
  // se quedan sin escribir y salen en gris, como en cualquier fila nueva
  SetRow.blank({String weight = '', this.type = 'NORMAL'})
      : weight = TextEditingController(text: weight),
        reps = TextEditingController(),
        saved = null;

  SetRow.from(TableRowData data)
      : weight = TextEditingController(text: data.weight),
        reps = TextEditingController(text: data.reps),
        type = data.type,
        rpe = data.rpe,
        note = data.note,
        saved = data.saved;

  bool get done => saved != null;

  TableRowData get data => (weight: weight.text, reps: reps.text, type: type, rpe: rpe, note: note, saved: saved);

  void dispose() {
    weight.dispose();
    reps.dispose();
  }
}

// Las series de un ejercicio mientras se entrena. Solo cuentan (y se guardan) las marcadas:
// son las que quedan en exercise.sets. Una casilla vacía vale lo que se enseña en gris.
class SetRows {
  final ActiveExercise exercise;
  // Las series de la última vez. Es null si no hay
  List<SessionSet>? lastSets;
  final List<SetRow> rows = [];
  // Filas quitadas: sus casillas se liberan al final, que alguna puede seguir en pantalla
  final List<SetRow> _removed = [];

  SetRows(this.exercise, {this.lastSets}) {
    // Al volver a un entreno minimizado, las filas salen como se dejaron
    final kept = exercise.tableRows;
    if (kept != null) {
      rows.addAll([for (final data in kept) SetRow.from(data)]);
      return;
    }
    // Primero las ya hechas (al continuar un borrador) y después filas vacías hasta las previstas
    rows.addAll([for (final set in exercise.sets) SetRow(saved: set)]);
    final planned = exercise.plannedSets ?? 1;
    while (rows.length < planned) {
      rows.add(SetRow());
    }
  }

  void dispose() {
    for (final row in [...rows, ..._removed]) {
      row.dispose();
    }
  }

  // La primera fila sin hacer, o -1 si están todas
  int get firstPending => rows.indexWhere((row) => !row.done);

  int get doneCount => rows.where((row) => row.done).length;

  SessionSet? previous(int i) {
    final last = lastSets;
    return last != null && i < last.length ? last[i] : null;
  }

  static double? parseWeight(String text) {
    final weight = double.tryParse(text.trim().replaceAll(',', '.'));
    return weight == null || weight < 0 ? null : weight;
  }

  static int? parseReps(String text) {
    final reps = int.tryParse(text.trim());
    return reps == null || reps < 1 ? null : reps;
  }

  // El último peso escrito en una fila de arriba (la más cercana con kg anotado).
  // Es la base del ±2,5 del teclado en una casilla vacía; lo de la última vez no cuenta
  double? lastWeightBefore(int i) {
    for (var j = i - 1; j >= 0; j--) {
      final weight = parseWeight(rows[j].weight.text);
      if (weight != null) return weight;
    }
    return null;
  }

  // El peso en gris de una fila: el de la última vez o, si no hay, el de la fila de arriba.
  // Con peso corporal o por tiempo no hace falta peso: vale 0
  double? weightHint(int i) {
    final saved = rows[i].saved;
    if (saved != null) return saved.weight;
    final last = previous(i);
    if (last != null) return last.weight.toDouble();
    final above = i == 0 ? null : parseWeight(rows[i - 1].weight.text) ?? weightHint(i - 1);
    return above ?? (_needsNoWeight ? 0 : null);
  }

  bool get _needsNoWeight => equipmentOf(exercise.exercise) == Equipment.bodyweight || timeUnitOf(exercise.exercise) != null;

  // Las repeticiones en gris: las de la última vez, las previstas o las de la fila de arriba
  int? repsHint(int i) {
    final saved = rows[i].saved;
    if (saved != null) return saved.reps;
    final hint = previous(i)?.reps ?? exercise.plannedReps;
    if (hint != null) return hint;
    if (i == 0) return null;
    return parseReps(rows[i - 1].reps.text) ?? repsHint(i - 1);
  }

  // El peso y las repeticiones que valen ahora en una fila: lo escrito o lo que sale en gris
  double? weight(int i) => rows[i].weight.text.trim().isEmpty ? weightHint(i) : parseWeight(rows[i].weight.text);

  int? reps(int i) => rows[i].reps.text.trim().isEmpty ? repsHint(i) : parseReps(rows[i].reps.text);

  // La serie que sale de una fila. Es null si falta un dato o no vale
  ActiveSet? read(int i) {
    final weight = this.weight(i);
    final reps = this.reps(i);
    if (weight == null || reps == null) return null;
    return ActiveSet(reps: reps, weight: weight, type: rows[i].type, rpe: rows[i].rpe, note: cleanSetNote(rows[i].note));
  }

  // Marca la serie. Es false si le falta un dato
  bool mark(int i) {
    final set = read(i);
    if (set == null) return false;

    final row = rows[i];
    row.saved = set;
    // Si se ha usado lo que salía en gris, queda escrito en la casilla
    row.weight.text = kilos(set.weight);
    row.reps.text = set.reps.toString();
    _sync();
    return true;
  }

  void unmark(int i) {
    rows[i].saved = null;
    _sync();
  }

  // Al escribir en una fila ya marcada se corrige la serie. Si lo escrito no vale, se queda la anterior.
  // Devuelve true si ha cambiado una serie hecha
  bool typed(int i) {
    final row = rows[i];
    final changed = row.done ? read(i) : null;
    if (changed != null) row.saved = changed;
    _sync();
    return changed != null;
  }

  // El − y + del peso: la siguiente mancuerna, un disco por lado o 2,5 kg más
  void stepWeight(int i, int direction) {
    rows[i].weight.text = kilos(nextWeight(equipmentOf(exercise.exercise), weight(i), direction));
    typed(i);
  }

  void stepReps(int i, int delta) {
    final next = (reps(i) ?? 0) + delta;
    rows[i].reps.text = '${next < 1 ? 1 : next}';
    typed(i);
  }

  void setType(int i, String type) {
    rows[i].type = type;
    _retag(i);
  }

  // Elegir el esfuerzo que ya estaba lo quita
  void setRpe(int i, int rpe) {
    rows[i].rpe = rows[i].rpe == rpe ? null : rpe;
    _retag(i);
  }

  // Una serie hecha se rehace con su tipo y su esfuerzo nuevos
  void _retag(int i) {
    final row = rows[i];
    final saved = row.saved;
    if (saved != null) row.saved = ActiveSet(reps: saved.reps, weight: saved.weight, type: row.type, rpe: row.rpe, note: saved.note);
    _sync();
  }

  // Añade una serie al final. Si el ejercicio tenía series previstas, también cuentan una más
  void add() {
    rows.add(SetRow());
    _planned();
  }

  // Series de calentamiento que ya tiene: las haya propuesto la app o las haya puesto Marta a mano
  bool get hasWarmup => rows.any((row) => row.type == 'WARMUP');

  // El peso de la primera serie de trabajo, que es de donde salen las dos del calentamiento.
  // Es null si aún no tiene peso (ni escrito ni el de la última vez)
  double? get workingWeight {
    final i = rows.indexWhere((row) => row.type != 'WARMUP');
    return i < 0 ? null : weight(i);
  }

  // Si se le puede proponer calentamiento: hay peso de trabajo y no lo tiene ya
  bool get canAddWarmup {
    if (hasWarmup) return false;
    final working = workingWeight;
    return working != null && working > 0;
  }

  // Los pesos que pondría el calentamiento ahora mismo. Vacío si no se puede proponer
  List<double> get warmupPreview => canAddWarmup ? warmupWeights(workingWeight!) : const [];

  // Pone delante las dos series de calentamiento que propone la app y devuelve sus pesos
  // (vacío si no se puede). Las series de trabajo no cambian
  List<double> addWarmup() {
    if (!canAddWarmup) return const [];
    final weights = warmupWeights(workingWeight!);
    for (var i = 0; i < weights.length; i++) {
      rows.insert(i, SetRow.blank(weight: kilos(weights[i]), type: 'WARMUP'));
    }
    _planned();
    return weights;
  }

  // Quita una fila y devuelve cómo estaba, para poder deshacerlo
  TableRowData removeAt(int i) {
    final row = rows.removeAt(i);
    _removed.add(row);
    _planned();
    return row.data;
  }

  // Devuelve una fila borrada a su sitio, tal como estaba
  void insert(int i, TableRowData data) {
    rows.insert(i.clamp(0, rows.length), SetRow.from(data));
    _planned();
  }

  void _planned() {
    // Las previstas son las de trabajo: el calentamiento no cambia lo que toca hacer
    if (exercise.plannedSets != null) exercise.plannedSets = rows.where((row) => row.type != 'WARMUP').length;
    _sync();
  }

  // Deja en el ejercicio las series marcadas, en el orden de las filas, y guarda cómo están para volver
  void _sync() {
    exercise.sets
      ..clear()
      ..addAll([for (final row in rows) if (row.saved != null) row.saved!]);
    exercise.tableRows = [for (final row in rows) row.data];
  }
}
