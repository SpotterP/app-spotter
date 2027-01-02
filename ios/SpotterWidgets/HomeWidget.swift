import Foundation
import SwiftUI
import WidgetKit

// Widget de la pantalla de inicio de Spotter: lee el estado que la app publica en el
// UserDefaults del App Group y pinta la rutina que toca hoy (planned) o el entreno en curso (workout).
private let homeWidgetAppGroup = "group.com.example.eaSeminari9Flutter"
// Clave del App Group donde AppDelegate guarda el JSON del estado (misma clave en AppDelegate.swift)
private let homeWidgetStateKey = "homeWidgetState"

// Estado del widget tal y como lo serializa AppDelegate (contrato Dart ↔ nativo)
struct HomeWidgetState: Codable, Hashable {
  // planned: no hay entreno en curso; workout: hay un entreno en curso
  enum Mode: String, Codable {
    case planned
    case workout
  }

  // En qué estado está la cuenta atrás del descanso
  enum RestState: String, Codable {
    case none
    case running
    case paused
  }

  var mode: Mode
  var routineName: String? = nil
  var exercise: String? = nil
  var setNumber: Int? = nil
  var setTotal: Int? = nil
  var restState: RestState? = nil
  // Hora absoluta en la que acaba el descanso, en milisegundos epoch (solo si está en marcha)
  var restEndsAtMs: Int? = nil
  // Duración del descanso en segundos (si lo hay)
  var restTotalSeconds: Int? = nil
  // Lo que queda del descanso en segundos (solo si está en pausa)
  var restRemainingSeconds: Int? = nil
  // Solo en planned: cuántos ejercicios tiene la rutina de hoy y los primeros, separados por « · »
  var exerciseCount: Int? = nil
  var firstExercises: String? = nil
  var updatedAtMs: Int? = nil
}

extension HomeWidgetState {
  // Estado de ejemplo para el placeholder y las previews en modo planned
  static let plannedPreview = HomeWidgetState(
    mode: .planned,
    routineName: "Pecho y tríceps",
    exerciseCount: 6,
    firstExercises: "Press banca · Press inclinado"
  )

  // Estado de ejemplo para las previews en modo workout
  static let workoutPreview = HomeWidgetState(
    mode: .workout,
    routineName: "Pecho y tríceps",
    exercise: "Press banca",
    setNumber: 2,
    setTotal: 4,
    restState: HomeWidgetState.RestState.paused,
    restRemainingSeconds: 45
  )
}

// Entrada de la línea de tiempo del widget: la fecha y el estado publicado (nil si no hay ninguno)
struct HomeWidgetEntry: TimelineEntry {
  let date: Date
  let state: HomeWidgetState?
}

// Proveedor del widget: lee el JSON del App Group y decide cuándo volver a refrescar
struct HomeWidgetProvider: TimelineProvider {
  func placeholder(in context: Context) -> HomeWidgetEntry {
    HomeWidgetEntry(date: Date(), state: HomeWidgetState.plannedPreview)
  }

  func getSnapshot(in context: Context, completion: @escaping (HomeWidgetEntry) -> Void) {
    completion(HomeWidgetEntry(date: Date(), state: HomeWidgetProvider.storedState() ?? HomeWidgetState.plannedPreview))
  }

  func getTimeline(in context: Context, completion: @escaping (Timeline<HomeWidgetEntry>) -> Void) {
    let now = Date()
    let entry = HomeWidgetEntry(date: now, state: HomeWidgetProvider.storedState())
    // La app recarga la línea de tiempo al publicar estado; además se refresca al acabar el descanso
    let refresh = HomeWidgetProvider.nextRefresh(for: entry.state, now: now)
    completion(Timeline(entries: [entry], policy: .after(refresh)))
  }

  // Lee y decodifica el JSON que AppDelegate dejó en el UserDefaults del App Group
  static func storedState() -> HomeWidgetState? {
    guard let defaults = UserDefaults(suiteName: homeWidgetAppGroup),
          let raw = defaults.string(forKey: homeWidgetStateKey),
          let data = raw.data(using: .utf8) else {
      return nil
    }
    return try? JSONDecoder().decode(HomeWidgetState.self, from: data)
  }

