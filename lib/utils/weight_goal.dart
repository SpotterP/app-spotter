import 'weight_load.dart';

// Lee el objetivo de peso que escribe el usuario. Vale con coma o con punto ("64" o "62,5").
// Devuelve null si el texto no es un número
double? parseWeightGoalKg(String text) => double.tryParse(text.trim().replaceAll(',', '.'));

// Los límites que acepta la API para el objetivo de peso (los mismos que el peso)
const minWeightGoalKg = 20;
const maxWeightGoalKg = 400;

// Mensaje de error del campo objetivo de peso, o null si está bien. Vacío es válido: significa "no tocar"
String? weightGoalError(String? text) {
  final value = (text ?? '').trim();
  if (value.isEmpty) return null;

  final goal = parseWeightGoalKg(value);
  if (goal == null || goal < minWeightGoalKg || goal > maxWeightGoalKg) {
    return 'Escribe un objetivo entre $minWeightGoalKg y $maxWeightGoalKg kg';
  }
  return null;
}

// Lo que le queda para su objetivo: «Te faltan 4 kg», o que ya ha llegado. Es null si no tiene
// objetivo o si todavía no sabe cuánto pesa
String? weightGoalMessage({required double? goalKg, required double? weightKg}) {
  if (goalKg == null || weightKg == null) return null;

  final left = goalKg - weightKg;
  if (left == 0) return 'Has llegado a tu objetivo';
  // Da igual si el objetivo es bajar o subir: lo que falta son los kilos que los separan
  return 'Te faltan ${kilos(left.abs())} kg';
}
