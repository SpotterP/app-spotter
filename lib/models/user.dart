// Usuario de la app (lo que devuelve la API al hacer login)
class User {
  final String id;
  final String name;
  final String email;
  // Nombre de usuario, con el que le añaden de amigo. Es null si aún no se ha pedido el perfil
  final String? username;
  final String role;
  // Peso en kg, para calcular las calorías de los entrenos. Es null si el usuario no lo ha puesto
  final double? weightKg;
  // Objetivo de peso en kg. Es null si no se ha puesto ninguno
  final double? weightGoalKg;
  // Objetivo de calorías al día. Es null si el usuario no lo ha puesto
  final int? calorieGoal;
  // Entrenos por semana que se ha propuesto. Es null si aún no se ha pedido el perfil
  final int? weeklyGoal;
  // Dirección de la foto de perfil. Es null si el usuario no ha subido ninguna
  final String? avatarUrl;

  User(
      {required this.id,
      required this.name,
      required this.email,
      this.username,
      required this.role,
      this.weightKg,
      this.weightGoalKg,
      this.calorieGoal,
      this.weeklyGoal,
      this.avatarUrl});

  // La app es para usuarios normales: el backend protege sus rutas con RequireRole('USER')
  // (/users/me/workouts, /users/me/sessions, /users/me/progress). ADMIN es el rol del
  // backoffice, que entra por otro login y tiene otras pantallas, así que una cuenta de
  // administrador no puede usar la app: vería las pestañas de datos vacías por un 403.
  bool get canUseApp => role == 'USER';

  // Convierte el JSON de la API en un User. La API manda el id como "_id"
  //
  // id, name y email son obligatorios: si la API deja de mandar uno, es mejor decirlo aquí, con
  // el campo por su nombre, que pintar un hueco en el perfil o inventarse un rol. En cambio el
  // rol es opcional: GET /users/me lo manda, y si un día no viene se queda el de siempre.
  factory User.fromJson(Map<String, dynamic> json) {
    return User(
      id: _campoObligatorio(json, '_id'),
      name: _campoObligatorio(json, 'name'),
      email: _campoObligatorio(json, 'email'),
      username: json['username'] is String ? json['username'] as String : null,
      role: json['role'] is String ? json['role'] as String : 'USER',
      weightKg:
          json['weightKg'] is num ? (json['weightKg'] as num).toDouble() : null,
      weightGoalKg: json['weightGoalKg'] is num ? (json['weightGoalKg'] as num).toDouble() : null,
      calorieGoal: json['calorieGoal'] is num
          ? (json['calorieGoal'] as num).round()
          : null,
      weeklyGoal: json['weeklyGoal'] is num ? (json['weeklyGoal'] as num).round() : null,
      avatarUrl: json['avatarUrl'] is String && (json['avatarUrl'] as String).isNotEmpty
          ? json['avatarUrl'] as String
          : null,
    );
  }

  // Un campo de texto que la API tiene que mandar sí o sí
  static String _campoObligatorio(Map<String, dynamic> json, String campo) {
    final valor = json[campo];
    if (valor is String && valor.isNotEmpty) return valor;

    throw FormatException(
        'La respuesta de la API no trae el campo obligatorio "$campo" del usuario');
  }

  // Convierte el User a JSON (lo usamos para guardarlo en el móvil)
  Map<String, dynamic> toJson() {
    return {
      '_id': id,
      'name': name,
      'email': email,
      if (username != null) 'username': username,
      'role': role,
      if (weightKg != null) 'weightKg': weightKg,
      if (weightGoalKg != null) 'weightGoalKg': weightGoalKg,
      if (calorieGoal != null) 'calorieGoal': calorieGoal,
      if (weeklyGoal != null) 'weeklyGoal': weeklyGoal,
      if (avatarUrl != null) 'avatarUrl': avatarUrl,
    };
  }
}
