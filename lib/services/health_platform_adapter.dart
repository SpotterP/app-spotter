import 'dart:io';

import 'package:health/health.dart';

// Lo que tiene el móvil para guardar entrenamientos en la app de salud
enum HealthAvailability {
  // Health Connect (Android) o Apple Salud (iPhone) están listas para usarse
  available,
  // Android sin la app Health Connect instalada o sin actualizar: hay que instalarla desde Google Play
  healthConnectMissing,
  // El móvil no puede usar la app de salud (Android muy antiguo, perfil de trabajo, etc.)
  unsupported,
}

// Un trozo de la noche que ha guardado una app: una sesión de sueño entera o un rato despierto dentro de ella
class SleepPiece {
  // La app que lo guardó (la del reloj, la del móvil...)
  final String app;
  final DateTime start;
  final DateTime end;
  final bool awake;

  const SleepPiece({required this.app, required this.start, required this.end, this.awake = false});
}

// Lo que Spotter necesita del móvil para enviar entrenamientos a la app de salud y leer el descanso.
// La app usa la versión de verdad (HealthPackageAdapter); los tests usan una falsa.
abstract class HealthPlatformAdapter {
  // Dice si la app de salud está lista en este móvil
  Future<HealthAvailability> availability();

  // Pide permiso para escribir entrenamientos. true si la persona lo da
  Future<bool> requestWorkoutPermission();

  // Guarda un entrenamiento de fuerza con su título, hora de inicio y hora de fin. true si se guardó
  Future<bool> writeStrengthWorkout({required String title, required DateTime start, required DateTime end});

  // Dice si hay permiso para leer el sueño o el HRV (basta con uno de los dos). No pregunta nada.
  // En iPhone solo dice si ya se le ha preguntado: Apple no cuenta lo que ha contestado
  Future<bool> hasRestPermission();

  // Pide permiso para leer el sueño y el HRV. true si la persona da alguno
  Future<bool> requestRestPermission();

  // El sueño que empieza entre esas dos horas
  Future<List<SleepPiece>> readSleep(DateTime from, DateTime to);

  // Las mediciones de HRV (en milisegundos) entre esas dos horas
  Future<List<double>> readHrv(DateTime from, DateTime to);
}

// La versión de verdad: habla con Health Connect en Android y con HealthKit (Apple Salud) en iPhone
class HealthPackageAdapter implements HealthPlatformAdapter {
  final Health _health;
  bool _configured = false;

  // Los tests pasan un plugin que se hace pasar por un iPhone
  HealthPackageAdapter({Health? health}) : _health = health ?? Health();

  bool get _ios => _health.platformType == HealthPlatformType.appleHealth;

  // El plugin se configura una sola vez antes de usarlo
  Future<void> _configure() async {
    if (_configured) return;
    await _health.configure();
    _configured = true;
  }

  @override
  Future<HealthAvailability> availability() async {
    await _configure();
    // En iPhone, Apple Salud siempre está en el móvil
    if (Platform.isIOS) return HealthAvailability.available;
    if (!Platform.isAndroid) return HealthAvailability.unsupported;

    final status = await _health.getHealthConnectSdkStatus();
    return switch (status) {
      HealthConnectSdkStatus.sdkAvailable => HealthAvailability.available,
      HealthConnectSdkStatus.sdkUnavailableProviderUpdateRequired => HealthAvailability.healthConnectMissing,
      _ => HealthAvailability.unsupported,
    };
  }

  @override
  Future<bool> requestWorkoutPermission() async {
    await _configure();
    final types = [HealthDataType.WORKOUT];
    final access = [HealthDataAccess.WRITE];

    final asked = await _health.requestAuthorization(types, permissions: access);
    if (!asked) return false;
    // Que la ventana se cierre no basta: se mira que el permiso esté dado de verdad
    return await _health.hasPermissions(types, permissions: access) == true;
  }

  @override
  Future<bool> writeStrengthWorkout({required String title, required DateTime start, required DateTime end}) async {
    await _configure();
    return _health.writeWorkoutData(
      activityType: HealthWorkoutActivityType.STRENGTH_TRAINING,
      start: start,
      end: end,
      title: title,
    );
  }

  // Los ratos despierto que Health Connect guarda dentro de una noche
  static const _awakeTypes = [HealthDataType.SLEEP_AWAKE, HealthDataType.SLEEP_AWAKE_IN_BED, HealthDataType.SLEEP_OUT_OF_BED];

  // Apple Salud no guarda la noche entera, sino un trozo por cada fase dormida. Los ratos despierto y
  // el tiempo en la cama van aparte, así que no se leen
  static const _iosSleepTypes = [HealthDataType.SLEEP_ASLEEP, HealthDataType.SLEEP_LIGHT, HealthDataType.SLEEP_DEEP, HealthDataType.SLEEP_REM];

  // Cada sistema guarda el HRV con una medida distinta: SDNN en iPhone y RMSSD en Android
  HealthDataType get _hrvType => _ios ? HealthDataType.HEART_RATE_VARIABILITY_SDNN : HealthDataType.HEART_RATE_VARIABILITY_RMSSD;

  List<HealthDataType> get _restTypes => [if (_ios) ..._iosSleepTypes else HealthDataType.SLEEP_SESSION, _hrvType];

  @override
  Future<bool> hasRestPermission() async {
    await _configure();
    if (_ios) return await _health.getRequestStatusForAuthorization(_restTypes) == HealthAuthorizationRequestStatus.unnecessary;
    return await _health.hasPermissions([HealthDataType.SLEEP_SESSION]) == true ||
        await _health.hasPermissions([HealthDataType.HEART_RATE_VARIABILITY_RMSSD]) == true;
  }

  @override
  Future<bool> requestRestPermission() async {
    await _configure();
    await _health.requestAuthorization(_restTypes);
    return hasRestPermission();
  }

  @override
  Future<List<SleepPiece>> readSleep(DateTime from, DateTime to) async {
    await _configure();
    final types = _ios ? _iosSleepTypes : [HealthDataType.SLEEP_SESSION, ..._awakeTypes];
    final points = await _health.getHealthDataFromTypes(types: types, startTime: from, endTime: to);
    return [
      for (final p in points) SleepPiece(app: p.sourceName, start: p.dateFrom, end: p.dateTo, awake: _awakeTypes.contains(p.type)),
    ];
  }

  @override
  Future<List<double>> readHrv(DateTime from, DateTime to) async {
    await _configure();
    final points = await _health.getHealthDataFromTypes(types: [_hrvType], startTime: from, endTime: to);
    return [
      for (final p in points)
        if (p.value case NumericHealthValue(:final numericValue)) numericValue.toDouble(),
    ];
  }
}
