import '../models/progress.dart';
import '../models/soreness.dart';

// Cuántas veces ha dolido un grupo y lo fuerte que fue el dolor más alto
class SorenessStat {
  final String category;
  // En cuántos entrenamientos salió este grupo
  final int sessions;
  // El nivel más alto que se anotó (de 1 a 5)
  final int maxLevel;

  SorenessStat({required this.category, required this.sessions, required this.maxLevel});
}

// Las molestias de los entrenamientos de los últimos `days` días, grupo por grupo.
// Salen primero los que más veces duelen y, con las mismas veces, los de más nivel
List<SorenessStat> sorenessLastDays(List<TrainingSession> sessions, DateTime now, {int days = 30}) {
  final from = now.subtract(Duration(days: days));
  final counts = <String, int>{};
  final maxLevels = <String, int>{};

  for (final session in sessions) {
    if (session.startedAt.isBefore(from)) continue;
    for (final item in session.soreness) {
      counts[item.category] = (counts[item.category] ?? 0) + 1;
      if (item.level > (maxLevels[item.category] ?? 0)) maxLevels[item.category] = item.level;
    }
  }

  int position(String category) => sorenessGroups.indexWhere((group) => group.$1 == category);

  final stats = [
    for (final category in counts.keys) SorenessStat(category: category, sessions: counts[category]!, maxLevel: maxLevels[category]!),
  ];
  stats.sort((a, b) {
    if (a.sessions != b.sessions) return b.sessions.compareTo(a.sessions);
    if (a.maxLevel != b.maxLevel) return b.maxLevel.compareTo(a.maxLevel);
    return position(a.category).compareTo(position(b.category));
  });
  return stats;
}

// Los grupos que han dolido en cada uno de los últimos `streak` entrenamientos (por defecto 3).
// Si hay menos entrenamientos que esos, no sale ninguno. Van en el orden de los grupos
List<String> repeatedSoreness(List<TrainingSession> sessions, {int streak = 3}) {
  if (sessions.length < streak) return [];

  final latest = [...sessions]..sort((a, b) => b.startedAt.compareTo(a.startedAt));
  final lastOnes = latest.take(streak).toList();

  return [
    for (final (key, _) in sorenessGroups)
      if (lastOnes.every((session) => session.soreness.any((item) => item.category == key))) key,
  ];
}
