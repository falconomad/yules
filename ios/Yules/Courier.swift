import BackgroundTasks
import UIKit
import UserNotifications
import WidgetKit

/// Delivers the messages: one each morning on both phones, and the user's own reminders. `News` shows them.
enum Courier {
    static let taskName = "com.falconomad.yules.refresh"

    static func askForBackgroundTime() {
        guard Store.plan?.isHis == true || Sync.isWaiting else { return }
        let request = BGAppRefreshTaskRequest(identifier: taskName)
        request.earliestBeginDate = .now.addingTimeInterval(20 * 60)
        try? BGTaskScheduler.shared.submit(request)
    }

    /// His phone looks for news. iOS decides how often this may happen.
    static func refresh(tellsHim: Bool) async {
        guard let change = await Server.renew() else { return }
        await schedule(change.new)
        WidgetCenter.shared.reloadAllTimelines()
        if tellsHim, let plan = change.new { await News.tellHim(plan, after: change.old) }
    }

    @MainActor private static var turn = 0

    /// Replaces everything that was planned before.
    @MainActor
    static func schedule(_ plan: Plan?) async {
        turn += 1
        let mine = turn
        WatchLink.update()
        let center = UNUserNotificationCenter.current()
        center.removeAllPendingNotificationRequests()
        Quick.prepare(isLocked: Bridge.load("lock") as? Bool == true)
        guard let plan else {
            center.removeAllDeliveredNotifications()
            return
        }
        // Once she has said how she is, nobody asks again that day.
        if !plan.isHis, let today = plan.today, today.mood != nil { center.removeDeliveredNotifications(withIdentifiers: ["day-" + today.day]) }
        // While iOS takes one after the other, a newer plan may come. Then this one stops, or it would bring back what the newer one has removed.
        for day in plan.days where mine == turn && plan.morning != false && (plan.isHis || plan.quick == nil || day.mood == nil) {
            if let text = day.text { await News.add("day-" + day.day, text: text, mood: day.mood, plan: plan, asks: plan.asks(day), trigger: trigger(day.day, plan.hour, plan.minute ?? 0)) }
        }
        for extra in plan.extra where mine == turn {
            await News.add("due-\(extra.day)-\(extra.hour)-\(extra.text.count)", text: extra.text, mood: nil, plan: plan, trigger: trigger(extra.day, extra.hour, extra.minute ?? 0))
        }
        for one in plan.daily ?? [] where mine == turn {
            await News.add("daily-" + one.id, text: one.text, mood: nil, plan: plan, trigger: UNCalendarNotificationTrigger(dateMatching: DateComponents(hour: one.hour, minute: one.minute), repeats: true))
        }
    }

    /// The day is asked for in the calendar this iPhone uses. In a Buddhist one, for example, 2026 would be a year long gone.
    private static func trigger(_ day: String, _ hour: Int, _ minute: Int) -> UNCalendarNotificationTrigger? {
        guard let parts = Plan.parts(day, hour: hour, minute: minute), let date = parts.date, date > .now else { return nil }
        return UNCalendarNotificationTrigger(dateMatching: Calendar.current.dateComponents([.month, .day, .hour, .minute], from: date), repeats: false)
    }
}
