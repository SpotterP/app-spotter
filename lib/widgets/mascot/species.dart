import '../../utils/streak_pet.dart';
import 'model.dart';
import 'species_bold.dart';
import 'species_cute.dart';
import 'species_strong.dart';

// El dibujo de las 31 especies, juntando las tres familias
final Map<PetSpecies, Species> petArt = {...strongPets, ...boldPets, ...cutePets};
