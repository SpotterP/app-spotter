import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

// La mascota crece con las semanas seguidas cumpliendo el objetivo. De menor a mayor
enum PetStage { egg, baby, young, adult, champion }

// El compañero de gimnasio que elige cada usuario
enum PetSpecies {
  osi,
  zori,
  michi,
  dragon,
  panda,
  perro,
  gato,
  tigre,
  zorro,
  lobo,
  conejo,
  // 20 especies nuevas del artboard
  leon,
  elefante,
  jirafa,
  mono,
  rana,
  tortuga,
  buho,
  pinguino,
  ballena,
  delfin,
  pulpo,
  abeja,
  mariposa,
  dinosaurio,
  unicornio,
  koala,
  hipopotamo,
  canguro,
  erizo,
  mapache,
}

const petNames = {
  PetStage.egg: 'Huevo',
  PetStage.baby: 'Cachorro',
  PetStage.young: 'Novato',
  PetStage.adult: 'Atleta',
  PetStage.champion: 'Campeón',
};

const petSpeciesNames = {
  PetSpecies.osi: 'Osi',
  PetSpecies.zori: 'Zori',
  PetSpecies.michi: 'Michi',
  PetSpecies.dragon: 'Dragón',
  PetSpecies.panda: 'Panda',
  PetSpecies.perro: 'Perro',
  PetSpecies.gato: 'Gato',
  PetSpecies.tigre: 'Tigre',
  PetSpecies.zorro: 'Zorro',
  PetSpecies.lobo: 'Lobo',
  PetSpecies.conejo: 'Conejo',
  PetSpecies.leon: 'León',
  PetSpecies.elefante: 'Elefante',
  PetSpecies.jirafa: 'Jirafa',
  PetSpecies.mono: 'Mono',
  PetSpecies.rana: 'Rana',
  PetSpecies.tortuga: 'Tortuga',
  PetSpecies.buho: 'Búho',
  PetSpecies.pinguino: 'Pingüino',
  PetSpecies.ballena: 'Ballena',
  PetSpecies.delfin: 'Delfín',
  PetSpecies.pulpo: 'Pulpo',
  PetSpecies.abeja: 'Abeja',
  PetSpecies.mariposa: 'Mariposa',
  PetSpecies.dinosaurio: 'Dinosaurio',
  PetSpecies.unicornio: 'Unicornio',
  PetSpecies.koala: 'Koala',
  PetSpecies.hipopotamo: 'Hipopótamo',
  PetSpecies.canguro: 'Canguro',
  PetSpecies.erizo: 'Erizo',
  PetSpecies.mapache: 'Mapache',
};

const petSpeciesDescriptions = {
  PetSpecies.osi: 'Osito de gimnasio',
  PetSpecies.zori: 'Zorrito ágil',
  PetSpecies.michi: 'Gatito fuerte',
  PetSpecies.dragon: 'Dragón valiente',
  PetSpecies.panda: 'Panda tranquilo',
  PetSpecies.perro: 'Perro alegre',
  PetSpecies.gato: 'Gato elegante',
  PetSpecies.tigre: 'Tigre veloz',
  PetSpecies.zorro: 'Zorro listo',
  PetSpecies.lobo: 'Lobo alerta',
  PetSpecies.conejo: 'Conejo saltarín',
  PetSpecies.leon: 'León valiente',
  PetSpecies.elefante: 'Elefante fuerte',
  PetSpecies.jirafa: 'Jirafa curiosa',
  PetSpecies.mono: 'Mono travieso',
  PetSpecies.rana: 'Rana saltarina',
  PetSpecies.tortuga: 'Tortuga serena',
  PetSpecies.buho: 'Búho sabio',
  PetSpecies.pinguino: 'Pingüino simpático',
  PetSpecies.ballena: 'Ballena gigante',
  PetSpecies.delfin: 'Delfín juguetón',
  PetSpecies.pulpo: 'Pulpo curioso',
  PetSpecies.abeja: 'Abeja incansable',
  PetSpecies.mariposa: 'Mariposa ligera',
  PetSpecies.dinosaurio: 'Dinosaurio fortachón',
  PetSpecies.unicornio: 'Unicornio mágico',
  PetSpecies.koala: 'Koala mimoso',
  PetSpecies.hipopotamo: 'Hipopótamo dormilón',
  PetSpecies.canguro: 'Canguro animoso',
  PetSpecies.erizo: 'Erizo espinoso',
  PetSpecies.mapache: 'Mapache pillo',
};

// Semanas de racha con las que empieza cada etapa, en el orden de PetStage
const _stageWeeks = [0, 1, 2, 4, 8];

PetStage petStage(int weeks) => PetStage.values[_stageWeeks.lastIndexWhere((start) => weeks >= start).clamp(0, 4)];

// null cuando ya está en la última etapa
int? weeksToNextStage(int weeks) {
  final stage = petStage(weeks);
  return stage == PetStage.champion ? null : _stageWeeks[stage.index + 1] - weeks;
}

// Avance de 0 a 1 dentro de la etapa actual
double petProgress(int weeks) {
  final stage = petStage(weeks);
  if (stage == PetStage.champion) return 1;
  final start = _stageWeeks[stage.index];
  return (weeks - start) / (_stageWeeks[stage.index + 1] - start);
}

// true si ahora está en una etapa mayor que la última que vio el usuario.
// Si nunca había visto la mascota (before es null) no hay aviso
bool petGrew(PetStage? before, PetStage now) => before != null && now.index > before.index;

// Avisa a las tarjetas que ya están en pantalla (Entrenar y Progreso) de que se ha cambiado de compañero
final petSpeciesRevision = ValueNotifier<int>(0);

String _speciesKey(String userId) => 'petSpecies.$userId';

Future<PetSpecies> loadPetSpecies(String userId) async {
  final prefs = await SharedPreferences.getInstance();
  final name = prefs.getString(_speciesKey(userId));
  return PetSpecies.values.asNameMap()[name] ?? PetSpecies.osi;
}

Future<void> savePetSpecies(String userId, PetSpecies species) async {
  final prefs = await SharedPreferences.getInstance();
  await prefs.setString(_speciesKey(userId), species.name);
  petSpeciesRevision.value++;
}
