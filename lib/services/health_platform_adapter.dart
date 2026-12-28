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

// Lo que Spotter necesita del móvil para enviar entrenamientos a la app de salud.
// La app usa la versión de verdad (HealthPackageAdapter); los tests usan una falsa.
abstract class HealthPlatformAdapter {
  // Dice si la app de salud está lista en este móvil
  Future<HealthAvailability> availability();

  // Pide permiso para escribir entrenamientos. true si la persona lo da
  Future<bool> requestWorkoutPermission();

  // Guarda un entrenamiento de fuerza con su título, hora de inicio y hora de fin. true si se guardó
  Future<bool> writeStrengthWorkout({required String title, required DateTime start, required DateTime end});
}

// La versión de verdad: habla con Health Connect en Android y con HealthKit (Apple Salud) en iPhone
class HealthPackageAdapter implements HealthPlatformAdapter {
  final Health _health = Health();
  bool _configured = false;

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
}
