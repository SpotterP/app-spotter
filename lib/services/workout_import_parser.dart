import 'dart:convert';

import '../models/workout.dart';

// Lee archivos de entrenamiento en formatos ajenos a Spotter (tarjeta #261, S2):
// - CSV/TSV separado por coma, punto y coma o tabulación (export de Hevy, de Strong, el CSV de
//   Spotter y cualquier CSV genérico con cabeceras en español, inglés o catalán), con campos
//   entre comillas RFC-4180 y comillas escapadas.
// - JSON de otras apps: una lista de entrenamientos o un objeto con la clave workouts/sessions.
// El JSON de Spotter (el del export) NO pasa por aquí: ImportService lo manda tal cual.
//
// Los ejercicios se devuelven con su nombre tal cual viene del archivo; ImportService los
// empareja con el catálogo con matchExerciseId().

// Un archivo que no se puede leer: el mensaje es claro y va al usuario
class ImportParseException implements Exception {
  final String message;

  ImportParseException(this.message);

  @override
  String toString() => message;
}

// Una serie ya normalizada a lo que acepta POST /users/me/import
class ParsedSet {
  final int reps;
  final double weight;
  final int? rpe;
  final String? note;
  // NORMAL, WARMUP, FAILURE o DROPSET (los que valida el backend)
  final String? type;

  ParsedSet({required this.reps, required this.weight, this.rpe, this.note, this.type});
}

// Un ejercicio dentro de un entrenamiento, con sus series
class ParsedExercise {
  // El nombre tal cual viene del archivo (Hevy: exercise_title, Strong: Exercise Name...)
  final String name;
  final int? supersetGroup;
  final List<ParsedSet> sets;

  ParsedExercise({required this.name, required this.sets, this.supersetGroup});
}

// Un entrenamiento del archivo
class ParsedSession {
  // Fechas ISO: 'AAAA-MM-DD' si solo hay día, o ISO completo en UTC si hay hora
  final String? startedAt;
  final String? finishedAt;
  final String? note;
  final List<ParsedExercise> exercises;

  ParsedSession({required this.exercises, this.startedAt, this.finishedAt, this.note});
}

// Todo lo leído del archivo
class ParsedImport {
  final List<ParsedSession> sessions;

  ParsedImport(this.sessions);
}

const _kgPerLb = 0.45359237;

// Un peso en lbs pasa a kg con dos decimales; los negativos no existen (peso corporal = 0)
double _toKg(double lbs) => (lbs * _kgPerLb * 100).round() / 100;

double _clampWeight(double w) => w < 0 ? 0 : w;

// Quita los acentos para poder emparejar nombres sin depender de la tilde
const _accents = {
  'á': 'a', 'é': 'e', 'í': 'i', 'ó': 'o', 'ú': 'u', 'ü': 'u', 'ñ': 'n', 'ç': 'c',
  'à': 'a', 'è': 'e', 'ì': 'i', 'ò': 'o', 'ù': 'u', 'â': 'a', 'ê': 'e', 'î': 'i', 'ô': 'o', 'û': 'u',
};

String _stripAccents(String s) => s.split('').map((c) => _accents[c] ?? c).join();

// Nombre normalizado para emparejar: minúsculas, sin acentos, sin paréntesis ni signos
String _normalizeName(String s) {
  var t = _stripAccents(s.toLowerCase());
  t = t.replaceAll(RegExp(r'\([^)]*\)'), ' ');
  t = t.replaceAll(RegExp(r'[^a-z0-9\s]'), ' ');

  return t.replaceAll(RegExp(r'\s+'), ' ').trim();
}

// Cabecera normalizada: minúsculas, sin acentos, guiones bajos como espacios
String _normalizeHeader(String s) {
  final t = _stripAccents(s.toLowerCase()).replaceAll('_', ' ').replaceAll(RegExp(r'\s+'), ' ');

  return t.trim();
}

