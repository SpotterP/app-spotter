// Cómo está la cuenta de Strava, tal y como lo dice GET /users/me/strava.
// Los tokens de Strava nunca llegan a la app: solo se sabe si está conectada y con qué atleta.
class StravaStatus {
  final bool connected;
  // false si el servidor no tiene las credenciales de Strava configuradas
  final bool configured;
  final String? athleteName;
  // Url para que la persona autorice Spotter en Strava (solo viene si no está conectada)
  final String? authorizeUrl;

  const StravaStatus({
    required this.connected,
    required this.configured,
    this.athleteName,
    this.authorizeUrl,
  });

  factory StravaStatus.fromJson(Map<String, dynamic> json) {
    return StravaStatus(
      connected: json['connected'] == true,
      configured: json['configured'] != false,
      athleteName: json['athleteName'] as String?,
      authorizeUrl: json['authorizeUrl'] as String?,
    );
  }
}
