import '../../models/progress.dart';
import '../../models/training.dart';
import 'set_rows.dart';

// Una serie concreta: las filas de su ejercicio y el número de la fila
typedef SetPlace = ({SetRows rows, int index});

// Las filas de todos los ejercicios del entreno. Se crean cuando hacen falta y se guardan aquí,
// para que lo escrito no se pierda al cambiar de ejercicio
class SessionRows {
  final Map<ActiveExercise, SetRows> _rows = Map.identity();
  // Las que ya no valen: se liberan al final, que alguna casilla puede seguir en pantalla
  final List<SetRows> _old = [];
  // Lo de la última vez de cada ejercicio, por su id
  Map<String, List<SessionSet>> _lastTime = const {};

  SetRows of(ActiveExercise exercise) => _rows.putIfAbsent(exercise, () => SetRows(exercise, lastSets: _lastTime[exercise.exercise.id]));

  set lastTime(Map<String, List<SessionSet>> value) {
    _lastTime = value;
    for (final rows in _rows.values) {
      rows.lastSets = value[rows.exercise.exercise.id];
    }
  }

  // Vuelve a montar las filas a partir de cada ejercicio (cambian las series previstas)
  void reset() {
    _old.addAll(_rows.values);
    _rows.clear();
  }

  void dispose() {
    for (final rows in [..._rows.values, ..._old]) {
      rows.dispose();
    }
  }
}

// La serie que toca mirando desde un ejercicio: la suya o, en una superserie, la del que vaya más
// atrasado. Si ya está, se sigue por los de detrás y se vuelve a empezar. Es null si no queda ninguna
SetPlace? nextSet(List<SetRows> all, int from) {
  for (var k = 0; k < all.length; k++) {
    final i = (from + k) % all.length;
    final group = all[i].exercise.supersetGroup;

    // Los de la misma superserie van seguidos
    var start = i;
    var end = i + 1;
    while (group != null && start > 0 && all[start - 1].exercise.supersetGroup == group) {
      start--;
    }
    while (group != null && end < all.length && all[end].exercise.supersetGroup == group) {
      end++;
    }

    SetPlace? best;
    for (final rows in all.sublist(start, end)) {
      final index = rows.firstPending;
      if (index >= 0 && (best == null || index < best.index)) best = (rows: rows, index: index);
    }
    if (best != null) return best;
  }
  return null;
}