// El tipo de serie de Hevy/Strong a los que valida el backend; null si se desconoce (se omite)
String? _mapSetType(String raw) {
  final t = raw.trim().toLowerCase();
  if (t.isEmpty) return null;
  if (t.startsWith('warm')) return 'WARMUP';
  if (t.startsWith('drop')) return 'DROPSET';
  if (t.startsWith('fail')) return 'FAILURE';
  if (t.startsWith('normal')) return 'NORMAL';

  return null;
}

// Los meses de las fechas de Hevy ('30 Dec 2025, 10:15'), en inglés y en español
const _months = {
  'jan': 1, 'feb': 2, 'mar': 3, 'apr': 4, 'may': 5, 'jun': 6,
  'jul': 7, 'aug': 8, 'sep': 9, 'oct': 10, 'nov': 11, 'dec': 12,
  'ene': 1, 'abr': 4, 'ago': 8, 'dic': 12,
};

class _Date {
  final DateTime value;
  final bool hasTime;

  _Date(this.value, this.hasTime);
}

// Lee las fechas de los exports: ISO ('2025-12-30' o con hora), Hevy ('30 Dec 2025, 10:15')
// y día/mes/año con o sin hora. Devuelve null si no se entiende
_Date? _parseDate(String raw) {
  final s = raw.trim();
  if (s.isEmpty) return null;

  // ISO, con o sin hora: 2025-12-30, 2025-12-30T10:15, 2025-12-30 10:15...
  final iso = RegExp(r'^(\d{4})-(\d{2})-(\d{2})(?:[T ](\d{1,2}):(\d{2})(?::(\d{2}))?)?').firstMatch(s);
  if (iso != null) {
    final hasTime = iso.group(4) != null;
    // La Z final (o el desplazamiento) marca que la fecha ya viene en UTC
    final isUtc = s.endsWith('Z') || RegExp(r'[+-]\d{2}:?\d{2}$').hasMatch(s);
    final make = isUtc ? DateTime.utc : DateTime.new;

    return _Date(
      make(
        int.parse(iso.group(1)!),
        int.parse(iso.group(2)!),
        int.parse(iso.group(3)!),
        int.tryParse(iso.group(4) ?? '') ?? 0,
        int.tryParse(iso.group(5) ?? '') ?? 0,
        int.tryParse(iso.group(6) ?? '') ?? 0,
      ),
      hasTime,
    );
  }

  // Hevy: '30 Dec 2025, 10:15' (también 'Dec 30, 2025' no; el orden es día primero)
  final hevy = RegExp(r'^(\d{1,2})\s+([A-Za-z]{3,})\.?\s+(\d{4})\s*,?\s*(\d{1,2}):(\d{2})').firstMatch(s);
  if (hevy != null) {
    final month = _months[hevy.group(2)!.toLowerCase().substring(0, 3)];
    if (month == null) return null;

    return _Date(DateTime(int.parse(hevy.group(3)!), month, int.parse(hevy.group(1)!), int.parse(hevy.group(4)!), int.parse(hevy.group(5)!)), true);
  }

  // Día/mes/año (o mes/día/año en formato US) con o sin hora: 30/12/2025, 12/30/2025 10:15...
  final num = RegExp(r'^(\d{1,2})[/\-.](\d{1,2})[/\-.](\d{4})(?:\s*,?\s*(\d{1,2}):(\d{2}))?').firstMatch(s);
  if (num != null) {
    final a = int.parse(num.group(1)!);
    final b = int.parse(num.group(2)!);
    final year = int.parse(num.group(3)!);
    // Si el primero pasa de 12 es el día; si no, se asume mes/día (formato US de Strong/Hevy)
    final day = a > 12 ? a : b;
    final month = a > 12 ? b : a;
    if (month < 1 || month > 12 || day < 1 || day > 31) return null;
    final hasTime = num.group(4) != null;

    return _Date(
      DateTime(year, month, day, int.tryParse(num.group(4) ?? '') ?? 0, int.tryParse(num.group(5) ?? '') ?? 0),
      hasTime,
    );
  }

  return null;
}

