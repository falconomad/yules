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

    override init() {
        super.init()
        if let old = Store.read("card").flatMap({ try? JSONDecoder().decode(Card.self, from: $0) }) { kept = old }
        look()
        WCSession.default.delegate = self
        WCSession.default.activate()
    }

    /// A new day may have begun since the last look.
    func look() { card = kept.shown(on: Plan.key(.now)) }

    private func take(_ message: [String: Any]) {
        guard let new = Card(message: message) else { return }
        let face = kept.face
        kept = kept.replaced(by: new, isPending: !WCSession.default.outstandingUserInfoTransfers.isEmpty)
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
        Task { @MainActor in if !message.isEmpty { take(message) } }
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
