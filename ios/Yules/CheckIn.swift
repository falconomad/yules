import UIKit
import UserNotifications
import WidgetKit

/// One tap on a face, in a notification or in the widget. The answer is written down at once and sent ten seconds later, so that she can take it back.
enum CheckIn {
    private static let note = "saved"

    static func answer(_ what: String, fromNews: Bool) async {
        guard Store.plan?.isHis == false, Store.plan?.quick != nil else { return }
        what == Quick.undo ? await undo() : await tap(what, fromNews: fromNews)
    }

    private static func tap(_ mood: String, fromNews: Bool) async {
        guard let plan = Store.plan, Quick.moods.contains(mood),
              let change = await Sync.outbox.tap(mood, known: plan.today?.mood, tell: plan.quick?.to != nil) else { return }
        let until = (change["hold"] as? Int ?? 0)
        await wear(mood, until: until)
        if fromNews { await say(mood, plan) }
        await finish(at: until)
    }

    private static func undo() async {
        UNUserNotificationCenter.current().removeDeliveredNotifications(withIdentifiers: [note])
        guard let held = await Sync.outbox.untap() else { return }
        await wear(held["was"] as? String, until: nil)
    }

    /// Her Watch has handed something over. The widget follows, and it is sent once she can no longer take it back.
    static func fromWatch(_ wrist: Wrist) async {
        guard let plan = Store.plan else { return }
        let today = Plan.key(.now), now = Int(Date.now.timeIntervalSince1970 * 1000)
        var card = Card()
        card.day = today
        card.mood = plan.today?.mood
        let mood = wrist.added(to: card, now: now).mood
        if mood != plan.today?.mood { await wear(mood, until: nil) }
        await finish(at: wrist.list.map(\.hold).filter { $0 - now <= Wrist.grace }.max() ?? now)
    }

    /// Pip changes in the widget, and today's question goes away or comes back.
    private static func wear(_ mood: String?, until: Int?) async {
        guard var plan = Store.plan else { return }
        let today = Plan.key(.now)
        if let i = plan.days.firstIndex(where: { $0.day == today }) { plan.days[i].mood = mood } else { plan.days.append(.init(day: today, text: nil, mood: mood)) }
        plan.held = until
        Store.plan = plan
        await Courier.schedule(plan)
        WidgetCenter.shared.reloadAllTimelines()
    }

    /// Says what happens now, without a sound.
    private static func say(_ mood: String, _ plan: Plan) async {
        let content = UNMutableNotificationContent()
        content.title = plan.hidden ? "Saved" : "Saved: \(Quick.names[mood] ?? mood)"
        if let to = plan.quick?.to { content.body = plan.hidden ? "Shared in ten seconds." : "\(to) sees it in ten seconds." } else { content.body = "Only you can see it." }
        content.categoryIdentifier = "saved"
        content.interruptionLevel = .passive
        try? await UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: note, content: content, trigger: nil))
    }

    /// iOS leaves the app about half a minute for this. If that isn't enough, the next look in the background sends it.
    @MainActor
    private static func finish(at until: Int) {
        Courier.askForBackgroundTime()
        var more = UIBackgroundTaskIdentifier.invalid
        func end() {
            if more != .invalid { UIApplication.shared.endBackgroundTask(more) }
            more = .invalid
        }
        more = UIApplication.shared.beginBackgroundTask(withName: "tap") { end() }
        Task { @MainActor in
            let wait = Double(until) / 1000 - Date.now.timeIntervalSince1970
            try? await Task.sleep(for: .seconds(max(0, wait) + 0.05))
            _ = await Sync.send()
            // Another tap in the meantime has its own ten seconds.
            if Store.plan?.held == until {
                UNUserNotificationCenter.current().removeDeliveredNotifications(withIdentifiers: [note])
                WidgetCenter.shared.reloadAllTimelines()
            }
            end()
        }
    }
}