// La fecha a la que la acepta el backend: solo día -> 'AAAA-MM-DD'; con hora -> ISO en UTC
String _isoOf(_Date d) => d.hasTime ? d.value.toUtc().toIso8601String() : _yyyyMmDd(d.value);

String _yyyyMmDd(DateTime d) => '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

// Números de las celdas: admite coma decimal ('60,5') solo si no hay punto
double? _parseNumber(String raw) {
  var s = raw.trim();
  if (s.isEmpty) return null;
  if (s.contains(',') && !s.contains('.')) s = s.replaceAll(',', '.');

  return double.tryParse(s);
}

// Las repeticiones: entero >= 1; si no, la serie no se puede mandar
int? _parseReps(String raw) {
  final n = _parseNumber(raw);
  if (n == null || n < 1) return null;

  return n.round();
}

// El RPE: entero entre 1 y 10; si no, se omite
int? _parseRpe(String raw) {
  final n = _parseNumber(raw);
  if (n == null) return null;
  final r = n.round();
  if (r < 1 || r > 10) return null;

  return r;
}

// Un campo RFC-4180 truncado: las notas del backend tienen límite
String? _note(String raw, int max) {
  final t = raw.trim();
  if (t.isEmpty) return null;

  return t.length > max ? t.substring(0, max) : t;
}

// El nombre de la columna y su papel en el parseo. null si la columna se ignora
String? _columnRole(String header) {
  final h = _normalizeHeader(header);
  if (h.isEmpty) return null;

  // Las notas van primero: 'exercise notes' no es el ejercicio; 'workout notes' es la del entreno
  if (['note', 'notes', 'nota', 'notas', 'comment', 'comments', 'comentario', 'comentarios', 'exercise notes', 'observaciones', 'observacions', 'comentari'].contains(h)) {
    return 'note';
  }
  if (['description', 'descripcion', 'descripcio', 'workout notes', 'training notes'].contains(h)) return 'workoutNote';
  if (['date', 'fecha', 'data', 'start time', 'starttime', 'date started', 'start date', 'data inicio', 'data de inici', 'start'].contains(h)) return 'date';
  if (['end time', 'endtime', 'end date', 'date ended', 'finishedat', 'finished at'].contains(h)) return 'endTime';
  if (['workout name', 'workout', 'workout title', 'rutina', 'entrenamiento', 'routine', 'training', 'session', 'nom de lentrenament'].contains(h)) return 'workout';
  if (['exercise', 'exercise title', 'exercise name', 'ejercicio', 'exercici', 'nom de lexercici', 'movement', 'exercicis'].contains(h)) return 'exercise';
  if (h == 'rpe') return 'rpe';
  if (['reps', 'rep', 'repeticiones', 'repeticions', 'repetitions'].contains(h)) return 'reps';
  if (h.contains('lb') && (h.contains('weight') || h.contains('pes'))) return 'weightLbs';
  if (h == 'weight' || h.contains('weight') || h == 'peso' || h == 'pes' || h.startsWith('pes (') || h.startsWith('pes ')) return 'weight';
  if (['set index', 'set order', 'set', 'serie', 'order', 'index', 'n serie'].contains(h)) return 'setIndex';
  if (['set type', 'type', 'tipo'].contains(h)) return 'setType';
  if (['superset id', 'superset', 'superset group', 'superserie', 'super serie'].contains(h)) return 'superset';
  if (['duration seconds', 'duration', 'duracion', 'durada', 'time', 'tiempo'].contains(h)) return 'duration';
  if (['distance km', 'distance', 'distancia'].contains(h)) return 'distance';

  return null;
}

