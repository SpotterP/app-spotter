import 'friend.dart';

// Lee una lista de personas (miembros o invitados). Si la API manda solo ids (sin populate), se saltan
List<Friend> _people(dynamic list) {
  return ((list as List?) ?? [])
      .whereType<Map<String, dynamic>>()
      .map(Friend.fromJson)
      .toList();
}

class GroupWorkoutExercise {
  final String name;
  final int sets;
  final int reps;

  GroupWorkoutExercise(
      {required this.name, required this.sets, required this.reps});

  factory GroupWorkoutExercise.fromJson(Map<String, dynamic> json) {
    final exercise = json['exercise'] as Map<String, dynamic>?;

    return GroupWorkoutExercise(
      // Si el ejercicio se ha borrado del catalogo llega null
      name: exercise?['name'] ?? 'Ejercicio no disponible',
      sets: (json['sets'] as num? ?? 0).toInt(),
      reps: (json['reps'] as num? ?? 0).toInt(),
    );
  }
}

class GroupWorkout {
  final String name;
  final List<GroupWorkoutExercise> exercises;

  GroupWorkout({required this.name, required this.exercises});

  factory GroupWorkout.fromJson(Map<String, dynamic> json) {
    return GroupWorkout(
      name: json['name'] ?? '',
      exercises: ((json['exercises'] as List?) ?? [])
          .map((e) => GroupWorkoutExercise.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }
}

class Group {
  final String id;
  final String name;
  final DateTime? date;
  // solo viene poblada en el detalle
  final GroupWorkout? workout;
  final Friend owner;
  final List<Friend> members;
  final List<Friend> invited;
  // en la lista de grupos los miembros llegan solo como ids asi sabemos cuantos son
  final int membersCount;

  Group({
    required this.id,
    required this.name,
    this.date,
    this.workout,
    required this.owner,
    required this.members,
    required this.invited,
    required this.membersCount,
  });

  factory Group.fromJson(Map<String, dynamic> json) {
    return Group(
      id: json['_id'] ?? '',
      name: json['name'] ?? '',
      date: json['date'] == null
          ? null
          : DateTime.tryParse(json['date'])?.toLocal(),
      workout: json['workout'] is Map<String, dynamic>
          ? GroupWorkout.fromJson(json['workout'])
          : null,
      owner: Friend.fromJson(json['owner'] as Map<String, dynamic>? ?? {}),
      members: _people(json['members']),
      invited: _people(json['invited']),
      membersCount: (json['members'] as List?)?.length ?? 0,
    );
  }
}

class GroupsData {
  final List<Group> groups;
  final List<Group> invitations;

  GroupsData({required this.groups, required this.invitations});

  factory GroupsData.fromJson(Map<String, dynamic> json) {
    return GroupsData(
      groups: ((json['groups'] as List?) ?? [])
          .map((g) => Group.fromJson(g as Map<String, dynamic>))
          .toList(),
      invitations: ((json['invitations'] as List?) ?? [])
          .map((g) => Group.fromJson(g as Map<String, dynamic>))
          .toList(),
    );
  }
}

class GroupMessage {
  final String id;
  final String group;
  final Friend author;
  final String text;
  final DateTime createdAt;

  GroupMessage(
      {required this.id,
      required this.group,
      required this.author,
      required this.text,
      required this.createdAt});

  factory GroupMessage.fromJson(Map<String, dynamic> json) {
    return GroupMessage(
      id: json['_id'] ?? '',
      group: json['group']?.toString() ?? '',
      author: Friend.fromJson(json['author'] as Map<String, dynamic>? ?? {}),
      text: json['text'] ?? '',
      createdAt: DateTime.tryParse(json['createdAt'] ?? '')?.toLocal() ??
          DateTime.now(),
    );
  }
}

class GroupBar {
  final String label;
  final double volume;

  GroupBar({required this.label, required this.volume});
}

class GroupStats {
  final List<GroupBar> muscles;
  final List<GroupBar> members;

  GroupStats({required this.muscles, required this.members});

  factory GroupStats.fromJson(Map<String, dynamic> json) {
    return GroupStats(
      muscles: ((json['muscles'] as List?) ?? [])
          .map((m) => GroupBar(
              label: m['category'] ?? '',
              volume: (m['volume'] as num? ?? 0).toDouble()))
          .toList(),
      members: ((json['members'] as List?) ?? [])
          .map((m) => GroupBar(
              label: m['name'] ?? '',
              volume: (m['volume'] as num? ?? 0).toDouble()))
          .toList(),
    );
  }
}
