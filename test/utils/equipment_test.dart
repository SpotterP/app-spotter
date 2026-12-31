import 'package:app_spotter/models/workout.dart';
import 'package:app_spotter/utils/equipment.dart';
import 'package:flutter_test/flutter_test.dart';

// El material de cada ejercicio: el que manda el servidor y, si falta, el que dice el nombre
void main() {
  Exercise exercise(String name, {String? equipment, String? nameEn, String category = ''}) =>
      Exercise(id: name, name: name, equipment: equipment, nameEn: nameEn, category: category);

  test('la API puede mandar el material o no', () {
    expect(Exercise.fromJson({'_id': 'e1', 'name': 'Press', 'equipment': 'barbell'}).equipment, 'barbell');
    expect(Exercise.fromJson({'_id': 'e1', 'name': 'Press'}).equipment, isNull);
  });

  test('el texto libre del servidor, en español o en inglés', () {
    const cases = {
      'barbell': Equipment.barbell,
      'Barra Z': Equipment.barbell,
      'dumbbell': Equipment.dumbbell,
      'Mancuernas': Equipment.dumbbell,
      'polea alta': Equipment.cable,
      'cable': Equipment.cable,
      'Máquina': Equipment.stack,
      'sled machine': Equipment.plateMachine,
      'multipower': Equipment.plateMachine,
      'body weight': Equipment.bodyweight,
      'peso corporal': Equipment.bodyweight,
      'barra de dominadas': Equipment.bodyweight,
    };
    for (final entry in cases.entries) {
      expect(equipmentOf(exercise('Ejercicio', equipment: entry.key)), entry.value, reason: entry.key);
    }
  });

  test('una máquina sin más es de discos si el nombre lo dice', () {
    expect(equipmentOf(exercise('Prensa de piernas', equipment: 'máquina')), Equipment.plateMachine);
    expect(equipmentOf(exercise('Extensión de cuádriceps', equipment: 'leverage machine')), Equipment.stack);
  });

  test('sin material sale del nombre', () {
    const cases = {
      'Sentadilla': Equipment.barbell,
      'Peso muerto rumano': Equipment.barbell,
      'Press de banca': Equipment.barbell,
      'Press inclinado con mancuernas': Equipment.dumbbell,
      'Jalón al pecho': Equipment.cable,
      'Aperturas en polea': Equipment.cable,
      'Prensa': Equipment.plateMachine,
      'Curl femoral': Equipment.stack,
      'Dominadas': Equipment.bodyweight,
      'Fondos': Equipment.bodyweight,
    };
    for (final entry in cases.entries) {
      expect(equipmentOf(exercise(entry.key)), entry.value, reason: entry.key);
    }
    expect(equipmentOf(exercise('Ejercicio raro', nameEn: 'Dumbbell fly')), Equipment.dumbbell);
  });

  test('si no se sabe, no se inventa', () {
    expect(equipmentOf(exercise('Zancadas')), isNull);
    expect(equipmentOf(exercise('Zancadas', equipment: 'banda elástica')), isNull);
  });

  test('la plancha va en segundos, la cinta en minutos y lo demás en repeticiones', () {
    expect(timeUnitOf(exercise('Plancha')), TimeUnit.seconds);
    expect(timeUnitOf(exercise('Cinta', category: 'CARDIO')), TimeUnit.minutes);
    expect(timeUnitOf(exercise('Cinta de correr')), TimeUnit.minutes);
    expect(timeUnitOf(exercise('Sentadilla', category: 'LEGS')), isNull);
  });
}
