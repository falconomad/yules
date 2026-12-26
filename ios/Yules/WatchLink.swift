import WatchConnectivity

/// Hands today's card to the Watch, and hears what is tapped there. Without a Watch nothing here happens.
final class WatchLink: NSObject, WCSessionDelegate {
    static let shared = WatchLink()

    func start() {
        guard WCSession.isSupported() else { return }
        WCSession.default.delegate = self
        WCSession.default.activate()
    }

    /// Only the newest card counts. iOS hands it over when it can, also later, and leaves it out if nothing has changed.
    static func update() {
        guard WCSession.isSupported(), WCSession.default.activationState == .activated, WCSession.default.isWatchAppInstalled else { return }
        let done = Store.read("done").flatMap { try? JSONDecoder().decode(Done.self, from: $0) }
        try? WCSession.default.updateApplicationContext(Card(Store.plan, done: done, day: Plan.key(.now)).message)
    }

    func session(_ session: WCSession, activationDidCompleteWith state: WCSessionActivationState, error: Error?) { Self.update() }
    func sessionWatchStateDidChange(_ session: WCSession) { Self.update() }
    func sessionDidBecomeInactive(_ session: WCSession) {}
    /// She has put on another Watch.
    func sessionDidDeactivate(_ session: WCSession) { session.activate() }

    func session(_ session: WCSession, didReceiveUserInfo message: [String: Any]) {
        let old = Store.read("done").flatMap { try? JSONDecoder().decode(Done.self, from: $0) }
        if Store.plan?.isHis == true, let next = Done.adding(message, to: old, today: Plan.key(.now)) { Store.write("done", try? JSONEncoder().encode(next)) }
        Self.update()
    }
}
