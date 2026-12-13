// La mascota crece con las semanas seguidas cumpliendo el objetivo. De menor a mayor
enum PetStage { egg, baby, young, adult, champion }

// Mientras el equipo no pase los dibujos, cada etapa tiene un emoji
const petIcons = {
  PetStage.egg: '🥚',
  PetStage.baby: '🐣',
  PetStage.young: '🐥',
  PetStage.adult: '🐓',
  PetStage.champion: '🦅',
};

const petNames = {
  PetStage.egg: 'Huevo',
  PetStage.baby: 'Cría',
  PetStage.young: 'Joven',
  PetStage.adult: 'Adulta',
  PetStage.champion: 'Campeona',
};

// 0 huevo, 1 cría, 2-3 joven, 4-7 adulta, 8 o más campeona
PetStage petStage(int weeks) {
  if (weeks >= 8) return PetStage.champion;
  if (weeks >= 4) return PetStage.adult;
  if (weeks >= 2) return PetStage.young;
  if (weeks >= 1) return PetStage.baby;
  return PetStage.egg;
}

// true si ahora está en una etapa mayor que la última que vio el usuario.
// Si nunca había visto la mascota (before es null) no hay aviso
bool petGrew(PetStage? before, PetStage now) => before != null && now.index > before.index;
