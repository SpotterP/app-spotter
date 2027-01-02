import Foundation

// Lo que el móvil publica del entreno en curso (el mismo contrato que Wear OS y Dart: canal
// 'spotter/watch', tarjeta app-spotter#192). Si llega algo roto se ignora y el reloj se queda como estaba.
struct WatchSnapshot: Decodable {
    let routineName: String?
    let exerciseId: String?
    let exercise: String
    let setNumber: Int
    let setTotal: Int?
    let plannedReps: Int?
    let lastReps: Int?
    let lastWeight: Double?
    let nextExercise: String?
    let doneSets: Int?
    let plannedSets: Int?
    let restState: String?
    let restEndsAtMs: Double?
    let restTotalSeconds: Int?
    let restRemainingSeconds: Int?

    // Lo que le queda al descanso, en segundos. Es nil si no hay descanso en marcha
    func restSeconds(now: Date = Date()) -> Int? {
        switch restState ?? "none" {
        case "running":
            guard let endsAt = restEndsAtMs else { return nil }
            let left = endsAt / 1000 - now.timeIntervalSince1970
            return max(0, Int(left.rounded(.up)))
        case "paused":
            return restRemainingSeconds
        default:
            return nil
        }
    }

    // El peso con el que empieza la serie: el de la última vez en este ejercicio
    var weight: Double { lastWeight ?? 0 }

    // Las repeticiones con las que arranca el contador: las previstas o, si no hay, las de la última vez
    var startReps: Int { plannedReps ?? lastReps ?? 0 }

    // "Serie 2 de 4" o "Serie 2" si el ejercicio se añadió sobre la marcha
    var setLabel: String { setTotal == nil ? "Serie \(setNumber)" : "Serie \(setNumber) de \(setTotal!)" }

    // Lee el JSON que publica el móvil
    static func from(json: String) -> WatchSnapshot? {
        guard let data = json.data(using: .utf8) else { return nil }
        return try? JSONDecoder().decode(WatchSnapshot.self, from: data)
    }
}

// Una serie que apunta el reloj y que el móvil guarda en el entrenamiento. El id hace que el móvil no
// la apunte dos veces si la entrega se repite.
struct WatchCommand {
    let id: String
    let createdAtMs: Int
    let exerciseId: String
    let exerciseName: String
    let reps: Int
    let weight: Double
    let rpe: Int?
    let note: String?

    // La serie que sale de lo que ha apuntado Marta en el reloj
    static func make(snapshot: WatchSnapshot, reps: Int, rpe: Int?, note: String?) -> WatchCommand {
        WatchCommand(
            id: UUID().uuidString,
            createdAtMs: Int(Date().timeIntervalSince1970 * 1000),
            exerciseId: snapshot.exerciseId ?? "",
            exerciseName: snapshot.exercise,
            reps: reps,
            weight: snapshot.weight,
            rpe: rpe,
            note: note?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false
                ? String(note!.trimmingCharacters(in: .whitespacesAndNewlines).prefix(200))
                : nil
        )
    }

    // El JSON que espera el móvil
    var json: String {
        var map: [String: Any] = [
            "id": id,
            "type": "setDone",
            "createdAtMs": createdAtMs,
            "exerciseId": exerciseId,
            "exerciseName": exerciseName,
            "reps": reps,
            "weight": weight,
        ]
        if let rpe = rpe { map["rpe"] = rpe }
        if let note = note { map["note"] = note }
        guard let data = try? JSONSerialization.data(withJSONObject: map),
              let text = String(data: data, encoding: .utf8) else { return "{}" }
        return text
    }
}
