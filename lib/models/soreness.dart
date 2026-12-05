// Los grupos donde se anotan las molestias: la clave que usa la API y su nombre en español, en orden
const sorenessGroups = [
  ('CHEST', 'Pecho'),
  ('BACK', 'Espalda'),
  ('LEGS', 'Piernas'),
  ('SHOULDERS', 'Hombros'),
  ('ARMS', 'Brazos'),
  ('CORE', 'Core'),
  ('CARDIO', 'Cardio'),
];

// El nivel más alto de molestia: de 0 (ninguna) a 5 (mucho)
const maxSorenessLevel = 5;

// El nombre de un grupo. Si no lo conocemos, la clave tal cual
String sorenessGroupName(String category) {
  for (final (key, name) in sorenessGroups) {
    if (key == category) return name;
  }
  return category;
}

// Una molestia de un entrenamiento: el grupo y cuánto dolía (de 1 a 5)
class Soreness {
  final String category;
  final int level;

  Soreness({required this.category, required this.level});

  // Lee la lista que manda la API. Salta lo que no se entiende y lo que tiene nivel 0
  static List<Soreness> listFromJson(dynamic json) {
    if (json is! List) return [];

    final items = <Soreness>[];
    for (final item in json) {
      if (item is Map && item['category'] is String && item['level'] is num && (item['level'] as num) > 0) {
        items.add(Soreness(category: item['category'] as String, level: (item['level'] as num).round()));
      }
    }
    return items;
  }

  // Lo que se manda a la API
  Map<String, dynamic> toJson() => {'category': category, 'level': level};
}

// De la más fuerte a la más suave. Con el mismo nivel, en el orden de los grupos
List<Soreness> sortedSoreness(List<Soreness> items) {
  int position(String category) => sorenessGroups.indexWhere((group) => group.$1 == category);

  final sorted = [...items];
  sorted.sort((a, b) => b.level != a.level ? b.level.compareTo(a.level) : position(a.category).compareTo(position(b.category)));
  return sorted;
}