// Divide una línea CSV/TSV respetando las comillas RFC-4180 ("" dentro de un campo son ")
List<String> _splitRow(String line, String delimiter) {
  final cells = <String>[];
  var field = StringBuffer();
  var inQuotes = false;

  for (var i = 0; i < line.length; i++) {
    final c = line[i];
    if (inQuotes) {
      if (c == '"') {
        if (i + 1 < line.length && line[i + 1] == '"') {
          field.write('"');
          i++;
        } else {
          inQuotes = false;
        }
      } else {
        field.write(c);
      }
    } else if (c == '"') {
      inQuotes = true;
    } else if (c == delimiter) {
      cells.add(field.toString());
      field = StringBuffer();
    } else if (c != '\r') {
      field.write(c);
    }
  }
  cells.add(field.toString());

  return cells;
}

// El separador de la primera línea: tabulación, punto y coma o coma, el que más veces aparezca
String _detectDelimiter(String firstLine) {
  int count(String d) => d == '\t' ? firstLine.split('\t').length - 1 : firstLine.split(d).length - 1;

  final tabs = count('\t');
  final semis = count(';');
  final commas = count(',');
  if (tabs == 0 && semis == 0 && commas == 0) throw ImportParseException('El archivo no es un JSON de Spotter');
  if (tabs >= semis && tabs >= commas) return '\t';
  if (semis >= commas) return ';';

  return ',';
}

// Un bloque de ejercicios en construcción mientras se leen las filas
class _BlockAcc {
  final String name;
  final String? superset;
  final List<ParsedSet> sets = [];

  _BlockAcc(this.name, this.superset);
}

// Un entrenamiento en construcción
class _SessionAcc {
  final String? startedAt;
  final String? finishedAt;
  String? note;
  final List<_BlockAcc> blocks = [];
  _BlockAcc? current;
  String? lastExercise;
  String? lastSuperset;
  int? lastSetIndex;

  _SessionAcc({this.startedAt, this.finishedAt});
}

class WorkoutImportParser {
  // Lee el texto de un archivo de entrenamientos. Lanza ImportParseException con un mensaje
  // claro si no se puede leer (el de siempre si el archivo ni parece una tabla de entrenamientos)
  static ParsedImport parse(String text) {
    var t = text;
    if (t.startsWith('\uFEFF')) t = t.substring(1);
    final trimmed = t.trimLeft();
    if (trimmed.startsWith('{') || trimmed.startsWith('[')) return _parseJson(trimmed);
    if (trimmed.isEmpty) throw ImportParseException('El archivo no es un JSON de Spotter');

    return _parseDelimited(t);
  }

  // Empareja un nombre de ejercicio del archivo con el catálogo de Spotter: nombre, nombreEn o
  // nombreCa normalizados (sin acentos, sin paréntesis), y si no, solapamiento de palabras.
  // Devuelve el id del ejercicio o null si ninguno se parece lo suficiente
  static String? matchExerciseId(String rawName, List<Exercise> catalog) {
    final key = _normalizeName(rawName);
    if (key.isEmpty) return null;

    // Exacto, en cualquiera de los tres idiomas
    for (final ex in catalog) {
      for (final name in [ex.name, ex.nameEn ?? '', ex.nameCa ?? '']) {
        if (name.trim().isNotEmpty && _normalizeName(name) == key) return ex.id;
      }
    }

    // Similitud: las palabras en común sobre las menos palabras de los dos nombres.
    // 'Press de banca con barra' casa con 'Press banca'; 'Press inclinado' con 'Press banca' no
    final keyTokens = _tokens(key);
    String? best;
    var bestScore = 0.0;

    for (final ex in catalog) {
      for (final name in [ex.name, ex.nameEn ?? '', ex.nameCa ?? '']) {
        final tokens = _tokens(_normalizeName(name));
        if (tokens.isEmpty) continue;
        final common = keyTokens.intersection(tokens).length;
        final score = common / (keyTokens.length < tokens.length ? keyTokens.length : tokens.length);
        if (score > bestScore) {
          bestScore = score;
          best = ex.id;
        }
      }
    }

    return bestScore >= 0.6 ? best : null;
  }

  static Set<String> _tokens(String normalized) => normalized.split(' ').where((t) => t.length > 1).map((t) => t.endsWith('s') ? t.substring(0, t.length - 1) : t).toSet();

