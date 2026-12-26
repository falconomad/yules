import UIKit
import UserNotifications

/// Shows the messages. The app and the widget both use it: whoever hears from her first tells him.
enum News {
    /// She has said something new: he hears it, also while Yules is open.
    static func tellHim(_ plan: Plan, after old: Plan) async {
        // `sign` is "mood,from her,symptoms". Only her own words are news, not what was worked out from the calendar.
        let signs = plan.sign.split(separator: ",", omittingEmptySubsequences: false)
        guard plan.isHis, old.isHis, signs.count > 1, signs[1] == "true", let today = plan.today, let text = today.text,
              plan.sign != old.sign || old.days.first?.day != today.day else { return }
        // The same words may have just come through the server.
        guard Bell.isNew(plan.hidden ? hiddenText(plan) : text) else { return }
        await add("now-" + today.day, text: text, mood: today.mood, plan: plan, trigger: nil)
    }

    private static func hiddenText(_ plan: Plan) -> String { plan.isHis ? "Bo has something for you." : "Pip has something for you." }

    static func add(_ id: String, text: String, mood: String?, plan: Plan, asks: Bool = false, trigger: UNNotificationTrigger?) async {
        // Without a trigger it arrives at once. That is only right for news.
        guard trigger != nil || id.hasPrefix("now-") else { return }
        let content = UNMutableNotificationContent()
        content.title = title(plan, mood)
        content.body = plan.hidden ? hiddenText(plan) : text
        if asks {
            content.title = "How are you today?"
            content.categoryIdentifier = "ask"
            if plan.hidden { content.body = "Hold this to answer with one tap." }
        }
        // At night it waits quietly for him.
        if id.hasPrefix("now-"), !(7..<22 ~= Calendar.current.component(.hour, from: .now)) { content.interruptionLevel = .passive } else { content.sound = .default }
        if !plan.hidden, let picture = picture((plan.isHis ? "bo-" : "pip-") + (mood ?? "hello")) { content.attachments = [picture] }
        try? await UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: id, content: content, trigger: trigger))
    }

    private static func title(_ plan: Plan, _ mood: String?) -> String {
        guard plan.isHis, !plan.hidden, let mood, let name = Quick.names[mood]?.lowercased() else { return "Yules" }
        return "\(plan.name) is \(name)"
    }

    /// iOS moves the file away, so each notification gets a copy of its own.
    private static func picture(_ name: String) -> UNNotificationAttachment? {
        guard let data = drawn.object(forKey: name as NSString) as Data? ?? UIImage(named: name)?.pngData() else { return nil }
        drawn.setObject(data as NSData, forKey: name as NSString)
        let file = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".png")
        guard (try? data.write(to: file)) != nil else { return nil }
        guard let picture = try? UNNotificationAttachment(identifier: name, url: file) else { try? FileManager.default.removeItem(at: file); return nil }
        return picture
    }
    /// The same few pictures are needed for two weeks of mornings.
    nonisolated(unsafe) private static let drawn = NSCache<NSString, NSData>()
}

/// Without this, iOS keeps every message silent while Yules is on the screen.
final class Bell: NSObject, UNUserNotificationCenterDelegate {
    static let shared = Bell()

    /// False if the same words were shown a moment ago.
    static func isNew(_ text: String) -> Bool {
        let kept = UserDefaults(suiteName: Store.group) ?? .standard, now = Date.now.timeIntervalSince1970
        if kept.string(forKey: "lastText") == text, now - kept.double(forKey: "lastTime") < 60 { return false }
        kept.set(text, forKey: "lastText")
        kept.set(now, forKey: "lastTime")
        return true
    }

    func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification, withCompletionHandler done: @escaping (UNNotificationPresentationOptions) -> Void) {
        let request = notification.request
        if request.trigger is UNPushNotificationTrigger, !Self.isNew(request.content.body) { return done([]) }
        done(request.content.categoryIdentifier == "saved" ? [.list] : [.banner, .list, .sound])
    }

    /// She has tapped a face, or "Undo". Yules stays closed.
    func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse) async {
        guard Quick.moods.contains(response.actionIdentifier) || response.actionIdentifier == Quick.undo else { return }
        await Quick.answer?(response.actionIdentifier, true)
    }
}
