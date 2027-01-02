import '../providers/auth_provider.dart';
import '../utils/streak_pet.dart';

// Habla con la mascota de la cuenta (backend: GET/PUT /users/me/pet, ver backend-spotter
// src/routes/MyPet.ts). La mascota elegida vive en la cuenta para seguirla al iniciar sesión
// en otro dispositivo; SharedPreferences queda como caché local (streak_pet.dart), así que
// las tarjetas que ya la leen no cambian y la app funciona sin conexión.
class PetService {
  // La mascota que tiene guardada la cuenta, o null si todavía no ha elegido ninguna
  static Future<PetSpecies?> fetchAccountPet(AuthProvider auth) async {
    final data = await auth.authorizedRequest('/users/me/pet');
    final pet = data['pet'];
    if (pet == null) return null;
    return PetSpecies.values.asNameMap()[(pet as Map)['id'] as String?];
  }

  // Guarda la especie elegida en la cuenta (PUT /users/me/pet)
  static Future<void> saveAccountPet(AuthProvider auth, PetSpecies species) async {
    await auth.authorizedRequest('/users/me/pet', method: 'PUT', body: {'species': species.name});
  }

  // Sincronización al entrar: manda la mascota de la cuenta. Si la cuenta aún no tiene ninguna,
  // sube la que haya elegida este dispositivo (cuando hay elección local explícita); si tampoco,
  // se queda la de por defecto sin subir nada. Si la API no responde, vale la elección local.
  static Future<PetSpecies> syncPetSpecies(AuthProvider auth) async {
    final userId = auth.user?.id ?? '';
    final local = userId.isEmpty ? null : await peekPetSpecies(userId);

    PetSpecies? account;
    try {
      account = await fetchAccountPet(auth);
    } catch (_) {
      // Sin conexión: la elección del dispositivo es la de siempre
      return local ?? PetSpecies.osi;
    }

    if (account != null) {
      // La de la cuenta gana: se copia a la caché local (savePetSpecies además avisa a las
      // tarjetas que ya están en pantalla con petSpeciesRevision)
      if (userId.isNotEmpty) await savePetSpecies(userId, account);
      return account;
    }

    if (local != null) {
      try {
        await saveAccountPet(auth, local);
      } catch (_) {
        // Si el backend no reconoce la especie (o no hay conexión), por ahora se queda solo en el dispositivo
      }
    }
    return local ?? PetSpecies.osi;
  }
}