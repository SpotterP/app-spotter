import ActivityKit
import Foundation

// Atributos y estado de la Live Activity del entreno en curso (pantalla de bloqueo).
// Lo compilan la app y la extensión de widgets SpotterWidgets: no puede depender de Flutter ni de UIKit.
@available(iOS 16.1, *)
struct WorkoutActivityAttributes: ActivityAttributes {
  // En qué estado está la cuenta atrás del descanso
  enum RestState: String, Codable, Hashable {
    case none
    case running
    case paused
  }

  // Lo que cambia mientras dura el entreno: el ejercicio en curso, la serie que toca y el descanso
  struct ContentState: Codable, Hashable {
    var exercise: String
    var setNumber: Int
    var setTotal: Int?
    var restState: RestState
    // Hora absoluta en la que acaba el descanso (solo si está en marcha)
    var restEndsAt: Date?
    // Duración del descanso en segundos (si lo hay)
    var restTotalSeconds: Int?
    // Lo que queda del descanso en segundos (solo si está en pausa)
    var restRemainingSeconds: Int?
  }

  // Nombre de la rutina que se está entrenando, si la hay
  var routineName: String?
}