  // ---- JSON de otras apps (Hevy JSON, plantillas con workouts/sessions por nombre) ----

  static ParsedImport _parseJson(String text) {
    final Object? decoded;
    try {
      decoded = jsonDecode(text);
    } on FormatException {
      throw ImportParseException('El archivo no es un JSON de Spotter');
    }

    List workouts;
    if (decoded is List) {
      workouts = decoded;
    } else if (decoded is Map<String, dynamic>) {
      workouts = (decoded['workouts'] as List?) ?? (decoded['sessions'] as List?) ?? [];
    } else {
      throw ImportParseException('El archivo no es un JSON de Spotter');
    }

    final sessions = <ParsedSession>[];

    for (final w in workouts) {
      if (w is! Map<String, dynamic>) continue;
      final exercises = <ParsedExercise>[];
      final rawExercises = (w['exercises'] as List?) ?? (w['movements'] as List?) ?? [];

      for (final ex in rawExercises) {
        if (ex is! Map<String, dynamic>) continue;
        final name = (ex['title'] ?? ex['name'] ?? ex['exerciseTitle'] ?? ex['exercise_name'] ?? '').toString().trim();
        if (name.isEmpty) continue;
        final sets = <ParsedSet>[];

        for (final s in (ex['sets'] as List? ?? [])) {
          if (s is! Map<String, dynamic>) continue;
          final set = _jsonSet(s);
          if (set != null) sets.add(set);
        }
        if (sets.isEmpty) continue;
        exercises.add(ParsedExercise(name: name, sets: sets));
      }
      if (exercises.isEmpty) continue;

      final start = _parseDate((w['start_time'] ?? w['startedAt'] ?? w['startTime'] ?? w['date'] ?? '').toString());
      final end = _parseDate((w['end_time'] ?? w['finishedAt'] ?? w['endTime'] ?? w['date'] ?? '').toString());
      if (start == null) continue;
      var finished = end ?? start;
      if (finished.value.isBefore(start.value)) finished = start;

      sessions.add(ParsedSession(
        exercises: exercises,
        startedAt: _isoOf(start),
        finishedAt: _isoOf(finished),
        note: _note((w['notes'] ?? w['note'] ?? w['description'] ?? '').toString(), 500),
      ));
    }

    if (sessions.isEmpty) throw ImportParseException('El archivo no es un JSON de Spotter');

    return ParsedImport(sessions);
  }

  static ParsedSet? _jsonSet(Map<String, dynamic> s) {
    final reps = _parseReps((s['reps'] ?? '').toString());
    // Sin repeticiones no se puede mandar al backend (las series cronometradas se descartan)
    if (reps == null) return null;

    var weight = _parseNumber((s['weight_kg'] ?? s['weight'] ?? s['peso'] ?? '').toString()) ?? 0.0;
    if (s['weight_kg'] == null && s['weight'] == null && s['peso'] == null && s['weight_lbs'] != null) {
      weight = _toKg(_parseNumber(s['weight_lbs'].toString()) ?? 0.0);
    }

    return ParsedSet(
      reps: reps,
      weight: _clampWeight(weight),
      rpe: _parseRpe((s['rpe'] ?? '').toString()),
      note: _note((s['note'] ?? s['notes'] ?? '').toString(), 200),
      type: _mapSetType((s['type'] ?? s['setType'] ?? '').toString()),
    );
  }

  // ---- CSV / TSV ----

