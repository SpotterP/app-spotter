// Los músculos de la figura del cuerpo: cada uno con su nombre y el grupo (categoría) al que pertenece.
// Los ids son los mismos que tienen los dibujos de assets/body/body-front.svg y body-back.svg.
// Hoy el color se decide por grupo: cada músculo hereda el tono de su categoría.

// Qué lado del cuerpo se ve
enum BodyView { front, back }

class BodyMuscle {
  final String id;
  final String name;
  final String category;

  const BodyMuscle(this.id, this.name, this.category);
}

const bodyMuscles = {
  'UPPER_CHEST': BodyMuscle('UPPER_CHEST', 'Pectoral superior', 'CHEST'),
  'LOWER_CHEST': BodyMuscle('LOWER_CHEST', 'Pectoral inferior', 'CHEST'),
  'ABS': BodyMuscle('ABS', 'Abdominales', 'CORE'),
  'OBLIQUES': BodyMuscle('OBLIQUES', 'Oblicuos', 'CORE'),
  'SERRATUS': BodyMuscle('SERRATUS', 'Serrato', 'CORE'),
  'FRONT_DELTS': BodyMuscle('FRONT_DELTS', 'Deltoides anterior', 'SHOULDERS'),
  'SIDE_DELTS': BodyMuscle('SIDE_DELTS', 'Deltoides lateral', 'SHOULDERS'),
  'REAR_DELTS': BodyMuscle('REAR_DELTS', 'Deltoides posterior', 'SHOULDERS'),
  'BICEPS': BodyMuscle('BICEPS', 'Bíceps', 'ARMS'),
  'TRICEPS': BodyMuscle('TRICEPS', 'Tríceps', 'ARMS'),
  'FOREARMS': BodyMuscle('FOREARMS', 'Antebrazo', 'ARMS'),
  'TRAPS': BodyMuscle('TRAPS', 'Trapecio', 'BACK'),
  'UPPER_BACK': BodyMuscle('UPPER_BACK', 'Romboides y redondo', 'BACK'),
  'LATS': BodyMuscle('LATS', 'Dorsal ancho', 'BACK'),
  'LOWER_BACK': BodyMuscle('LOWER_BACK', 'Lumbar', 'BACK'),
  'GLUTES': BodyMuscle('GLUTES', 'Glúteo', 'LEGS'),
  'QUADS': BodyMuscle('QUADS', 'Cuádriceps', 'LEGS'),
  'HAMSTRINGS': BodyMuscle('HAMSTRINGS', 'Isquiotibiales', 'LEGS'),
  'ADDUCTORS': BodyMuscle('ADDUCTORS', 'Aductores', 'LEGS'),
  'CALVES': BodyMuscle('CALVES', 'Gemelo', 'LEGS'),
  'SOLEUS': BodyMuscle('SOLEUS', 'Sóleo y tibial', 'LEGS'),
};

// Tono (0 a 4) de cada músculo de la figura a partir del tono de cada categoría (normalizada a mayúsculas).
// El cardio no tiene músculo en la figura, así que no sale en el resultado.
Map<String, int> muscleLevels(Map<String, int> levelByCategory) {
  final normalized = {for (final entry in levelByCategory.entries) entry.key.toUpperCase(): entry.value};
  return {for (final m in bodyMuscles.values) m.id: normalized[m.category] ?? 0};
}