  // Próxima recarga: cuando termina el descanso en marcha o, si no, dentro de 30 minutos
  private static func nextRefresh(for state: HomeWidgetState?, now: Date) -> Date {
    let fallback = now.addingTimeInterval(30 * 60)
    guard let state = state,
          state.mode == HomeWidgetState.Mode.workout,
          state.restState == HomeWidgetState.RestState.running,
          let endsAtMs = state.restEndsAtMs else {
      return fallback
    }
    let end = Date(timeIntervalSince1970: Double(endsAtMs) / 1000)
    return end > now ? end.addingTimeInterval(1) : now.addingTimeInterval(60)
  }
}

// Widget de la pantalla de inicio: systemSmall y systemMedium
struct HomeWidget: Widget {
  // Identificador con el que WidgetCenter recarga este widget
  static let kind = "SpotterHomeWidget"

  var body: some WidgetConfiguration {
    StaticConfiguration(kind: HomeWidget.kind, provider: HomeWidgetProvider()) { entry in
      HomeWidgetEntryView(entry: entry)
    }
    .configurationDisplayName("Entreno de hoy")
    .description("Tu rutina de hoy o el entreno que tienes en curso.")
    .supportedFamilies([.systemSmall, .systemMedium])
  }
}

// Vista raíz de la entrada: elige el fondo según la versión de iOS y delega en el contenido
struct HomeWidgetEntryView: View {
  @Environment(\.widgetFamily) private var family
  let entry: HomeWidgetEntry

  var body: some View {
    HomeWidgetContentView(state: entry.state, family: family)
      .widgetBackground(Color(uiColor: .secondarySystemBackground))
  }
}

// Contenido del widget según el modo publicado y la familia (small o medium)
private struct HomeWidgetContentView: View {
  let state: HomeWidgetState?
  let family: WidgetFamily

  var body: some View {
    VStack(alignment: .leading, spacing: 6) {
      content
      Spacer(minLength: 0)
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
  }

  @ViewBuilder
  private var content: some View {
    if let state = state {
      switch state.mode {
      case .workout:
        WorkoutHomeView(state: state)
      case .planned:
        PlannedHomeView(state: state, showsExercises: family == .systemMedium)
      }
    } else {
      NeutralHomeView()
    }
  }
}

// Modo planned: la rutina que toca hoy (S3) o el texto neutro si no hay rutina publicada
private struct PlannedHomeView: View {
  let state: HomeWidgetState
  let showsExercises: Bool

  var body: some View {
    if let name = trimmed(state.routineName) {
      VStack(alignment: .leading, spacing: 6) {
        HStack(spacing: 4) {
          Image(systemName: "dumbbell.fill")
            .font(.caption.weight(.semibold))
            .foregroundStyle(.tint)
          Text("Hoy toca")
            .font(.caption.weight(.semibold))
            .foregroundStyle(.secondary)
        }
        Text(name)
          .font(.headline)
          .foregroundStyle(.primary)
          .lineLimit(2)
        if showsExercises, let exercises = trimmed(state.firstExercises) {
          Text(exercises)
            .font(.caption)
            .foregroundStyle(.secondary)
            .lineLimit(2)
        } else if showsExercises, let count = state.exerciseCount, count > 0 {
          Text("\(count) ejercicios")
            .font(.caption)
            .foregroundStyle(.secondary)
            .lineLimit(1)
        }
      }
    } else {
      NeutralHomeView()
    }
  }
}

// Modo workout: ejercicio en curso, serie que toca y descanso (cuenta atrás o pausa)
private struct WorkoutHomeView: View {
  let state: HomeWidgetState

  var body: some View {
    VStack(alignment: .leading, spacing: 6) {
      HStack(spacing: 4) {
        Circle()
          .fill(Color.green)
          .frame(width: 8, height: 8)
        Text(routineLabel)
          .font(.caption2.weight(.semibold))
          .foregroundStyle(.secondary)
          .lineLimit(1)
      }
      Text(trimmed(state.exercise) ?? "Entreno en curso")
        .font(.headline)
        .foregroundStyle(.primary)
        .lineLimit(2)
      Text(setLine(state))
        .font(.subheadline.weight(.medium))
        .foregroundStyle(.secondary)
        .lineLimit(1)
      RestLine(state: state)
    }
  }

