import ActivityKit
import Flutter
import UIKit
import UserNotifications
import WatchConnectivity
import WidgetKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    // Permite que las notificaciones locales suenen y se muestren también con la app abierta en iOS
    if #available(iOS 10.0, *) {
      UNUserNotificationCenter.current().delegate = self as? UNUserNotificationCenterDelegate
    }
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    // Canal del entreno en curso: Dart publica aquí el estado que se ve en la pantalla de bloqueo
    let workoutLockChannel = FlutterMethodChannel(
      name: "spotter/workout_lock",
      binaryMessenger: engineBridge.applicationRegistrar.messenger()
    )
    workoutLockChannel.setMethodCallHandler { call, result in
      AppDelegate.handleWorkoutLock(call, result: result)
    }
    // Canal del widget de la pantalla de inicio: Dart publica aquí la rutina de hoy o el entreno en curso
    let homeWidgetChannel = FlutterMethodChannel(
      name: "spotter/home_widget",
      binaryMessenger: engineBridge.applicationRegistrar.messenger()
    )
    homeWidgetChannel.setMethodCallHandler { call, result in
      AppDelegate.handleHomeWidget(call, result: result)
    }
    // Canal del reloj: Dart publica el entreno en curso y apunta lo que llega del Apple Watch
    let watchChannel = FlutterMethodChannel(
      name: "spotter/watch",
      binaryMessenger: engineBridge.applicationRegistrar.messenger()
    )
    WatchLinkBridge.shared.attach(watchChannel)
  }

  // 'update' con el estado del entreno (arranca o actualiza la Live Activity) y 'clear' para quitarla
  private static func handleWorkoutLock(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    guard #available(iOS 16.1, *) else {
      // Sin ActivityKit no hay Live Activity que actualizar: se degrada sin romper el entreno
      result(nil)
      return
    }
    switch call.method {
    case "update":
      WorkoutLiveActivityController.shared.update(with: (call.arguments as? [String: Any]) ?? [:])
      result(nil)
    case "clear", "end":
      WorkoutLiveActivityController.shared.clear()
      result(nil)
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  // App Group compartido con la extensión SpotterWidgets y clave del JSON del estado del widget
  private static let homeWidgetAppGroup = "group.com.example.eaSeminari9Flutter"
  private static let homeWidgetStateKey = "homeWidgetState"

  // 'update' con el estado del widget (la rutina de hoy o el entreno en curso) y 'clear' para borrarlo.
  // El widget lee el JSON del UserDefaults del App Group y se recargan sus líneas de tiempo al momento.
  private static func handleHomeWidget(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    let defaults = UserDefaults(suiteName: homeWidgetAppGroup)
    switch call.method {
    case "update":
      let state = (call.arguments as? [String: Any]) ?? [:]
      if !state.isEmpty, JSONSerialization.isValidJSONObject(state),
         let data = try? JSONSerialization.data(withJSONObject: state),
         let json = String(data: data, encoding: .utf8) {
        defaults?.set(json, forKey: homeWidgetStateKey)
      } else {
        // Sin estado o mal formado: se borra el anterior para no enseñar un entreno viejo
        defaults?.removeObject(forKey: homeWidgetStateKey)
      }
      WidgetCenter.shared.reloadAllTimelines()
      result(nil)
    case "clear":
      defaults?.removeObject(forKey: homeWidgetStateKey)
      WidgetCenter.shared.reloadAllTimelines()
      result(nil)
    default:
      result(FlutterMethodNotImplemented)
    }
  }
}

// Dueña de la Live Activity del entreno en curso: solo hay una a la vez y se reengancha si ya estaba viva
@available(iOS 16.1, *)
private final class WorkoutLiveActivityController {
  static let shared = WorkoutLiveActivityController()

  private var activity: Activity<WorkoutActivityAttributes>?

  // Arranca la Live Activity si no hay ninguna activa o actualiza la que está en curso
  func update(with args: [String: Any]) {
    let state = Self.contentState(from: args)
    if let current = activeActivity() {
      apply(state, to: current)
      return
    }
    start(routineName: args["routineName"] as? String, state: state)
  }

