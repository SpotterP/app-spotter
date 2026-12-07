// Una persona de la lista de amigos: su id, su nombre y su nombre de usuario (la API nunca manda el email)
class Friend {
  final String id;
  final String name;
  // Puede faltar si la API es anterior a los nombres de usuario
  final String? username;

  Friend({required this.id, required this.name, this.username});

  factory Friend.fromJson(Map<String, dynamic> json) {
    return Friend(id: json['_id'] ?? '', name: json['name'] ?? '', username: json['username'] as String?);
  }
}

// Una solicitud pendiente: su id (el que se usa para aceptarla) y la otra persona
class FriendRequest {
  final String id;
  final Friend user;

  FriendRequest({required this.id, required this.user});

  factory FriendRequest.fromJson(Map<String, dynamic> json) {
    return FriendRequest(
        id: json['_id'] ?? '',
        user: Friend.fromJson(json['user'] as Map<String, dynamic>? ?? {}));
  }
}

// Lo que devuelve GET /users/me/friends: mis amigos, las solicitudes que me han enviado
// y las que he enviado yo y todavía no han aceptado
class FriendsData {
  final List<Friend> friends;
  final List<FriendRequest> requests;
  final List<FriendRequest> sent;

  FriendsData({required this.friends, required this.requests, required this.sent});

  factory FriendsData.fromJson(Map<String, dynamic> json) {
    List<T> read<T>(String key, T Function(Map<String, dynamic>) build) =>
        ((json[key] as List?) ?? []).map((e) => build(e as Map<String, dynamic>)).toList();

    return FriendsData(
        friends: read('friends', Friend.fromJson),
        requests: read('requests', FriendRequest.fromJson),
        sent: read('sent', FriendRequest.fromJson));
  }

  // Sin amigos ni solicitudes: la pantalla enseña un mensaje en vez de las listas vacías
  bool get isEmpty => friends.isEmpty && requests.isEmpty && sent.isEmpty;
}
