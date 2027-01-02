import SwiftUI

// Las pantallas del reloj, en el orden en que se pasan al apuntar una serie
enum WatchScreen {
    case workout
    case reps
    case rpe
    case note
}

// El entreno en el Apple Watch (tarjeta app-spotter#192): enseña el ejercicio que toca, la serie y el
// descanso, cuenta las repeticiones con un toque y apunta el esfuerzo y una nota corta.
// Todo lo apunta el móvil; el reloj solo manda lo que toca y vuelve a pintar lo que le llega.
struct ContentView: View {
    @EnvironmentObject var link: WatchLink

    @State private var screen: WatchScreen = .workout
    @State private var reps = 0
    @State private var rpe: Int?
    @State private var note: String?
    @State private var saved = false

    // Cambia cuando el móvil avanza de serie o de ejercicio: se vuelve a la pantalla del entreno
    private var step: String {
        guard let snapshot = link.snapshot else { return "" }
        return "\(snapshot.exerciseId ?? "")-\(snapshot.setNumber)"
    }

    var body: some View {
        Group {
            if let snapshot = link.snapshot {
                switch screen {
                case .workout:
                    WorkoutView(
                        snapshot: snapshot,
                        saved: saved,
                        onStartSet: {
                            reps = snapshot.startReps
                            screen = .reps
                        }
                    )
                case .reps:
                    RepsView(
                        snapshot: snapshot,
                        reps: reps,
                        onAdd: { if reps < 1000 { reps += 1 } },
                        onRemove: { if reps > 0 { reps -= 1 } },
                        onNext: { screen = .rpe }
                    )
                case .rpe:
                    RpeView(
                        snapshot: snapshot,
                        rpe: rpe,
                        onChoose: { rpe = rpe == $0 ? nil : $0 },
                        onNext: { screen = .note }
                    )
                case .note:
                    NoteView(
                        rpe: rpe,
                        note: $note,
                        onSave: {
                            link.send(WatchCommand.make(snapshot: snapshot, reps: reps, rpe: rpe, note: note))
                            saved = true
                            screen = .workout
                        }
                    )
                }
            } else {
                MessageView(
                    title: "Sin entrenamiento",
                    detail: "Abre un entreno en el móvil y vuelve al reloj"
                )
            }
        }
        .onChange(of: step) { _, _ in
            // El móvil ha publicado otra serie: se empieza de cero con ella
            screen = .workout
            rpe = nil
            note = nil
            saved = false
            reps = link.snapshot?.startReps ?? 0
        }
        .onAppear { reps = link.snapshot?.startReps ?? 0 }
    }
}

// La pantalla principal: el ejercicio, la serie, lo previsto, el siguiente ejercicio y el descanso
struct WorkoutView: View {
    let snapshot: WatchSnapshot
    let saved: Bool
    let onStartSet: () -> Void

    var body: some View {
        ScrollView {
            VStack(spacing: 4) {
                if let routine = snapshot.routineName {
                    Text(routine).font(.footnote).foregroundStyle(.secondary).lineLimit(1)
                }
                Text(snapshot.exercise)
                    .font(.headline)
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
                Text(snapshot.setLabel).font(.footnote).foregroundStyle(.tint)
                if let planned = snapshot.plannedReps {
                    Text("\(planned) reps").font(.footnote).foregroundStyle(.secondary)
                }

                // El descanso se cuenta en el propio reloj desde la hora en que acaba
                if let rest = snapshot.restSeconds() {
                    TimelineView(.periodic(from: .now, by: 1)) { context in
                        VStack(spacing: 0) {
                            Text(snapshot.restState == "paused" ? "Descanso en pausa" : "Descanso")
                                .font(.footnote)
                                .foregroundStyle(.secondary)
                            Text(Self.format(snapshot.restSeconds(now: context.date) ?? rest))
                                .font(.title2.bold())
                                .monospacedDigit()
                        }
                    }
                } else if let next = snapshot.nextExercise {
                    Text("Después: \(next)").font(.footnote).foregroundStyle(.secondary).lineLimit(1)
                }

                if saved {
                    Text("Serie apuntada").font(.footnote).foregroundStyle(.green)
                }

                Button(action: onStartSet) {
                    Text("Contar reps").frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
            }
        }
    }

    // Los segundos como 1:30, igual que en el móvil
    static func format(_ seconds: Int) -> String {
        let safe = max(0, seconds)
        return String(format: "%d:%02d", safe / 60, safe % 60)
    }
}

// El contador de repeticiones: un toque por repetición en la zona grande y "Listo" al acabar la serie
struct RepsView: View {
    let snapshot: WatchSnapshot
    let reps: Int
    let onAdd: () -> Void
    let onRemove: () -> Void
    let onNext: () -> Void

    var body: some View {
        VStack(spacing: 6) {
            Text(snapshot.exercise).font(.footnote).foregroundStyle(.secondary).lineLimit(1)

            Button(action: onAdd) {
                VStack(spacing: 0) {
                    Text("\(reps)").font(.system(size: 40, weight: .bold)).monospacedDigit()
                    Text("toca por rep").font(.system(size: 10)).foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, minHeight: 92)
            }
            .buttonStyle(.bordered)

            HStack(spacing: 8) {
                Button("−", action: onRemove)
                Button("Listo", action: onNext).buttonStyle(.borderedProminent)
            }
        }
    }
}

// El esfuerzo de la serie, de 1 (poco) a 10 (mucho). Se puede dejar sin apuntar
struct RpeView: View {
    let snapshot: WatchSnapshot
    let rpe: Int?
    let onChoose: (Int) -> Void
    let onNext: () -> Void

    var body: some View {
        ScrollView {
            VStack(spacing: 6) {
                Text("Esfuerzo de la \(snapshot.setLabel.lowercased())")
                    .font(.footnote)
                    .multilineTextAlignment(.center)

                ForEach([Array(1...5), Array(6...10)], id: \.self) { row in
                    HStack(spacing: 4) {
                        ForEach(row, id: \.self) { value in
                            Button("\(value)") { onChoose(value) }
                                .buttonStyle(.bordered)
                                .tint(rpe == value ? .accentColor : .gray)
                        }
                    }
                }

                Button(action: onNext) {
                    Text(rpe == nil ? "Sin esfuerzo" : "Siguiente").frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
            }
        }
    }
}

// La nota de la serie: el teclado del reloj deja dictarla si el sistema lo permite
struct NoteView: View {
    let rpe: Int?
    @Binding var note: String?
    let onSave: () -> Void

    var body: some View {
        ScrollView {
            VStack(spacing: 6) {
                Text("Nota de la serie").font(.footnote)
                if let rpe = rpe {
                    Text("Esfuerzo \(rpe)").font(.footnote).foregroundStyle(.tint)
                }

                TextField("Nota (opcional)", text: Binding(
                    get: { note ?? "" },
                    set: { note = $0.isEmpty ? nil : String($0.prefix(200)) }
                ))

                Button(action: onSave) {
                    Text("Guardar serie").frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
            }
        }
    }
}

// Un aviso corto a pantalla completa (por ejemplo, cuando el móvil no tiene ningún entreno abierto)
struct MessageView: View {
    let title: String
    let detail: String

    var body: some View {
        VStack(spacing: 4) {
            Text(title).font(.headline).multilineTextAlignment(.center)
            Text(detail).font(.footnote).foregroundStyle(.secondary).multilineTextAlignment(.center)
        }
        .padding()
    }
}
