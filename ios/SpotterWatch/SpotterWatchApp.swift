import SwiftUI

// La app del Apple Watch (tarjeta app-spotter#192). Necesita la app del móvil: el entreno y las
// series viven en la cuenta del teléfono, y el reloj solo enseña lo que le manda.
@main
struct SpotterWatchApp: App {
    @StateObject private var link = WatchLink()

    var body: some Scene {
        WindowGroup {
            ContentView().environmentObject(link)
        }
    }
}
