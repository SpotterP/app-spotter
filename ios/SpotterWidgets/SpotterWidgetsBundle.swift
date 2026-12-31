import SwiftUI
import WidgetKit

// Extensión de widgets de Spotter: de momento solo la Live Activity del entreno en curso
@main
struct SpotterWidgetsBundle: WidgetBundle {
  var body: some Widget {
    WorkoutLiveActivity()
  }
}