  // Nombre de la rutina en mayúsculas o «ENTRENANDO» si la app no lo publicó
  private var routineLabel: String {
    if let routine = trimmed(state.routineName) {
      return routine.uppercased()
    }
    return "ENTRENANDO"
  }
}

// Sin estado publicado: texto neutro para que el widget nunca salga vacío
private struct NeutralHomeView: View {
  var body: some View {
    VStack(alignment: .leading, spacing: 6) {
      Image(systemName: "dumbbell.fill")
        .font(.title3)
        .foregroundStyle(.tint)
      Text("Abre Spotter para ver tu entreno")
        .font(.subheadline)
        .foregroundStyle(.secondary)
        .lineLimit(3)
    }
  }
}

// Descanso del widget: cuenta atrás si está en marcha y aviso si está en pausa
private struct RestLine: View {
  let state: HomeWidgetState

  var body: some View {
    switch restState {
    case .running:
      if let endsAt = restEndsAt {
        HStack(spacing: 4) {
          Image(systemName: "timer")
          Text(timerInterval: restRange(to: endsAt), countsDown: true)
            .monospacedDigit()
        }
        .font(.subheadline.weight(.semibold))
        .foregroundStyle(.primary)
      }
    case .paused:
      HStack(spacing: 4) {
        Image(systemName: "pause.circle.fill")
        Text(pausedText)
      }
      .font(.caption.weight(.semibold))
      .foregroundStyle(.secondary)
    case .none:
      EmptyView()
    }
  }

  private var restState: HomeWidgetState.RestState {
    state.restState ?? HomeWidgetState.RestState.none
  }

  // Hora de fin del descanso a partir de los milisegundos epoch del contrato
  private var restEndsAt: Date? {
    guard let endsAtMs = state.restEndsAtMs else {
      return nil
    }
    return Date(timeIntervalSince1970: Double(endsAtMs) / 1000)
  }

  private var pausedText: String {
    guard let remaining = state.restRemainingSeconds, remaining > 0 else {
      return "Descanso en pausa"
    }
    return "Descanso en pausa · \(formattedRestSeconds(remaining))"
  }
}

// Fondo del widget: en iOS 17+ es obligatorio containerBackground y en iOS 16 se usa background
private extension View {
  @ViewBuilder
  func widgetBackground<Background: View>(_ background: Background) -> some View {
    if #available(iOS 17.0, *) {
      containerBackground(for: .widget) { background }
    } else {
      self.background(background)
    }
  }
}

// Texto de la serie en curso: «Serie 2 de 4» o «Serie 2» si no se sabe el total
private func setLine(_ state: HomeWidgetState) -> String {
  let number = state.setNumber ?? 1
  guard let total = state.setTotal, total > 0 else {
    return "Serie \(number)"
  }
  return "Serie \(number) de \(total)"
}

// Rango para Text(timerInterval:): nunca al revés, que ClosedRange revienta si el descanso ya acabó
private func restRange(to end: Date) -> ClosedRange<Date> {
  let now = Date()
  return now...max(now, end)
}

// Segundos como m:ss (90 -> 1:30)
private func formattedRestSeconds(_ seconds: Int) -> String {
  let remaining = max(seconds, 0)
  return String(format: "%ld:%02ld", remaining / 60, remaining % 60)
}

// Recorta espacios y devuelve nil si el texto queda vacío
private func trimmed(_ value: String?) -> String? {
  guard let value = value else {
    return nil
  }
  let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
  return trimmed.isEmpty ? nil : trimmed
}

// Previews del widget en el canvas de Xcode: planned en small, workout en medium y sin estado
private struct HomeWidget_Previews: PreviewProvider {
  static var previews: some View {
    HomeWidgetEntryView(entry: HomeWidgetEntry(date: Date(), state: HomeWidgetState.plannedPreview))
      .previewContext(WidgetPreviewContext(family: .systemSmall))
    HomeWidgetEntryView(entry: HomeWidgetEntry(date: Date(), state: HomeWidgetState.workoutPreview))
      .previewContext(WidgetPreviewContext(family: .systemMedium))
    HomeWidgetEntryView(entry: HomeWidgetEntry(date: Date(), state: nil))
      .previewContext(WidgetPreviewContext(family: .systemSmall))
  }
}
