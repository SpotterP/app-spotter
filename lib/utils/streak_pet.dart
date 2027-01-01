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
  PetSpecies.zorro: 'Fénec',
  PetSpecies.lobo: 'Lobo',
  PetSpecies.conejo: 'Conejo',
  PetSpecies.leon: 'León',
  PetSpecies.elefante: 'Elefante',
  PetSpecies.jirafa: 'Jirafa',
  PetSpecies.mono: 'Gorila',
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

// Cómo entrena cada una
const petSpeciesDescriptions = {
  PetSpecies.osi: 'Bruto y buenazo',
  PetSpecies.zori: 'Siempre tiene un plan',
  PetSpecies.michi: 'Viene, cumple y se va',
  PetSpecies.dragon: 'Calienta echando fuego',
  PetSpecies.panda: 'Entrena por la merienda',
  PetSpecies.perro: 'Se apunta a todo',
  PetSpecies.gato: 'A su aire',
  PetSpecies.tigre: 'Siempre una más',
  PetSpecies.zorro: 'Lo oye todo',
  PetSpecies.lobo: 'No falla un día',
  PetSpecies.conejo: 'Puro nervio',
  PetSpecies.leon: 'Se mira en todos los espejos',
  PetSpecies.elefante: 'No olvida una marca',
  PetSpecies.jirafa: 'Estira antes y después',
  PetSpecies.mono: 'Vive en la barra',
  PetSpecies.rana: 'Hoy toca pierna',
  PetSpecies.tortuga: 'Sin prisa, sin pausa',
  PetSpecies.buho: 'Entrena de noche',
  PetSpecies.pinguino: 'Haga frío o calor',
  PetSpecies.ballena: 'Respira y empuja',
  PetSpecies.delfin: 'Viene a pasarlo bien',
  PetSpecies.pulpo: 'Ocho series a la vez',
  PetSpecies.abeja: 'Poquito cada día',
  PetSpecies.mariposa: 'Cada semana, distinta',
  PetSpecies.dinosaurio: 'De la vieja escuela',
  PetSpecies.unicornio: 'Con purpurina',
  PetSpecies.koala: 'Le cuesta arrancar',
  PetSpecies.hipopotamo: 'Pocas palabras, muchos kilos',
  PetSpecies.canguro: 'Boxea y salta',
  PetSpecies.erizo: 'Duro por fuera',
  PetSpecies.mapache: 'Entrena a escondidas',
};

// Las tres familias, para que cada cual encuentre una con la que identificarse
enum PetFamily { cute, strong, bold }

const petFamilyNames = {
  PetFamily.cute: 'Monas',
  PetFamily.strong: 'Fuertes',
  PetFamily.bold: 'Con carácter',
};

// Quién va en cada familia, en el orden en que se enseñan
const petFamilies = {
  PetFamily.cute: [
    PetSpecies.conejo, PetSpecies.jirafa, PetSpecies.gato, PetSpecies.zorro, PetSpecies.panda,
    PetSpecies.koala, PetSpecies.pinguino, PetSpecies.unicornio, PetSpecies.mariposa, PetSpecies.abeja,
  ],
  PetFamily.strong: [
    PetSpecies.osi, PetSpecies.mono, PetSpecies.elefante, PetSpecies.dinosaurio, PetSpecies.tigre,
    PetSpecies.leon, PetSpecies.lobo, PetSpecies.dragon, PetSpecies.hipopotamo, PetSpecies.canguro,
  ],
  PetFamily.bold: [
    PetSpecies.rana, PetSpecies.zori, PetSpecies.michi, PetSpecies.perro, PetSpecies.buho, PetSpecies.erizo,
    PetSpecies.pulpo, PetSpecies.tortuga, PetSpecies.delfin, PetSpecies.mapache, PetSpecies.ballena,
  ],
};

PetFamily petFamily(PetSpecies species) => petFamilies.entries.firstWhere((e) => e.value.contains(species)).key;

// Semanas de racha con las que empieza cada etapa, en el orden de PetStage
const _stageWeeks = [0, 1, 2, 4, 8];

int stageWeeks(PetStage stage) => _stageWeeks[stage.index];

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

// La especie guardada en este dispositivo, o null si todavía no se ha elegido ninguna.
// loadPetSpecies da siempre la de por defecto; con esta se sabe si hay elección local real
// (la usa la sincronización con la cuenta, PetService)
Future<PetSpecies?> peekPetSpecies(String userId) async {
  final prefs = await SharedPreferences.getInstance();
  return PetSpecies.values.asNameMap()[prefs.getString(_speciesKey(userId))];
}

Future<void> savePetSpecies(String userId, PetSpecies species) async {
  final prefs = await SharedPreferences.getInstance();
  await prefs.setString(_speciesKey(userId), species.name);
  petSpeciesRevision.value++;
}
