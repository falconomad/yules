import SwiftUI
import WatchConnectivity
import WidgetKit

@main
struct YulesWatchApp: App {
    @StateObject private var phone = Phone()
    @Environment(\.scenePhase) private var phase

    var body: some Scene {
        WindowGroup {
            Group {
                switch phone.card.role {
                case .him: HisView(phone: phone)
                case .her: HerView(phone: phone)
                case .none: Hello()
                }
            }
            .fontDesign(.rounded)
        }
        .onChange(of: phase) { _, now in if now == .active { phone.look() } }
    }
}

/// The other end is WatchLink on the iPhone.
@MainActor
final class Phone: NSObject, ObservableObject, WCSessionDelegate {
    @Published private(set) var card = Card()
    private var kept = Card() { didSet { Store.write("card", try? JSONEncoder().encode(kept)) } }
    /// What she tapped here and the iPhone hasn't confirmed yet.
    private var wrist = Wrist() { didSet { Store.write("wrist", try? JSONEncoder().encode(wrist)) } }
    /// She can still take back her last tap.
    @Published private(set) var open: Wish?

    override init() {
        super.init()
        if let old = Store.read("card").flatMap({ try? JSONDecoder().decode(Card.self, from: $0) }) { kept = old }
        if let old = Store.read("wrist").flatMap({ try? JSONDecoder().decode(Wrist.self, from: $0) }) { wrist = old }
        look()
        WCSession.default.delegate = self
        WCSession.default.activate()
    }

    /// A new day may have begun since the last look.
    func look() {
        wrist.forget(kept.got, now: now)
        card = wrist.added(to: kept.shown(on: Plan.key(.now)), now: now)
        open = wrist.open(now)
    }
    private var now: Int { Int(Date.now.timeIntervalSince1970 * 1000) }

    // MARK: Her answers

    /// Nil: her period has started. False: a double tap.
    func answer(_ mood: String?) -> Bool {
        guard card.role == .her, card.mayAnswer, let wish = wrist.tap(mood, card: card, day: Plan.key(.now), now: now) else { return false }
        send()
        Task {
            try? await Task.sleep(for: .milliseconds(wish.hold - now + 50))
            look()
        }
        return true
    }
    func undo() { if wrist.undo(now) { send() } }

    /// The whole list, twice: watchOS keeps the first until the iPhone is near, also after a restart. The second is faster if it is near now.
    private func send() {
        look()
        let session = WCSession.default, message = wrist.message(version: now)
        session.outstandingUserInfoTransfers.filter { $0.userInfo["wrist"] != nil }.forEach { $0.cancel() }
        session.transferUserInfo(message)
        if session.isReachable { session.sendMessage(message, replyHandler: nil) }
    }

    private func take(_ message: [String: Any]) {
        guard let new = Card(message: message) else { return }
        let face = kept.face
        kept = kept.replaced(by: new, isPending: !WCSession.default.outstandingUserInfoTransfers.isEmpty)
        // Signed out, or somebody else: nothing of hers stays here.
        if kept.role != .her { wrist = Wrist() } else { wrist.list.removeAll { $0.account != kept.account } }
        look()
        // The watch face only shows Bo or Pip, so it is almost never redrawn.
        if kept.face != face { WidgetCenter.shared.reloadAllTimelines() }
    }

    /// watchOS keeps this until the iPhone is near, also after a restart.
    func done() {
        guard card.role == .him, !card.isDone, let idea = card.idea else { return }
        if kept.day != card.day { kept = card }
        kept.isDone = true
        look()
        WCSession.default.transferUserInfo(["done": card.day, "idea": idea])
    }

    nonisolated func session(_ session: WCSession, activationDidCompleteWith state: WCSessionActivationState, error: Error?) {
        let message = session.receivedApplicationContext
        Task { @MainActor in
            if !message.isEmpty { take(message) }
            if !wrist.list.isEmpty { send() }       // the iPhone hasn't confirmed these yet
        }
    }
    nonisolated func session(_ session: WCSession, didReceiveApplicationContext message: [String: Any]) {
        Task { @MainActor in take(message) }
    }
}

/// Nobody has signed in or joined on the iPhone yet.
struct Hello: View {
    var body: some View {
        VStack(spacing: 6) {
            Image("pip-hello").resizable().scaledToFit().accessibilityHidden(true)
            Text("Open Yules on your iPhone first.").font(.footnote).multilineTextAlignment(.center)
        }
    }
}
