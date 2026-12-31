import '../models/workout.dart';

// Cómo se pone el peso de un ejercicio en el gimnasio
enum Equipment { barbell, plateMachine, dumbbell, stack, cable, bodyweight }

// Los ejercicios que no llevan peso, solo tiempo
enum TimeUnit { seconds, minutes }

// Minúsculas y sin acentos, para comparar textos escritos de cualquier manera
String _plain(String text) {
  const accents = {'á': 'a', 'à': 'a', 'é': 'e', 'è': 'e', 'í': 'i', 'ï': 'i', 'ó': 'o', 'ò': 'o', 'ú': 'u', 'ü': 'u'};
  return text.toLowerCase().split('').map((c) => accents[c] ?? c).join().replaceAll(RegExp(r'[-_]'), ' ').trim();
}

bool _has(String text, String pattern) => RegExp('\\b($pattern)').hasMatch(text);

// Máquinas en las que se cargan discos a mano
const _plateNames = 'prensa|leg press|hack|multipower|smith|sled|trineo|de discos';

// El material que dice el servidor. null si no dice nada o no es ninguno de los que conocemos
Equipment? _fromText(String equipment, String names) {
  if (_has(equipment, 'barra fija|barra de dominadas|pull up bar|peso corporal|body ?weight|body only|sin equip|sin material|ninguno|lastre|weighted')) {
    return Equipment.bodyweight;
  }
  if (_has(equipment, 'mancuerna|dumbbell|kettlebell|pesa rusa')) return Equipment.dumbbell;
  if (_has(equipment, 'polea|cable')) return Equipment.cable;
  if (_has(equipment, _plateNames)) return Equipment.plateMachine;
  // Una "máquina" sin más puede ser de discos o de placas: lo dice el nombre del ejercicio
  if (_has(equipment, 'maquina|machine|palanca|leverage')) return _has(names, _plateNames) ? Equipment.plateMachine : Equipment.stack;
  if (_has(equipment, 'barra|barbell|ez')) return Equipment.barbell;
  return null;
}

// Sin material en el ejercicio, se saca del nombre (en español o en inglés)
Equipment? _fromName(String names) {
  if (_has(names, 'mancuerna|dumbbell|kettlebell|pesa rusa')) return Equipment.dumbbell;
  if (_has(names, 'polea|cable|jalon|face pull|pulldown|pushdown')) return Equipment.cable;
  if (_has(names, 'dominada|fondos|flexiones|pull ups?\\b|push ups?\\b|chin ups?\\b|dips?\\b|plancha|plank')) return Equipment.bodyweight;
  if (_has(names, _plateNames)) return Equipment.plateMachine;
  if (_has(names, 'maquina|machine|extension de cuadriceps|curl femoral|leg extension|leg curl|contractora|peck deck|pec deck')) return Equipment.stack;
  if (_has(names, r'barra|barbell|sentadilla$|squat$|peso muerto|deadlift|press (de )?banca|bench press|press militar|hip thrust')) return Equipment.barbell;
  return null;
}

// El material de un ejercicio. null si no se sabe: entonces no se enseña qué cargar
Equipment? equipmentOf(Exercise exercise) {
  final names = _plain(exercise.name);
  final english = _plain(exercise.nameEn ?? '');
  final text = _plain(exercise.equipment ?? '');

  return (text.isEmpty ? null : _fromText(text, '$names $english')) ?? _fromName(names) ?? (english.isEmpty ? null : _fromName(english));
}

// La plancha va en segundos y la cinta (y demás cardio de máquina) en minutos. null si se apuntan repeticiones
TimeUnit? timeUnitOf(Exercise exercise) {
  final names = '${_plain(exercise.name)} ${_plain(exercise.nameEn ?? '')}';
  if (_has(names, 'plancha|plank')) return TimeUnit.seconds;
  if (_has(names, 'cinta de correr|treadmill|eliptica|elliptical')) return TimeUnit.minutes;
  if (exercise.category == 'CARDIO' && _has(names, 'cinta|bici|bike|correr|remo|row')) return TimeUnit.minutes;
  return null;
}
