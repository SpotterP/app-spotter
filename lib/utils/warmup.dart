// Las series de calentamiento que propone la app: la mitad y el 70 % de la primera serie de trabajo,
// redondeados a 0,5 kg (lo que se puede poner en la barra sin discos de medio kilo de más).
// Sin peso de trabajo no hay nada que proponer: devuelve una lista vacía
List<double> warmupWeights(double workingWeight) {
  if (workingWeight <= 0) return const [];
  return [for (final part in const [0.5, 0.7]) _roundHalf(workingWeight * part)];
}

// A 0,5 kg: 42,7 kg se queda en 42,5
double _roundHalf(double kg) => (kg * 2).round() / 2;
