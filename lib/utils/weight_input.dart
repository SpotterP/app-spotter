// Lee el peso que escribe el usuario en el perfil. Vale con coma o con punto ("62,5" o "62.5").
// Devuelve null si el texto no es un número. El rango lo comprueba la pantalla.
double? parseWeightKg(String text) {
  return double.tryParse(text.trim().replaceAll(',', '.'));
}

// Los límites que acepta la API para el peso
const minWeightKg = 20;
const maxWeightKg = 400;

// Mensaje de error del campo peso, o null si está bien. Vacío es válido: significa "no tocar".
String? weightError(String? text) {
  final value = (text ?? '').trim();
  if (value.isEmpty) return null;

  final weight = parseWeightKg(value);
  if (weight == null || weight < minWeightKg || weight > maxWeightKg) {
    return 'Escribe un peso entre $minWeightKg y $maxWeightKg kg';
  }
  return null;
}