  // Termina todas las Live Activity de Spotter que sigan activas
  func clear() {
    activity = nil
    for current in Activity<WorkoutActivityAttributes>.activities {
      if #available(iOS 16.2, *) {
        Task { await current.end(nil, dismissalPolicy: .immediate) }
      } else {
        Task { await current.end(using: nil, dismissalPolicy: .immediate) }
      }
    }
  }

  private func activeActivity() -> Activity<WorkoutActivityAttributes>? {
    if let running = activity, running.activityState == .active {
      return running
    }
    // Si la app se relanzó con una actividad viva, se sigue usando esa
    let existing = Activity<WorkoutActivityAttributes>.activities.first { $0.activityState == .active }
    activity = existing
    return existing
  }

  private func start(routineName: String?, state: WorkoutActivityAttributes.ContentState) {
    let attributes = WorkoutActivityAttributes(routineName: routineName)
    do {
      if #available(iOS 16.2, *) {
        let content = ActivityContent(state: state, staleDate: nil)
        activity = try Activity<WorkoutActivityAttributes>.request(attributes: attributes, content: content, pushType: nil)
      } else {
        activity = try Activity<WorkoutActivityAttributes>.request(attributes: attributes, contentState: state, pushType: nil)
      }
    } catch {
      // El sistema no deja Live Activities (ajustes del móvil o modelo sin soporte): se degrada en silencio
      activity = nil
    }
  }

  private func apply(_ state: WorkoutActivityAttributes.ContentState, to current: Activity<WorkoutActivityAttributes>) {
    if #available(iOS 16.2, *) {
      Task { await current.update(ActivityContent(state: state, staleDate: nil)) }
    } else {
      Task { await current.update(using: state) }
    }
  }

  // Traduce el mapa del canal (contrato Dart ↔ iOS) al ContentState de la Live Activity
  private static func contentState(from args: [String: Any]) -> WorkoutActivityAttributes.ContentState {
    let restState = WorkoutActivityAttributes.RestState(
      rawValue: args["restState"] as? String ?? "none"
    ) ?? .none
    let restEndsAt = (args["restEndsAtMs"] as? NSNumber).map {
      Date(timeIntervalSince1970: $0.doubleValue / 1000)
    }
    return WorkoutActivityAttributes.ContentState(
      exercise: args["exercise"] as? String ?? "",
      setNumber: (args["setNumber"] as? NSNumber)?.intValue ?? 1,
      setTotal: (args["setTotal"] as? NSNumber)?.intValue,
      restState: restState,
      restEndsAt: restEndsAt,
      restTotalSeconds: (args["restTotalSeconds"] as? NSNumber)?.intValue,
      restRemainingSeconds: (args["restRemainingSeconds"] as? NSNumber)?.intValue
    )
  }
}

// El puente con el Apple Watch (tarjeta app-spotter#192). El móvil sigue siendo la única fuente de
// verdad: publica el entreno en curso en el contexto de la sesión y apunta las series que llegan del
// reloj, que viajan como transferencias pendientes (WatchConnectivity las guarda y las reintenta sola
// cuando el reloj y el móvil se vuelven a ver). Vive en este archivo para no tener que tocar el
// proyecto de Xcode: el target Runner ya lo compila.
final class WatchLinkBridge: NSObject, WCSessionDelegate {
  static let shared = WatchLinkBridge()

  // Claves del contrato con el reloj (las mismas que en Android y en Dart)
  private static let snapshotKey = "snapshot"
  private static let commandKey = "command"

  private var channel: FlutterMethodChannel?
  // Comandos que llegaron del reloj antes de que Flutter empezara a escuchar
  private var pending: [String] = []
  private var listening = false
  // El último estado publicado, por si aún no hay sesión activada
  private var lastSnapshot: String?

