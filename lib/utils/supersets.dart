// Superseries: ejercicios seguidos que se hacen sin descanso entre ellos. Cada uno lleva el número de su grupo.

// La API admite hasta 4 ejercicios por superserie
const maxSupersetSize = 4;

// Para cada ejercicio, si está unido con el siguiente
List<bool> supersetLinks(List<int?> groups) => [
      for (var i = 0; i < groups.length; i++) i + 1 < groups.length && groups[i] != null && groups[i] == groups[i + 1],
    ];

// Los números de grupo a partir de las uniones: 1, 2... en orden. Un ejercicio suelto no lleva número
List<int?> supersetGroups(List<bool> links) {
  final groups = List<int?>.filled(links.length, null);
  var next = 1;

  for (var i = 0; i + 1 < links.length; i++) {
    if (!links[i]) continue;
    groups[i] ??= next++;
    groups[i + 1] = groups[i];
  }
  return groups;
}

// Si se puede unir el ejercicio i con el siguiente sin pasar del máximo
bool canLinkSuperset(List<bool> links, int i) {
  if (i + 1 >= links.length) return false;

  var size = 2;
  for (var j = i - 1; j >= 0 && links[j]; j--) {
    size++;
  }
  for (var j = i + 1; j < links.length && links[j]; j++) {
    size++;
  }
  return size <= maxSupersetSize;
}
