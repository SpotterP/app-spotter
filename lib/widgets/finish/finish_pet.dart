import 'package:shared_preferences/shared_preferences.dart';

import '../../utils/streak_pet.dart';

// La mascota que sale en el final: la especie elegida y la última etapa que se vio en Entrenar
typedef FinishPet = ({PetSpecies species, PetStage stage});

const defaultFinishPet = (species: PetSpecies.osi, stage: PetStage.young);

Future<FinishPet> loadFinishPet(String userId) async {
  final species = await loadPetSpecies(userId);
  final prefs = await SharedPreferences.getInstance();
  final stage = PetStage.values.asNameMap()[prefs.getString('petStage.$userId')];
  return (species: species, stage: stage ?? defaultFinishPet.stage);
}
