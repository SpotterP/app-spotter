import Foundation
import WatchConnectivity

// El canal del reloj con el móvil. El reloj no guarda series por su cuenta: manda lo que Marta apunta
// y vuelve a pintar el entreno que publica el móvil, que es la única fuente de verdad.
// Lo que no se puede entregar en el momento no se pierde: WatchConnectivity lo guarda y lo reintenta
// cuando el móvil vuelve a estar cerca (transferUserInfo), y el id de cada serie evita apuntarla dos veces.
final class WatchLink: NSObject, ObservableObject, WCSessionDelegate {
    // Lo que enseña el reloj ahora mismo. nil si el móvil no tiene ningún entreno abierto
    @Published var snapshot: WatchSnapshot?
    // true cuando el móvil está cerca (el estado se refresca al momento)
    @Published var reachable = false

    private static let snapshotKey = "snapshot"
    private static let commandKey = "command"

    override init() {
        super.init()
        guard WCSession.isSupported() else { return }
        let session = WCSession.default
        session.delegate = self
        session.activate()
        // Al abrir el reloj se enseña lo último que publicó el móvil, aunque ahora no esté cerca
        apply(session.receivedApplicationContext)
    }

    // Manda una serie al móvil: primero por la vía que no pierde nada y, si el móvil está cerca,
    // también al momento
    func send(_ command: WatchCommand) {
        guard WCSession.isSupported() else { return }
        let session = WCSession.default
        let payload: [String: Any] = [Self.commandKey: command.json]

        session.transferUserInfo(payload)
        if session.isReachable {
            session.sendMessage(payload, replyHandler: nil, errorHandler: nil)
        }
    }

    // Traduce lo que llega del móvil al estado que se enseña. Un mapa vacío (o con la cadena vacía) es
    // que el móvil ha cerrado el entreno
    private func apply(_ payload: [String: Any]) {
        guard let json = payload[Self.snapshotKey] as? String else { return }
        let parsed = json.isEmpty ? nil : WatchSnapshot.from(json: json)
        DispatchQueue.main.async {
            self.snapshot = parsed
        }
    }

    // MARK: - WCSessionDelegate

    func session(
        _ session: WCSession,
        activationDidCompleteWith activationState: WCSessionActivationState,
        error: Error?
    ) {
        DispatchQueue.main.async {
            self.reachable = session.isReachable
        }
        apply(session.receivedApplicationContext)
    }

    func sessionReachabilityDidChange(_ session: WCSession) {
        DispatchQueue.main.async {
            self.reachable = session.isReachable
        }
    }

    func session(_ session: WCSession, didReceiveApplicationContext applicationContext: [String: Any]) {
        apply(applicationContext)
    }

    func session(_ session: WCSession, didReceiveMessage message: [String: Any]) {
        apply(message)
    }
}