  // Registra el canal 'spotter/watch' y arranca la sesión con el reloj
  func attach(_ channel: FlutterMethodChannel) {
    self.channel = channel
    channel.setMethodCallHandler { [weak self] call, result in
      switch call.method {
      case "update":
        // El mapa del contrato se manda al reloj como JSON, igual que en Android
        if let state = call.arguments as? [String: Any],
           let data = try? JSONSerialization.data(withJSONObject: state),
           let json = String(data: data, encoding: .utf8) {
          self?.publish(json)
          result(nil)
        } else {
          result(FlutterError(code: "bad_args", message: "El estado del reloj tiene que ser un mapa", details: nil))
        }
      case "clear":
        self?.clear()
        result(nil)
      case "listen":
        self?.listening = true
        self?.flushPending()
        result(nil)
      case "stop":
        // La pantalla del entreno se ha cerrado. El estado publicado se queda en el reloj, que lo
        // borra al guardar o descartar el entreno
        self?.listening = false
        result(nil)
      default:
        result(FlutterMethodNotImplemented)
      }
    }
    start()
  }

  private func start() {
    guard WCSession.isSupported() else { return }
    let session = WCSession.default
    session.delegate = self
    session.activate()
  }

  // Publica el entreno en curso. El contexto de la aplicación es "lo último que hay" (el reloj se queda
  // con el último estado) y el mensaje llega al momento si el reloj está cerca
  func publish(_ json: String) {
    lastSnapshot = json
    guard WCSession.isSupported(), WCSession.default.activationState == .activated else { return }

    let context: [String: Any] = [Self.snapshotKey: json]
    try? WCSession.default.updateApplicationContext(context)
    if WCSession.default.isReachable {
      WCSession.default.sendMessage(context, replyHandler: nil, errorHandler: nil)
    }
  }

  // Quita el entreno del reloj al guardar o descartar
  func clear() {
    lastSnapshot = nil
    guard WCSession.isSupported(), WCSession.default.activationState == .activated else { return }

    let context: [String: Any] = [Self.snapshotKey: ""]
    try? WCSession.default.updateApplicationContext(context)
    if WCSession.default.isReachable {
      WCSession.default.sendMessage(context, replyHandler: nil, errorHandler: nil)
    }
  }

  // Entrega a Flutter lo que haya esperando, en orden. El móvil apunta cada serie con su id, así un
  // reenvío nunca la apunta dos veces
  private func flushPending() {
    guard listening, let channel = channel else { return }
    while !pending.isEmpty {
      let json = pending.removeFirst()
      DispatchQueue.main.async {
        channel.invokeMethod("command", arguments: Self.map(fromJSON: json))
      }
    }
  }

  private func receive(_ payload: [String: Any]) {
    guard let json = payload[Self.commandKey] as? String else {
      // Un estado publicado por el móvil (por ejemplo, al reabrir el reloj) no es un comando
      return
    }
    pending.append(json)
    flushPending()
  }

  // El JSON del contrato como mapa que entiende Flutter
  private static func map(fromJSON json: String) -> [String: Any]? {
    guard let data = json.data(using: .utf8),
          let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { return nil }
    return object
  }

  // MARK: - WCSessionDelegate

  func session(
    _ session: WCSession,
    activationDidCompleteWith activationState: WCSessionActivationState,
    error: Error?
  ) {
    guard activationState == .activated else { return }
    // Lo último que se publicó (si el móvil se abrió antes de que hubiera sesión) se manda ahora
    if let json = lastSnapshot { publish(json) }
    // Y lo que el reloj apuntó mientras no había sesión
    flushPending()
  }

  func sessionDidBecomeInactive(_ session: WCSession) {}

  func sessionDidDeactivate(_ session: WCSession) {
    // iOS puede aparcar la sesión (por ejemplo al cambiar de reloj): se vuelve a activar
    session.activate()
  }

  func session(_ session: WCSession, didReceiveUserInfo userInfo: [String: Any]) {
    receive(userInfo)
  }

  func session(_ session: WCSession, didReceiveMessage message: [String: Any]) {
    receive(message)
  }

  func session(_ session: WCSession, didReceiveApplicationContext applicationContext: [String: Any]) {
    receive(applicationContext)
  }
}