  static ParsedImport _parseDelimited(String text) {
    final lines = text.split(RegExp(r'\r\n|\r|\n')).where((l) => l.trim().isNotEmpty).toList();
    if (lines.isEmpty) throw ImportParseException('El archivo no es un JSON de Spotter');

    final delimiter = _detectDelimiter(lines.first);
    final roles = _columnRoles(_splitRow(lines.first, delimiter));
    // Sin columna de ejercicio o de repeticiones no es una tabla de entrenamientos reconocible
    if (!roles.containsKey('exercise') || !roles.containsKey('reps')) throw ImportParseException('El archivo no es un JSON de Spotter');

    final sessions = <String, _SessionAcc>{};

    for (final line in lines.skip(1)) {
      final cells = _splitRow(line, delimiter);
      String cell(String role) {
        final idx = roles[role];

        return idx != null && idx >= 0 && idx < cells.length ? cells[idx].trim() : '';
      }

      final name = cell('exercise');
      if (name.isEmpty) continue;
      final reps = _parseReps(cell('reps'));
      if (reps == null) continue; // las series cronometradas sin repeticiones se descartan

      final dateText = cell('date');
      final endText = cell('endTime');
      final workout = cell('workout');
      final key = '$dateText|$endText|$workout';
      final acc = sessions.putIfAbsent(key, () {
        final start = _parseDate(dateText);

        return _SessionAcc(startedAt: start == null ? null : _isoOf(start), finishedAt: _finishedIso(start, endText));
      });
      final workoutNote = _note(cell('workoutNote'), 500);
      if (acc.note == null && workoutNote != null) acc.note = workoutNote;

      final superset = cell('superset');
      final setIndex = int.tryParse(cell('setIndex'));
      final lastSetIndex = acc.lastSetIndex;
      // Un ejercicio nuevo, otra superserie o un orden de serie que retrocede empiezan bloque nuevo
      if (acc.current == null || acc.lastExercise != name || acc.lastSuperset != superset || (setIndex != null && lastSetIndex != null && setIndex <= lastSetIndex)) {
        acc.current = _BlockAcc(name, superset.isEmpty ? null : superset);
        acc.blocks.add(acc.current!);
      }

      var weight = _parseNumber(cell('weight')) ?? 0.0;
      if (roles.containsKey('weightLbs')) {
        final lbs = _parseNumber(cell('weightLbs'));
        if (lbs != null) weight = _toKg(lbs);
      }

      acc.current!.sets.add(ParsedSet(
        reps: reps,
        weight: _clampWeight(weight),
        rpe: _parseRpe(cell('rpe')),
        note: _note(cell('note'), 200),
        type: _mapSetType(cell('setType')),
      ));
      acc.lastExercise = name;
      acc.lastSuperset = superset;
      acc.lastSetIndex = setIndex;
    }

    final result = <ParsedSession>[];

    for (final acc in sessions.values) {
      if (acc.startedAt == null || acc.blocks.isEmpty) continue;
      // Los supersets se numeran por orden de aparición dentro del entrenamiento
      final groups = <String, int>{};
      final exercises = <ParsedExercise>[];

      for (final block in acc.blocks) {
        if (block.sets.isEmpty) continue;
        int? group;
        if (block.superset != null) {
          group = groups.putIfAbsent(block.superset!, () => groups.length + 1);
        }
        exercises.add(ParsedExercise(name: block.name, sets: block.sets, supersetGroup: group));
      }
      if (exercises.isEmpty) continue;
      result.add(ParsedSession(exercises: exercises, startedAt: acc.startedAt, finishedAt: acc.finishedAt, note: acc.note));
    }

    if (result.isEmpty) throw ImportParseException('No se ha podido leer ningún entrenamiento del archivo');

    return ParsedImport(result);
  }

  // role -> índice de columna
  static Map<String, int> _columnRoles(List<String> header) {
    final roles = <String, int>{};

    for (var i = 0; i < header.length; i++) {
      final role = _columnRole(header[i]);
      if (role != null && !roles.containsKey(role)) roles[role] = i;
    }

    return roles;
  }

  // El fin del entrenamiento: si no viene, iguala al principio; si va al revés, se corrige
  static String? _finishedIso(_Date? start, String endText) {
    if (start == null) return null;
    final end = _parseDate(endText);
    if (end == null) return _isoOf(start);

    return end.value.isBefore(start.value) ? _isoOf(start) : _isoOf(end);
  }
}