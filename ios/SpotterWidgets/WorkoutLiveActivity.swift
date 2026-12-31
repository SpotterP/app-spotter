import ActivityKit
import Foundation
import SwiftUI
import WidgetKit

// Live Activity del entreno en curso: pantalla de bloqueo y Dynamic Island
struct WorkoutLiveActivity: Widget {
  var body: some WidgetConfiguration {
    ActivityConfiguration(for: WorkoutActivityAttributes.self) { context in
      WorkoutLockScreenView(state: context.state, routineName: context.attributes.routineName)
    } dynamicIsland: { context in
      DynamicIsland {
        DynamicIslandExpandedRegion(.leading) {
          Image(systemName: "dumbbell.fill")
            .foregroundStyle(.white)
        }
        DynamicIslandExpandedRegion(.trailing) {
          Text(setText(context.state))
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(.white)
            .lineLimit(1)
        }
        DynamicIslandExpandedRegion(.bottom) {
          HStack(spacing: 6) {
            Text(context.state.exercise)
              .font(.headline)
              .foregroundStyle(.white)
              .lineLimit(1)
            Spacer(minLength: 0)
            RestStatusView(state: context.state)
              .foregroundStyle(.white)
          }
        }
      } compactLeading: {
        Image(systemName: "dumbbell.fill")
          .foregroundStyle(.white)
      } compactTrailing: {
        RestCompactView(state: context.state)
      } minimal: {
        Image(systemName: "dumbbell.fill")
          .foregroundStyle(.white)
      }
    }
  }
}

// Pantalla de bloqueo: rutina, ejercicio en curso, serie que toca y descanso
private struct WorkoutLockScreenView: View {
  let state: WorkoutActivityAttributes.ContentState
  let routineName: String?

  var body: some View {
    VStack(alignment: .leading, spacing: 4) {
      if let routineName, !routineName.isEmpty {
        Text(routineName.uppercased())
          .font(.caption2.weight(.semibold))
          .foregroundStyle(.secondary)
          .lineLimit(1)
      }
      HStack(alignment: .firstTextBaseline, spacing: 8) {
        Text(state.exercise)
          .font(.headline)
          .lineLimit(1)
        Spacer(minLength: 0)
        Text(setText(state))
          .font(.subheadline.weight(.medium))
          .foregroundStyle(.secondary)
          .lineLimit(1)
      }
      if state.restState != WorkoutActivityAttributes.RestState.none {
        RestStatusView(state: state)
      }
    }
    .frame(maxWidth: .infinity, alignment: .leading)
  }
}

// Descanso: cuenta atrás si está en marcha y aviso si está en pausa
private struct RestStatusView: View {
  let state: WorkoutActivityAttributes.ContentState

  var body: some View {
    switch state.restState {
    case .running:
      if let endsAt = state.restEndsAt {
        HStack(spacing: 4) {
          Image(systemName: "timer")
          Text(timerInterval: countdownRange(to: endsAt), countsDown: true)
            .monospacedDigit()
        }
        .font(.subheadline.weight(.semibold))
      }
    case .paused:
      HStack(spacing: 4) {
        Image(systemName: "pause.circle.fill")
        Text(pausedText)
      }
      .font(.subheadline.weight(.semibold))
    case .none:
      EmptyView()
    }
  }

  private var pausedText: String {
    guard let remaining = state.restRemainingSeconds, remaining > 0 else {
      return "Descanso en pausa"
    }
    return "Descanso en pausa · \(formattedSeconds(remaining))"
  }
}

// Dynamic Island compacta: la cuenta atrás del descanso o el aviso de pausa
private struct RestCompactView: View {
  let state: WorkoutActivityAttributes.ContentState

  var body: some View {
    switch state.restState {
    case .running:
      if let endsAt = state.restEndsAt {
        Text(timerInterval: countdownRange(to: endsAt), countsDown: true)
          .font(.caption2.weight(.semibold))
          .monospacedDigit()
          .foregroundStyle(.white)
      }
    case .paused:
      Image(systemName: "pause.circle.fill")
        .foregroundStyle(.white)
    case .none:
      EmptyView()
    }
  }
}

// Texto de la serie en curso: «Serie 2 de 4» o «Serie 2» si no se sabe el total
private func setText(_ state: WorkoutActivityAttributes.ContentState) -> String {
  guard let total = state.setTotal, total > 0 else {
    return "Serie \(state.setNumber)"
  }
  return "Serie \(state.setNumber) de \(total)"
}

// Rango para Text(timerInterval:): nunca al revés, que ClosedRange revienta si el descanso ya acabó
private func countdownRange(to end: Date) -> ClosedRange<Date> {
  let now = Date()
  return now...max(now, end)
}

// Segundos como m:ss (90 -> 1:30)
private func formattedSeconds(_ seconds: Int) -> String {
  let remaining = max(seconds, 0)
  return String(format: "%ld:%02ld", remaining / 60, remaining % 60)
}
