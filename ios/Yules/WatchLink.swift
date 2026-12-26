import CryptoKit
import Foundation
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
        try? WCSession.default.updateApplicationContext(Card(Store.plan, done: done, day: Plan.key(.now), account: account, got: got).message)
    }

    /// Tells her Watch who is signed in here, without saying who that is.
    private static var account: String {
        guard let id = (Bridge.load("session") as? [String: Any])?["id"] as? String else { return "" }
        return SHA256.hash(data: Data(("watch" + id).utf8)).prefix(8).map { String(format: "%02x", $0) }.joined()
    }
    /// What has been taken over from her Watch.
    private static var got: [String] {
        get { Store.read("got").flatMap { try? JSONDecoder().decode([String].self, from: $0) } ?? [] }
        set { Store.write("got", try? JSONEncoder().encode(newValue)) }
    }
    private static var version = 0

    /// One list after the other, because each looks at what the one before has left.
    @MainActor private static var last: Task<Void, Never>?
    @MainActor
    private static func take(_ wrist: Wrist, version new: Int) {
        let before = last
        last = Task {
            await before?.value
            guard new >= version, let plan = Store.plan, !plan.isHis, let quick = plan.quick else { return }
            version = new
            guard let all = await Sync.outbox.take(wrist, account: account, got: got, tell: quick.to != nil) else { return }
            // Only what is new: an older answer must not cover one she has given on the iPhone since.
            var fresh = wrist
            fresh.list.removeAll { got.contains($0.state) || $0.account != account }
            got = all
            if !fresh.list.isEmpty { await CheckIn.fromWatch(fresh) }
            update()
        }
    }
    private func hear(_ message: [String: Any]) {
        if let wrist = Wrist(message: message) {
            let version = message["version"] as? Int ?? 0
            Task { @MainActor in Self.take(wrist, version: version) }
            return
        }
        let old = Store.read("done").flatMap { try? JSONDecoder().decode(Done.self, from: $0) }
        if Store.plan?.isHis == true, let next = Done.adding(message, to: old, today: Plan.key(.now)) { Store.write("done", try? JSONEncoder().encode(next)) }
        Self.update()
    }

    func session(_ session: WCSession, activationDidCompleteWith state: WCSessionActivationState, error: Error?) { Self.update() }
    func sessionWatchStateDidChange(_ session: WCSession) { Self.update() }
    func sessionDidBecomeInactive(_ session: WCSession) {}
    /// She has put on another Watch.
    func sessionDidDeactivate(_ session: WCSession) { session.activate() }

    /// The sure way, which may take a while, and the quick way, which needs both to be near.
    func session(_ session: WCSession, didReceiveUserInfo message: [String: Any]) { hear(message) }
    func session(_ session: WCSession, didReceiveMessage message: [String: Any]) { hear(message) }
}
