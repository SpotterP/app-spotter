import SwiftUI
import WidgetKit

// Extensión de widgets de Spotter: el widget de la pantalla de inicio y la Live Activity del entreno
@main
struct SpotterWidgetsBundle: WidgetBundle {
  var body: some Widget {
    HomeWidget()
    WorkoutLiveActivity()
  }
}
